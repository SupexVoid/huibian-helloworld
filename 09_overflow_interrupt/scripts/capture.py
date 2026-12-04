"""Capture and independently verify real DOS 8086 INT 4 program runs.

Supply --dosbox or DOSBOX; no emulator or generated output is simulated.
Each run keeps its unmodified ASCII DOS output in the results JSON.
"""
import argparse
import datetime
import hashlib
import json
import os
from pathlib import Path
import random
import re
import shutil
import subprocess
import tempfile

BASE = Path(__file__).resolve().parents[1]
BOUNDARIES = [-32768, -32767, -16384, -1, 0, 1, 16384, 32766, 32767]
SEED = 0x808604
INVALID = [
    ['add'], ['sub', '1'], ['add', '1', '2', '3'], ['mul', '1', '2'],
    ['add', '32768', '0'], ['add', '-32769', '0'],
    ['sub', '0', '32768'], ['sub', '0', '-32769'],
    ['add', 'abc', '1'], ['sub', '1', '1x'], ['add', '-', '0'],
    ['sub', '0', '+'], ['add', '--1', '2'], ['sub', '1.0', '2'],
    ['add', '99999999999999999999', '1'],
    ['sub', '0', '-99999999999999999999'],
]


def fields(line):
    return dict(re.findall(r'(\w+)=([^\s]+)', line))


def require(condition, message):
    if not condition:
        raise AssertionError(message)


def validate_case(row, op=None, a=None, b=None):
    actual = (row['op'], int(row['a']), int(row['b']))
    if op is not None:
        require(actual == (op, a, b), f'Operands changed: {actual} != {(op, a, b)}')
    op, a, b = actual
    require(op in ('add', 'sub'), f'Unknown operation: {op}')
    require(-32768 <= a <= 32767 and -32768 <= b <= 32767, 'Operand out of range')
    exact = a + b if op == 'add' else a - b
    ua, ub = a & 0xffff, b & 0xffff
    raw = exact & 0xffff
    cf = int(ua + ub > 0xffff) if op == 'add' else int(ua < ub)
    of = int(not -32768 <= exact <= 32767)
    require(int(row['result']) == exact, f'Incorrect 32-bit result: {row}')
    require(int(row['raw'], 16) == raw, f'Incorrect raw result: {row}')
    require((int(row['cf']), int(row['of']), int(row['hits'])) == (cf, of, of),
            f'Incorrect CF/OF/INTO count: {row}')
    before, after = int(row['before'], 16), int(row['after'], 16)
    # Independently calculate all six arithmetic flags, not just displayed CF/OF.
    pf = int((raw & 0xff).bit_count() % 2 == 0)
    af = int(bool((ua ^ ub ^ raw) & 0x10))
    arithmetic = cf | (pf << 2) | (af << 4) | (int(raw == 0) << 6)
    arithmetic |= (int(bool(raw & 0x8000)) << 7) | (of << 11)
    require(before & 0x08d5 == arithmetic, f'Arithmetic FLAGS mismatch: {row}')
    require(before == after, f'FLAGS changed after INTO/IRET: {row}')
    sp = int(row['sp_before'], 16)
    require(sp == int(row['sp_after'], 16), f'Stack did not balance: {row}')
    if of:
        require(int(row['saved'], 16) == before, f'Wrong saved interrupt FLAGS: {row}')
        entry = int(row['entry'], 16)
        require(entry & 0x0300 == 0, f'ISR entry IF/TF not cleared: {row}')
        require(entry == before & ~0x0300, f'ISR entry FLAGS changed: {row}')
        require(int(row['frame_sp'], 16) == (sp - 6) & 0xffff, f'Wrong INT frame SP: {row}')
        require(int(row['isr_ax'], 16) == raw, f'ISR AX does not contain raw arithmetic result: {row}')
        require(int(row['cs'], 16) != 0 and int(row['ip'], 16) != 0,
                f'Interrupt return address absent: {row}')
    else:
        require(all(int(row[key], 16) == 0 for key in ('saved', 'entry', 'frame_sp')),
                f'No-overflow run retained ISR state: {row}')
    return cf, of


