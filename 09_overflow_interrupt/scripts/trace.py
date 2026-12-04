"""Capture and verify real FreeDOS DEBUG INT 4 / INTO / IRET observations.

Build ovtrace.exe with ovtrace.asm and the same isr.obj used by overflow.exe first.
No CPU or IVT state in the output is synthesized: all observations are parsed
from redirected DEBUG output produced by DOSBox.
"""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import uuid

BASE = Path(__file__).resolve().parents[1]
ROOT = BASE.parent


def registers(text):
    match = re.search(r'AX=[^\n]+\nDS=[^\n]+\n[^\n]+', text)
    if not match:
        raise AssertionError('Missing DEBUG register state: ' + text)
    raw = match.group()
    result = {name.lower(): int(value, 16)
              for name, value in re.findall(r'\b([A-Z]{2})=([0-9A-F]{4})', raw)}
    result['flags_display'] = raw.splitlines()[1].split('IP=')[1][5:].strip()
    result['instruction'] = raw.splitlines()[2]
    return result


def dump_bytes(text):
    data = []
    for line in text.splitlines():
        if not re.match(r'^[0-9A-F]{4}:[0-9A-F]{4} ', line):
            continue
        for index in range(16):
            column = 11 + 3 * index if index < 8 else 35 + 3 * (index - 8)
            cell = line[column:column + 2]
            if re.fullmatch(r'[0-9A-F]{2}', cell):
                data.append(int(cell, 16))
    return data


