"""Capture genuine DEBUG single steps for near, cross-file near and far calls."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import uuid

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--dosbox', type=Path, required=True)
    parser.add_argument('--debug', type=Path, required=True)
    args = parser.parse_args()
    base = ROOT / '07_calendar_modules'
    stage = ROOT / '.run' / ('calltrace-' + uuid.uuid4().hex[:8])
    stage.mkdir(parents=True)
    commands = ['r', 'u cs:ip l 30', 't', 't', 'r']
    for index in range(3):
        commands += ['t', 'd ss:sp l 8']
        if index == 2:
            commands += ['u cs:0000 l 7']
        commands += ['t', 't', 'r']
    commands += ['u cs:ip l 30', 'u cs:00bf l 5', 'g', 'q']
    data = ('\r\n'.join(commands) + '\r\n').encode('ascii')
    (base / 'debug/calltest.dbg').write_bytes(data)
    (stage / 'trace.dbg').write_bytes(data)
    shutil.copyfile(base / 'bin/calltest.exe', stage / 'calltest.exe')
    shutil.copyfile(args.debug.resolve(), stage / 'debug.com')
    (stage / 'run.bat').write_bytes(
        b'@echo off\r\ndebug calltest.exe < trace.dbg > trace.txt\r\necho DONE > done.txt\r\nexit\r\n')
    env = os.environ.copy()
    env.update(SDL_VIDEODRIVER='dummy', SDL_AUDIODRIVER='dummy', SDL_RENDER_DRIVER='software')
    startup = None
    if os.name == 'nt':
        startup = subprocess.STARTUPINFO()
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = 0
    result = subprocess.run([str(args.dosbox.resolve()), '--noprimaryconf', '--nolocalconf',
                             '--set', 'output=texture', str(stage / 'run.bat')],
                            cwd=stage, env=env, startupinfo=startup, capture_output=True, timeout=60)
    if result.returncode or not (stage / 'done.txt').exists():
        raise RuntimeError(result.stderr.decode('utf-8', errors='replace'))
    raw = (stage / 'trace.txt').read_bytes()
    text = raw.decode('ascii').replace('\r', '')
    states = []
    pattern = (r'AX=[^\n]*?SP=([0-9A-F]{4})[^\n]*\n'
               r'DS=[^\n]*?SS=([0-9A-F]{4}) CS=([0-9A-F]{4}) IP=([0-9A-F]{4})[^\n]*\n([^\n]*)')
    for sp, ss, cs, ip, instruction in re.findall(pattern, text):
        states.append(dict(sp=sp, ss=ss, cs=cs, ip=ip, instruction=instruction))
    if not states:
        raise AssertionError(text)
    initial = int(states[0]['sp'], 16)
    if not any(int(s['sp'], 16) == initial - 2 for s in states):
        raise AssertionError('NEAR CALL stack change not captured')
    far = [s for s in states if int(s['sp'], 16) == initial - 4]
    if not far or not any(s['cs'] != states[0]['cs'] for s in far):
        raise AssertionError('FAR CALL CS/SP change not captured')
    if int(states[-1]['sp'], 16) != initial or states[-1]['cs'] != states[0]['cs']:
        raise AssertionError('Call sequence did not restore CS/SP')
    if 'Call and jump trace complete.' not in text or 'Program terminated normally' not in text:
        raise AssertionError('DEBUG target did not terminate normally')
    (base / 'results/call_debug_trace.txt').write_bytes(raw)
    (base / 'results/call_trace_states.json').write_text(
        json.dumps(states, indent=2) + '\n', encoding='utf-8', newline='\n')
    print(f'Captured {len(states)} real register states; NEAR -2, FAR -4, CS/SP restored.')


if __name__ == '__main__':
    main()
