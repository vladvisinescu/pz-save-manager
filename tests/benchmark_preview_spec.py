import importlib.util
from pathlib import Path
spec=importlib.util.spec_from_file_location('benchmark',Path(__file__).resolve().parents[1]/'tools/benchmark_preview.py')
b=importlib.util.module_from_spec(spec);spec.loader.exec_module(b)
assert b.cpu_seconds('02:03.45')==123.45
assert b.cpu_seconds('1-02:03:04')==93784
assert b.limit_reason({'rss_mib':6144},None,6144,1024)=='rss_limit'
assert b.limit_reason({'rss_mib':2000,'system_swap_mib':2048},1024,6144,1024)=='system_swap_growth_limit'
assert b.limit_reason({'rss_mib':2000,'system_swap_mib':1100},1024,6144,1024) is None
print('Benchmark CPU parsing and memory stop thresholds passed')