def words(data):
    assert len(data) % 2 == 0
    return [data[i] | data[i + 1] << 8 for i in range(0, len(data), 2)]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--dosbox', required=True, type=Path)
    parser.add_argument('--debug', required=True, type=Path)
    args = parser.parse_args()
    symbols = {name: (int(seg, 16), int(off, 16))
               for seg, off, name in re.findall(
                   r'^([0-9a-fA-F]{4}):([0-9a-fA-F]{4})[ *+]*\s+(\w+)\s*$',
                   (BASE / 'results/ovtrace.map').read_text(), re.M)}
    stage = ROOT / '.run' / ('ovtrace-' + uuid.uuid4().hex[:8])
    stage.mkdir(parents=True)
    (BASE / 'debug').mkdir(exist_ok=True)
    shutil.copyfile(BASE / 'bin/ovtrace.exe', stage / 'ovtrace.exe')
    shutil.copyfile(args.debug.resolve(), stage / 'debug.com')
    env = os.environ.copy()
    env.update(SDL_VIDEODRIVER='dummy', SDL_AUDIODRIVER='dummy', SDL_RENDER_DRIVER='software')
    startup = None
    if os.name == 'nt':
        startup = subprocess.STARTUPINFO()
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = 0

    def run(commands, name):
        data = ('\r\n'.join(commands) + '\r\n').encode('ascii')
        (stage / 'trace.dbg').write_bytes(data)
        (BASE / ('debug/' + name + '.dbg')).write_bytes(data)
        (stage / 'run.bat').write_bytes(
            b'@echo off\r\ndebug ovtrace.exe < trace.dbg > trace.txt\r\necho DONE > done.txt\r\nexit\r\n')
        (stage / 'done.txt').unlink(missing_ok=True)
        result = subprocess.run([str(args.dosbox.resolve()), '--noprimaryconf', '--nolocalconf',
                                 '--set', 'output=texture', str(stage / 'run.bat')],
                                cwd=stage, env=env, startupinfo=startup,
                                capture_output=True, timeout=60)
        if result.returncode or not (stage / 'done.txt').exists():
            raise RuntimeError(result.stderr.decode('utf-8', errors='replace'))
        raw = (stage / 'trace.txt').read_bytes()
        (BASE / ('results/' + name + '.txt')).write_bytes(raw)
        text = raw.decode('ascii').replace('\r', '')
        parts = re.split(r'^-([^\n]*)\n', text, flags=re.M)
        responses = list(zip(parts[1::2], parts[2::2]))
        assert [c.lower() for c, _ in responses] == [c.lower() for c in commands], text
        return responses

    initial = registers(run(['r', 'q'], 'overflow_load_probe')[0][1])
    load_base = initial['cs'] - symbols['trace_start'][0]

    def address(name):
        seg, off = symbols[name]
        return f'{load_base + seg:04X}:{off:04X}'

    plan = []

    def add(key, command):
        plan.append((key, command))

    add('initial', 'r')
    add('before_install', 'g ' + address('before_install'))
    add('ivt_before', 'd 0000:0010 l 4')
    add('installed', 'g ' + address('installed'))
    add('ivt_installed', 'd 0000:0010 l 4')
    add('of0_before', 'g ' + address('of0_into'))
    add('of0_count_before', 'd ' + address('_ov_count') + ' l 2')
    add('of0_after', 't')
    add('of0_count_after', 'd ' + address('_ov_count') + ' l 2')
    add('of1_before', 'g ' + address('of1_into'))
    # G (with a temporary breakpoint on the ISR's first instruction) avoids
    # injecting DEBUG's single-step TF into the CPU-saved FLAGS frame.
    add('isr_entry', 'g ' + address('overflow_isr_'))
    add('cpu_frame', 'd ss:sp l 6')
    add('of1_after', 'g ' + address('of1_after'))
    add('of1_count_after', 'd ' + address('_ov_count') + ' l 2')
    add('restored', 'g ' + address('restored'))
    add('ivt_restored', 'd 0000:0010 l 4')
    add('snapshots', 'd ' + address('trace_data') + ' l 20')
    for name in ('_ov_saved_ip', '_ov_saved_cs', '_ov_saved_flags', '_ov_entry_flags',
                 '_ov_frame_sp', '_ov_frame_ss', '_ov_saved_ax'):
        add(name, 'd ' + address(name) + ' l 2')
    add('termination', 'g')
    add('quit', 'q')
    responses = run([c for _, c in plan], 'overflow_debug_trace')
    blocks = {key: output for (key, _), (_, output) in zip(plan, responses)}
    states = {key: registers(blocks[key]) for key in
              ('initial', 'before_install', 'installed', 'of0_before', 'of0_after',
               'of1_before', 'isr_entry', 'of1_after', 'restored')}
    assert states['initial'] == initial, 'DOSBox relocation changed between runs'
    memory = {key: words(dump_bytes(blocks[key])) for key in blocks
              if key.startswith(('ivt_', '_ov_')) or key in
              ('cpu_frame', 'snapshots', 'of0_count_before', 'of0_count_after', 'of1_count_after')}
    a, b, entry, after = [states[k] for k in
                          ('of0_before', 'of0_after', 'isr_entry', 'of1_after')]
    before = states['of1_before']
    snap = memory['snapshots']
    isrseg, isroff = symbols['overflow_isr_']
    checks = {
        'ivt_4_at_0000_0010_installed': memory['ivt_installed'] == [isroff, load_base + isrseg],
        'ivt_4_restored': memory['ivt_before'] == memory['ivt_restored'] == snap[:2] == snap[4:6],
        'dos_35_readback_matches_ivt': snap[2:4] == memory['ivt_installed'],
        'of0_into_did_not_enter': memory['of0_count_before'] == memory['of0_count_after'] == [0]
            and b['cs'] == a['cs'] and b['ip'] == symbols['of0_after'][1] and b['sp'] == a['sp'],
        'of0_cf1_of0': snap[6] & 0x801 == 1,
        'of1_cf0_of1': snap[11] & 0x801 == 0x800,
        'of1_into_entered_once': memory['of1_count_after'] == [1] and snap[15] == 1,
        'cpu_pushed_exactly_6_bytes': entry['sp'] == (before['sp'] - 6) & 0xffff,
        'cpu_frame_ip_cs_flags': memory['cpu_frame'] == [symbols['of1_after'][1], before['cs'], snap[11]],
        'entry_if_cleared': ' DI ' in ' ' + entry['flags_display'] + ' ',
        'entry_if_tf_cleared_recorded': memory['_ov_entry_flags'][0] & 0x300 == 0,
        'iret_cs_ip_sp_restored': after['cs'] == before['cs'] and after['ip'] == symbols['of1_after'][1]
            and after['sp'] == before['sp'],
        'iret_flags_restored': snap[6] == snap[7] and snap[11] == snap[12]
            and before['flags_display'] == after['flags_display'],
        'case_sp_restored': snap[8] == snap[9] and snap[13] == snap[14],
        'isr_frame_record_matches_cpu': [memory['_ov_saved_ip'][0], memory['_ov_saved_cs'][0],
            memory['_ov_saved_flags'][0]] == memory['cpu_frame']
            and memory['_ov_frame_sp'][0] == entry['sp'] and memory['_ov_frame_ss'][0] == entry['ss'],
        'arithmetic_ax_preserved': memory['_ov_saved_ax'] == [0x8000] and after['ax'] == before['ax'],
        'normal_termination': 'Overflow DEBUG harness complete; vector restored.' in blocks['termination']
            and 'Program terminated normally' in blocks['termination'],
    }
    # Separately record what this DEBUG version does with T on OF=1 INTO.
    # The primary CPU-frame check above intentionally used G rather than T.
    t_commands = ['r', 'g ' + address('of1_into'), 't', 'd ss:sp l 6',
                  'g ' + address('restored'), 'd 0000:0010 l 4',
                  'd ' + address('_ov_saved_flags') + ' l 2',
                  'd ' + address('_ov_entry_flags') + ' l 2', 'g', 'q']
    t_responses = run(t_commands, 'overflow_into_t_probe')
    t_observation = {'before': registers(t_responses[1][1]),
                     'after_t': registers(t_responses[2][1]),
                     'stack_after_t': words(dump_bytes(t_responses[3][1])),
                     'ivt_restored': words(dump_bytes(t_responses[5][1])),
                     'saved_flags': words(dump_bytes(t_responses[6][1])),
                     'entry_flags': words(dump_bytes(t_responses[7][1]))}
    checks['t_probe_restored_and_terminated'] = (
        t_observation['ivt_restored'] == memory['ivt_before']
        and 'Program terminated normally' in t_responses[8][1])
    checks['t_probe_tf_saved_then_cleared_on_entry'] = (
        t_observation['saved_flags'][0] & 0x300 == 0x300
        and t_observation['entry_flags'][0] & 0x300 == 0)
    output = {'source': 'FreeDOS DEBUG.COM in DOSBox; raw transcript alongside this file',
              'load_base': load_base, 'symbols': symbols, 'commands': dict(plan),
              'states': states, 'memory_words': memory,
              'into_t_probe': t_observation, 'checks': checks}
    (BASE / 'results/overflow_trace_states.json').write_text(
        json.dumps(output, indent=2) + '\n', encoding='utf-8', newline='\n')
    assert all(checks.values()), json.dumps(checks, indent=2)
    print(f'Captured genuine DEBUG states; {len(checks)} INT 4 / INTO / IRET checks passed.')


if __name__ == '__main__':
    main()
