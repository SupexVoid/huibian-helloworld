"""Run experiments 5-8 in DOSBox, checking results against independent Python oracles."""
import argparse
import calendar
from datetime import datetime, timedelta, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import uuid

ROOT = Path(__file__).resolve().parents[1]
FIB = '05_fibonacci'
CAL = '06_calendar'
MOD = '07_calendar_modules'
SAL = '08_salary'


def save(folder, name, value):
    (ROOT / folder / 'results' / name).write_text(
        json.dumps(value, ensure_ascii=False, indent=2) + '\n', encoding='utf-8', newline='\n')


def check_month(text, year, month):
    lines = text.replace('\r', '').splitlines()
    title = f'{year} {calendar.month_name[month]}'
    positions = [i for i, line in enumerate(lines) if line.strip() == title]
    if len(positions) != 1:
        raise AssertionError((year, month, 'missing title', text))
    lines = lines[positions[0] + 1:]
    expected = [' '.join(f'{d:2d}' if d else '  ' for d in week).rstrip()
                for week in calendar.Calendar(6).monthdayscalendar(year, month)]
    actual = [line.rstrip() for line in lines[1:] if line.strip()]
    if lines[0].strip() != 'Su Mo Tu We Th Fr Sa' or actual != expected:
        raise AssertionError((year, month, actual, expected, text))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--dosbox', required=True, type=Path)
    parser.add_argument('--only', choices=('5', '6', '7', '8', 'all'), default='all')
    args = parser.parse_args()
    run_date = datetime.now(timezone(timedelta(hours=8))).date().isoformat()
    dosbox = args.dosbox.resolve()
    stage = ROOT / '.run' / ('advanced-' + uuid.uuid4().hex[:10])
    stage.mkdir(parents=True)
    commands = ['@echo off']
    jobs = []

    def add(folder, program, input_text, kind, metadata):
        index = len(jobs)
        short = f'x{index:05d}'
        source = ROOT / folder / 'bin' / (program + '.exe')
        if not (stage / source.name).exists():
            shutil.copyfile(source, stage / source.name)
        redirect = ''
        if input_text is not None:
            (stage / (short + '.in')).write_bytes(input_text.encode('ascii'))
            redirect = ' < ' + short + '.in'
        commands.append(program + redirect + ' > ' + short + '.txt')
        jobs.append(dict(folder=folder, program=program, kind=kind, output=short + '.txt', **metadata))

    if args.only in ('5', 'all'):
        for program in ('fib', 'fib_c'):
            for n in range(1, 101):
                add(FIB, program, f'{n}\r\n', 'fib', dict(n=n))
        for bad in ('', '0', '101', '-1', 'abc', '1a', '99999999999999999999', ' 10'):
            for program in ('fib', 'fib_c'):
                add(FIB, program, bad + '\r\n10\r\n', 'fib_invalid', dict(input=bad))
    cal_programs = []
    if args.only in ('6', 'all'):
        cal_programs.extend(((CAL, 'calendar'), (CAL, 'calendar_c')))
    if args.only in ('7', 'all'):
        cal_programs.append((MOD, 'calmod'))
    for folder, program in cal_programs:
        for year in range(1900, 2100):
            for month in range(1, 13):
                add(folder, program, f'{year}\r\n{month}\r\n', 'calendar', dict(year=year, month=month))
        for bad in ('1899', '2100', '', 'abc', '99999999999999999999'):
            add(folder, program, bad + '\r\n2026\r\n11\r\n', 'calendar_invalid', dict(input='year:' + bad))
        for bad in ('0', '13', 'abc', ''):
            add(folder, program, '2026\r\n' + bad + '\r\n11\r\n', 'calendar_invalid', dict(input='month:' + bad))
    if args.only in ('7', 'all'):
        add(MOD, 'calltest', None, 'calltest', {})
    if args.only in ('8', 'all'):
        add(SAL, 'salary', None, 'salary', {})
    commands.extend(('echo DONE > done.txt', 'exit'))
    (stage / 'run.bat').write_bytes(('\r\n'.join(commands) + '\r\n').encode('ascii'))
    env = os.environ.copy()
    env.update(SDL_VIDEODRIVER='dummy', SDL_AUDIODRIVER='dummy', SDL_RENDER_DRIVER='software')
    startup = None
    if os.name == 'nt':
        startup = subprocess.STARTUPINFO()
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = 0
    print(f'Executing {len(jobs)} DOS programs; stage {stage.name}', flush=True)
    process = subprocess.run([str(dosbox), '--noprimaryconf', '--nolocalconf', '--set', 'output=texture',
                              '--set', 'core=normal', '--set', 'cpu_cycles=max', str(stage / 'run.bat')],
                             env=env, cwd=stage, startupinfo=startup, capture_output=True, timeout=240)
    if process.returncode or not (stage / 'done.txt').exists():
        raise RuntimeError(process.stderr.decode('utf-8', errors='replace'))
    fib_cases = {'fib': [], 'fib_c': []}
    invalid_fib = []
    selected = {}
    invalid_cal = {}
    reports = {}
    fib_expected = {}
    a, b = 0, 1
    for n in range(1, 101):
        a, b = b, a + b
        fib_expected[n] = a
    samples = {(1900, 1), (1900, 2), (1900, 12), (1999, 12), (2000, 1), (2000, 2),
               (2000, 3), (2004, 2), (2026, 2), (2026, 11), (2026, 12), (2099, 2), (2099, 12)}
    for job in jobs:
        path = stage / job['output']
        data = path.read_bytes()
        text = data.decode('ascii')
        kind, program, folder = job['kind'], job['program'], job['folder']
        if kind == 'fib':
            match = re.search(r'F\((\d+)\)\s*=\s*(\d+)', text)
            if match is None or int(match[1]) != job['n'] or int(match[2]) != fib_expected[job['n']]:
                raise AssertionError(job | dict(text=text))
            fib_cases[program].append(dict(n=job['n'], output=text))
            if program == 'fib' and job['n'] in (1, 2, 10, 24, 47, 93, 100):
                (ROOT / FIB / 'results' / f'n{job["n"]:03d}.txt').write_bytes(data)
        elif kind == 'fib_invalid':
            if 'Invalid input' not in text or not re.search(r'F\(10\)\s*=\s*55', text):
                raise AssertionError(job | dict(text=text))
            invalid_fib.append(dict(program=program, input=job['input'], output=text))
        elif kind == 'calendar':
            check_month(text, job['year'], job['month'])
            key = (folder, program)
            if key not in reports:
                reports[key] = dict(tested_months=0, failures=[], output_sha256=hashlib.sha256())
                selected[key] = []
            reports[key]['tested_months'] += 1
            reports[key]['output_sha256'].update(data)
            if (job['year'], job['month']) in samples:
                selected[key].append(dict(year=job['year'], month=job['month'], output=text))
            if (job['year'], job['month']) == (2026, 11):
                (ROOT / folder / 'results' / (program + '_2026_11.txt')).write_bytes(data)
        elif kind == 'calendar_invalid':
            if 'Invalid input' not in text:
                raise AssertionError(job | dict(text=text))
            check_month(text, 2026, 11)
            invalid_cal.setdefault(folder, []).append(dict(program=program, input=job['input'], output=text))
        elif kind in ('salary', 'calltest'):
            (ROOT / folder / 'results' / (kind + '.txt')).write_bytes(data)
    if fib_cases['fib']:
        save(FIB, 'fib_asm_cases.json', fib_cases['fib'])
        save(FIB, 'fib_c_cases.json', fib_cases['fib_c'])
        save(FIB, 'invalid_cases.json', invalid_fib)
    for (folder, program), report in reports.items():
        report['output_sha256'] = report['output_sha256'].hexdigest()
        report['date'] = run_date
        report['program'] = program
        name = 'calendar_asm_cases.json' if program == 'calendar' else 'calendar_c_cases.json'
        if folder == MOD:
            name = 'calendar_cases.json'
        save(folder, name, selected[(folder, program)])
        save(folder, program + '_validation.json', report)
        if program != 'calendar_c':
            save(folder, 'calendar_validation.json', report)
        save(folder, 'invalid_cases.json', invalid_cal[folder])
    summary = dict(date=run_date, scope=args.only, executed_programs=len(jobs),
                   fibonacci_inputs=len(fib_cases['fib']) + len(fib_cases['fib_c']),
                   calendar_months=sum(r['tested_months'] for r in reports.values()),
                   status='passed')
    report_dir = ROOT / 'docs/debugging'
    report_dir.mkdir(parents=True, exist_ok=True)
    (report_dir / f'{run_date}-advanced-run.json').write_text(
        json.dumps(summary, indent=2) + '\n', encoding='utf-8', newline='\n')
    print(json.dumps(summary), flush=True)
    if args.only == 'all':
        subprocess.run([os.sys.executable, str(ROOT / 'scripts/verify_advanced.py')], check=True)


if __name__ == '__main__':
    main()
