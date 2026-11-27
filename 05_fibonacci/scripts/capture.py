"""Capture real DOS runs and CALL/RET single steps using FreeDOS DEBUG."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

BASE = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--dosbox', type=Path, required=True)
    parser.add_argument('--debug', type=Path, required=True)
    args = parser.parse_args()
    stage = Path(tempfile.mkdtemp(prefix='fibonacci-', dir=BASE / '.build'))
    for file in ('fib.exe', 'fib_c.exe'):
        shutil.copyfile(BASE / 'bin' / file, stage / file)
    shutil.copyfile(BASE / '.build/ftrace.exe', stage / 'ftrace.exe')
    shutil.copyfile(args.debug.resolve(), stage / 'debug.com')
    commands = ['@echo off']
    runs = []
    for kind, exe in [('asm', 'fib'), ('c', 'fib_c')]:
        for n in range(1, 101):
            stem = kind[0] + str(n)
            (stage / (stem + '.in')).write_bytes((str(n) + '\r\n').encode('ascii'))
            commands.append(exe + ' < ' + stem + '.in > ' + stem + '.txt')
            runs.append((kind, n, stage / (stem + '.txt')))
    invalids = ['', '0', '-1', '101', 'abc', '1a', '99999999999999999999', ' 10']
    invalid_runs = []
    for kind, exe in [('asm', 'fib'), ('c', 'fib_c')]:
        for index, value in enumerate(invalids):
            stem = 'b' + kind[0] + str(index)
            (stage / (stem + '.in')).write_bytes((value + '\r\n10\r\n').encode('ascii'))
            commands.append(exe + ' < ' + stem + '.in > ' + stem + '.txt')
            invalid_runs.append((kind, value, stage / (stem + '.txt')))

    # Explicit breakpoints are the offsets in the generated fixture listing.
    # T executes exactly one CALL/RET. G skips the arithmetic, stopping at RET.
    debug = ['r', 'u 0 6d', 'g 8', 'd ss:0fc0 l40', 't', 'd ss:0fc0 l40']
    for _ in range(3):
        debug += ['g 37', 'd ss:0fc0 l40', 't', 'd ss:0fc0 l40']
    debug += ['g 1a', 'd ss:0fc0 l40']
    for _ in range(4):
        debug += ['g 6d', 'd ss:0fc0 l40', 't', 'd ss:0fc0 l40', 'd ds:0e l18']
    debug += ['r', 'q']
    (stage / 'trace.in').write_bytes(('\r\n'.join(debug) + '\r\n').encode('ascii'))
    commands += ['debug ftrace.exe < trace.in > trace.txt', 'echo DONE > done.txt', 'exit']
    (stage / 'run.bat').write_bytes(('\r\n'.join(commands) + '\r\n').encode('ascii'))
    env = os.environ.copy()
    env.update(SDL_VIDEODRIVER='dummy', SDL_AUDIODRIVER='dummy', SDL_RENDER_DRIVER='software')
    startup = subprocess.STARTUPINFO() if os.name == 'nt' else None
    if startup:
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = 0
    proc = subprocess.run([str(args.dosbox.resolve()), '--noprimaryconf', '--nolocalconf',
                           '--set', 'output=texture', '--set', 'core=normal', '--set', 'cpu_cycles=max',
                           str(stage / 'run.bat')], cwd=stage, env=env, startupinfo=startup,
                          capture_output=True, timeout=90)
    if proc.returncode or not (stage / 'done.txt').exists():
        raise RuntimeError(proc.stdout.decode(errors='replace') + proc.stderr.decode(errors='replace'))
    result_dir = BASE / 'results'
    a, b = 0, 1
    expected = {}
    for n in range(1, 101):
        a, b = b, a + b
        expected[n] = a
    for kind in ('asm', 'c'):
        records = []
        for item_kind, n, path in runs:
            if item_kind != kind:
                continue
            output = path.read_bytes().decode('ascii')
            match = re.search(r'F\((\d+)\)\s*=\s*(\d+)', output)
            assert match and int(match[1]) == n and int(match[2]) == expected[n], (kind, n, output)
            records.append(dict(n=n, output=output))
        (result_dir / ('fib_' + kind + '_cases.json')).write_text(json.dumps(records, indent=2), encoding='utf-8')
    invalid_records = []
    for kind, value, path in invalid_runs:
        output = path.read_bytes().decode('ascii')
        assert 'Invalid input' in output and re.search(r'F\(10\)\s*=\s*55', output), (kind, value, output)
        invalid_records.append(dict(implementation=kind, input=value, output=output))
    (result_dir / 'invalid_cases.json').write_text(json.dumps(invalid_records, indent=2), encoding='utf-8')
    shutil.copyfile(stage / 'trace.in', result_dir / 'debug_commands.txt')
    shutil.copyfile(stage / 'trace.txt', result_dir / 'debug_trace.txt')
    trace = (stage / 'trace.txt').read_text(encoding='ascii')
    states = [(int(sp, 16), int(ip, 16)) for sp, ip in re.findall(
        r'SP=([0-9A-F]{4})[^\r\n]*\r?\n[^\r\n]*IP=([0-9A-F]{4})', trace)]
    expected_states = [(0x1000, 0), (0x1000, 8), (0xffe, 0x10),
                       (0xff2, 0x37), (0xff0, 0x10), (0xfe4, 0x37),
                       (0xfe2, 0x10), (0xfd6, 0x37), (0xfd4, 0x10),
                       (0xfc8, 0x1a), (0xfd4, 0x6d), (0xfd6, 0x3a),
                       (0xfe2, 0x6d), (0xfe4, 0x3a), (0xff0, 0x6d),
                       (0xff2, 0x3a), (0xffe, 0x6d), (0x1000, 0xb), (0x1000, 0xb)]
    assert states == expected_states, states
    (result_dir / 'TRACE_VERIFICATION.txt').write_text(
        'Actual DEBUG register states: 19/19 matched.\n'
        'Four CALL single steps: SP decreases by 2, correct return IP in active stack.\n'
        'Four RET single steps: SP increases by 2, IP returns to 003A or 000B.\n'
        'Deepest SP=0FC8; initial/final SP=1000; 56 bytes = 4 * 14.\n', encoding='ascii')
    for kind in ('asm', 'c'):
        source = next(path for item_kind, n, path in runs if item_kind == kind and n == 100)
        shutil.copyfile(source, result_dir / ('fib_' + kind + '_100.txt'))
    log = (proc.stdout + proc.stderr).decode('utf-8', errors='replace')
    for value, replacement in ((str(stage), '$STAGE'), (str(args.dosbox.resolve()), '$DOSBOX'),
                               (str(args.dosbox.resolve().parent), '$DOSBOX_DIR')):
        log = log.replace(value.replace('\\', '\\\\'), replacement).replace(value, replacement)
    (result_dir / 'DOSBOX_LOG.txt').write_text(log, encoding='utf-8')
    print('Verified 200 real DOS results and 16 invalid-input recovery cases; captured DEBUG trace.')


if __name__ == '__main__':
    main()
