"""Stage an update for the existing Save Manager Workshop item without uploading."""
from pathlib import Path
import argparse
import shutil
import struct
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def stage(workshop):
    workshop = workshop.resolve()
    if workshop.name != 'Workshop' or ROOT in workshop.parents:
        raise ValueError('Choose a separate Workshop directory outside the checkout')
    dest = workshop / 'SaveManager'
    if dest.exists() or dest.is_symlink():
        raise FileExistsError(f'Preserve the existing item and its Workshop ID at {dest}')
    assets = ROOT / 'workshop'
    meta = (assets / 'workshop.txt').read_text().splitlines()
    if [v for v in meta if v.startswith('id=')] != ['id=3862391218']:
        raise ValueError('Expected the existing Save Manager Workshop ID 3862391218')
    if [v for v in meta if v.startswith('visibility=')] != ['visibility=public']:
        raise ValueError('Expected public visibility for the released item')
    png = (assets / 'preview.png').read_bytes()
    if (png[:8] != b'\x89PNG\r\n\x1a\n' or len(png) > 1_000_000 or
            struct.unpack('>II', png[16:24]) != (256, 256)):
        raise ValueError('Expected a 256×256 Workshop preview PNG under 1 MB')
    files = subprocess.check_output(
        ['git', 'ls-files', '-z', '--', '42', 'common'], cwd=ROOT
    ).decode().strip('\0').split('\0')
    if '42/mod.info' not in files or 'id=PZSaveManager' not in (ROOT / '42/mod.info').read_text().splitlines():
        raise ValueError('Wrong mod ID')
    workshop.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=workshop) as tmp:
        folder = Path(tmp) / 'SaveManager'
        mod = folder / 'Contents/mods/SaveManager'
        (mod / 'common').mkdir(parents=True)
        for name in files:
            source = ROOT / name
            if (source.resolve() != source or not source.is_file() or
                    source.suffix not in {'.lua', '.xml', '.x', '.png', '.info'}):
                raise ValueError(f'Unexpected runtime file {name}')
            target = mod / name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source, target)
            if source.read_bytes() != target.read_bytes():
                raise OSError(f'Copy mismatch for {name}')
        for name in ['preview.png', 'workshop.txt']:
            shutil.copyfile(assets / name, folder / name)
        folder.rename(dest)
    print(f'{len(files)} verified runtime files in {dest}')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('workshop', type=Path, help='Destination Workshop directory')
    stage(parser.parse_args().workshop)
