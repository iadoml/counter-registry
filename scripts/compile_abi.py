#!/usr/bin/env python3
'''Compile CounterRegistry and write ABI and binary artifacts with solc.'''

from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
from pathlib import Path

DEFAULT_SOURCE = Path('src/CounterRegistry.sol')
DEFAULT_OUT = Path('build')


def parse_args(argv):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--solc', default='solc', help='solc executable or path')
    parser.add_argument('--source', type=Path, default=DEFAULT_SOURCE)
    parser.add_argument('--out', type=Path, default=DEFAULT_OUT)
    return parser.parse_args(argv)


def run_solc(solc, source):
    command = [solc, '--bin', '--abi', str(source)]
    result = subprocess.run(command, check=False, capture_output=True, text=True)
    if result.returncode != 0:
        message = result.stderr.strip() or result.stdout.strip() or 'solc failed'
        raise RuntimeError(message)
    return result.stdout


def split_artifacts(output):
    abi_lines = []
    bin_lines = []
    target = None
    for line in output.splitlines():
        stripped = line.strip()
        if stripped.startswith('ABI:'):
            target = abi_lines
            continue
        if stripped.startswith('Binary:'):
            target = bin_lines
            continue
        if target is not None and stripped:
            target.append(stripped)
    return '\n'.join(abi_lines), '\n'.join(bin_lines)


def main(argv=None):
    args = parse_args(argv)
    solc = args.solc
    if not Path(solc).exists():
        found = shutil.which(solc)
        if found is None:
            print('solc not found: ' + solc, file=sys.stderr)
            return 2
        solc = found
    try:
        output = run_solc(solc, args.source)
    except RuntimeError as exc:
        print(str(exc), file=sys.stderr)
        return 1
    abi_text, bin_text = split_artifacts(output)
    if not abi_text or not bin_text:
        print('solc output did not contain ABI and binary sections', file=sys.stderr)
        return 1
    args.out.mkdir(parents=True, exist_ok=True)
    (args.out / 'CounterRegistry.abi').write_text(abi_text + '\n', encoding='utf-8')
    (args.out / 'CounterRegistry.bin').write_text(bin_text + '\n', encoding='utf-8')
    print('wrote ' + str(args.out / 'CounterRegistry.abi'))
    print('wrote ' + str(args.out / 'CounterRegistry.bin'))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
