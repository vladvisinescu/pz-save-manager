"""Bounded macOS/Linux process sampler. Run only against a disposable test game.

Captures process RSS and CPU time, not Java/native/GPU allocation breakdowns.
No launch, game configuration, screen-awake changes, or Deck connection.
"""
import argparse
import datetime
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import time


def cpu_seconds(value):
    days, _, clock = value.rpartition('-')
    parts = [float(v) for v in clock.split(':')]
    total = 0.0
    for part in parts:
        total = total * 60 + part
    return total + (int(days) * 86400 if days else 0)


def sample(pid):
    result = subprocess.run(['ps', '-p', str(pid), '-o', 'rss=,time=,%cpu=,lstart='],
                            capture_output=True, text=True, timeout=5)
    if result.returncode or not result.stdout.strip():
        return None
    rss, cpu, average, identity = result.stdout.strip().split(maxsplit=3)
    return {'rss_mib': int(rss) / 1024, 'cpu_seconds': cpu_seconds(cpu),
            'ps_cpu_percent': float(average), 'identity': identity}


def swap_mib():
    if sys.platform != 'darwin':
        return None
    result = subprocess.run(['sysctl', '-n', 'vm.swapusage'], capture_output=True, text=True, timeout=5)
    import re
    match = re.search(r'used\s*=\s*([\d.]+)([MG])', result.stdout)
    return float(match[1]) * (1024 if match[2] == 'G' else 1) if match else None


def limit_reason(current, initial_swap, max_rss, max_swap_growth):
    if current['rss_mib'] >= max_rss:
        return 'rss_limit'
    swap = current.get('system_swap_mib')
    if swap is not None and initial_swap is not None and swap - initial_swap >= max_swap_growth:
        return 'system_swap_growth_limit'
    return None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--pid', type=int, required=True)
    parser.add_argument('--seconds', type=int, default=180)
    parser.add_argument('--interval', type=float, default=5)
    parser.add_argument('--max-rss-mib', type=float, default=6144)
    parser.add_argument('--max-swap-growth-mib', type=float, default=1024)
    parser.add_argument('--stop-at-end', action='store_true', help='Send TERM to the sampled game at the time limit')
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if args.pid <= 1 or not 10 <= args.seconds <= 600 or not 1 <= args.interval <= 30:
        parser.error('Use PID > 1, duration 10–600 seconds and interval 1–30 seconds')
    if args.max_rss_mib <= 0 or args.max_swap_growth_mib <= 0:
        parser.error('Memory limits must be positive')
    initial = sample(args.pid)
    if initial is None:
        parser.error('Process is not running')
    # Refuse to terminate an arbitrary application through a mistaken PID.
    command = subprocess.check_output(['ps', '-p', str(args.pid), '-o', 'command='], text=True)
    if 'PZ Testing.app/' not in command:
        parser.error('PID must identify the isolated PZ Testing process')
    started = time.monotonic()
    initial_swap = swap_mib()
    previous = None
    reason = 'time_limit'
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open('x') as output:
        output.write(json.dumps({'event': 'start', 'pid': args.pid, 'duration_seconds': args.seconds,
                                 'interval_seconds': args.interval, 'max_rss_mib': args.max_rss_mib,
                                 'max_swap_growth_mib': args.max_swap_growth_mib,
                                 'cpu_scope': 'process CPU, excludes GPU; ps percentage is lifetime-smoothed'}) + '\n')
        while True:
            current = sample(args.pid)
            if current is None or current['identity'] != initial['identity']:
                reason = 'process_exited_or_replaced'
                break
            elapsed = time.monotonic() - started
            current.pop('identity')
            current.update(event='sample', elapsed_seconds=round(elapsed, 3),
                           utc=datetime.datetime.now(datetime.timezone.utc).isoformat(), system_swap_mib=swap_mib())
            if previous:
                current['interval_cpu_percent'] = max(0, 100 * (current['cpu_seconds'] - previous['cpu_seconds']) /
                                                     (elapsed - previous['elapsed_seconds']))
            output.write(json.dumps(current) + '\n'); output.flush()
            reason = limit_reason(current, initial_swap, args.max_rss_mib, args.max_swap_growth_mib)
            if reason or elapsed >= args.seconds:
                reason = reason or 'time_limit'
                break
            previous = current
            time.sleep(min(args.interval, args.seconds - elapsed))
        # A second identity check protects against PID reuse at termination.
        stopped = False
        if reason != 'process_exited_or_replaced' and (reason != 'time_limit' or args.stop_at_end):
            live = sample(args.pid)
            if live and live['identity'] == initial['identity']:
                os.kill(args.pid, signal.SIGTERM); stopped = True
        output.write(json.dumps({'event': 'end', 'reason': reason, 'termination_sent': stopped}) + '\n')
    print(f'{reason}; termination_sent={stopped}; log={args.output}')


if __name__ == '__main__':
    main()