def validate_output(output, expected=None, count=1):
    lines = output.splitlines()
    vector_lines = [line for line in lines if line.startswith('VECTOR ')]
    restore_lines = [line for line in lines if line.startswith('RESTORE ')]
    require(len(vector_lines) == len(restore_lines) == 1, 'Missing or duplicate vector evidence')
    vector, restored = fields(vector_lines[0]), fields(restore_lines[0])
    for value in (vector['old'], vector['new'], restored['current']):
        require(re.fullmatch(r'[0-9A-Fa-f]{4}:[0-9A-Fa-f]{4}', value) is not None,
                f'Malformed vector address: {value}')
    require(vector['active'] == '1' and vector['old'] != vector['new'], 'INT 4 not hooked')
    require(restored['ok'] == '1' and restored['current'] == vector['old'], 'INT 4 not restored')
    require(lines.count('STATUS=PASS') == 1, 'Program did not report PASS')
    rows = [fields(line) for line in lines if line.startswith('CASE ')]
    require(len(rows) == count, f'Expected {count} cases, got {len(rows)}')
    return [validate_case(row, *(expected or (None, None, None))) for row in rows]


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2, ensure_ascii=True) + '\n', encoding='utf-8')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--dosbox', type=Path, default=os.environ.get('DOSBOX'))
    args = parser.parse_args()
    if args.dosbox is None:
        parser.error('provide --dosbox or set DOSBOX')
    dosbox = args.dosbox.resolve()
    exe = BASE / 'bin/overflow.exe'
    require(dosbox.is_file(), f'DOSBox executable missing: {dosbox}')
    require(exe.is_file(), f'Build the DOS executable first: {exe}')
    run_root = BASE / '.run'
    run_root.mkdir(exist_ok=True)
    stage = Path(tempfile.mkdtemp(prefix='capture-', dir=run_root))
    shutil.copyfile(exe, stage / 'overflow.exe')
    rng = random.Random(SEED)
    tests = [(op, a, b) for op in ('add', 'sub') for a in BOUNDARIES for b in BOUNDARIES]
    tests += [(rng.choice(('add', 'sub')), rng.randint(-32768, 32767),
               rng.randint(-32768, 32767)) for _ in range(100)]
    commands = ['@echo off']
    for index, (op, a, b) in enumerate(tests):
        stem = f'c{index:04d}'
        commands += [f'echo ZERO > {stem}.rc', f'overflow {op} {a} {b} > {stem}.txt',
                     f'if errorlevel 1 echo NONZERO >> {stem}.rc']
    commands += ['echo ZERO > demo.rc', 'overflow > demo.txt',
                 'if errorlevel 1 echo NONZERO >> demo.rc']
    for index, argv in enumerate(INVALID):
        stem = f'i{index:04d}'
        commands += [f'overflow {" ".join(argv)} > {stem}.txt',
                     f'if errorlevel 3 echo GE3 > {stem}.rc',
                     f'if errorlevel 2 echo GE2 >> {stem}.rc',
                     f'if errorlevel 1 echo GE1 >> {stem}.rc']
    commands += ['echo DONE > done.txt', 'exit']
    (stage / 'run.bat').write_bytes(('\r\n'.join(commands) + '\r\n').encode('ascii'))
    env = os.environ.copy()
    env.update(SDL_VIDEODRIVER='dummy', SDL_AUDIODRIVER='dummy', SDL_RENDER_DRIVER='software')
    startup = None
    if os.name == 'nt':
        startup = subprocess.STARTUPINFO()
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = 0
    proc = subprocess.run([str(dosbox), '--noprimaryconf', '--nolocalconf',
                           '--set', 'output=texture', '--set', 'core=normal',
                           '--set', 'cpu_cycles=max', str(stage / 'run.bat')],
                          cwd=stage, env=env, startupinfo=startup,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120)
    require(proc.returncode == 0 and (stage / 'done.txt').is_file(),
            'DOSBox failed to finish:\n' + proc.stdout.decode('utf-8', errors='replace'))
    records, invalid_records, flag_pairs = [], [], set()
    for index, (op, a, b) in enumerate(tests):
        stem = f'c{index:04d}'
        output = (stage / (stem + '.txt')).read_bytes().decode('ascii')
        require((stage / (stem + '.rc')).read_text().strip() == 'ZERO', f'Nonzero DOS exit: {stem}')
        flag_pairs.update(validate_output(output, (op, a, b)))
        records.append(dict(op=op, a=a, b=b, output=output))
    require(flag_pairs == {(0, 0), (0, 1), (1, 0), (1, 1)}, 'Missing CF/OF combination')
    demo = (stage / 'demo.txt').read_bytes().decode('ascii')
    require((stage / 'demo.rc').read_text().strip() == 'ZERO', 'Demo returned nonzero')
    validate_output(demo, count=8)
    for index, argv in enumerate(INVALID):
        stem = f'i{index:04d}'
        output = (stage / (stem + '.txt')).read_bytes().decode('ascii')
        rc = (stage / (stem + '.rc')).read_text().splitlines()
        require(rc == ['GE2', 'GE1'], f'Expected DOS exit code 2: {argv}, {rc}')
        require('Invalid input' in output and 'VECTOR ' not in output and 'CASE ' not in output,
                f'Invalid input hooked vector or ran arithmetic: {argv}, {output}')
        invalid_records.append(dict(argv=argv, output=output, exit_code=2))
    results = BASE / 'results'
    results.mkdir(exist_ok=True)
    write_json(results / 'cases.json', records)
    write_json(results / 'invalid_cases.json', invalid_records)
    shutil.copyfile(stage / 'demo.txt', results / 'demo.txt')
    samples = [('add', 32767, 1), ('add', -32768, -1), ('sub', -32768, 1), ('sub', 0, 1)]
    for op, a, b in samples:
        sample = next(item for item in records if (item['op'], item['a'], item['b']) == (op, a, b))
        name = f'{op}_{"m" if a < 0 else ""}{abs(a)}_{"m" if b < 0 else ""}{abs(b)}.txt'
        (results / name).write_bytes(sample['output'].encode('ascii'))
    write_json(results / 'validation.json', {
        'captured_at': datetime.datetime.now(datetime.timezone(datetime.timedelta(hours=8))).isoformat(),
        'runtime': 'DOSBox Staging; core=normal (real 16-bit DOS executable)',
        'binary_sha256': hashlib.sha256(exe.read_bytes()).hexdigest(),
        'oracle': 'Independent Python integer arithmetic, unsigned carry/borrow and arithmetic FLAGS',
        'boundary_values': BOUNDARIES, 'boundary_cases': 2 * len(BOUNDARIES) ** 2,
        'random_seed': SEED, 'random_cases': 100,
        'expected_cases': len(tests), 'executed_cases': len(records),
        'demo_cases': 8, 'invalid_cases': len(invalid_records),
        'total_program_invocations': len(records) + len(invalid_records) + 1,
        'cf_of_combinations': [list(pair) for pair in sorted(flag_pairs)],
        'checks': ['signed 32-bit repaired result', 'raw 16-bit result', 'CF and OF',
                   'INTO count equals OF', 'all six arithmetic FLAGS', 'IRET preserves FLAGS',
                   'balanced caller SP', 'six-byte interrupt frame', 'saved interrupt FLAGS',
                   'IF and TF cleared on handler entry', 'handler AX equals raw result',
                   'nonzero interrupt return CS:IP', 'original INT 4 vector restored',
                   'invalid input exits 2 before vector installation'],
        'failures': 0,
    })
    print(f'Verified {len(records)} real DOS cases, 8 demo cases, and {len(invalid_records)} invalid invocations.')


if __name__ == '__main__':
    main()
