"""Build experiments 5-8 from each directory's explicit multi-module manifest."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
FOLDERS = ('05_fibonacci', '06_calendar', '07_calendar_modules', '08_salary')


def build(folder, watcom):
    base = ROOT / folder
    manifest = json.loads((base / 'build.json').read_text(encoding='utf-8'))
    tools = watcom / ('binnt64' if (watcom / 'binnt64').exists() else 'binnt')
    env = os.environ.copy()
    env.update(WATCOM=str(watcom), INCLUDE=str(watcom / 'h'))
    env['PATH'] = str(tools) + os.pathsep + str(watcom / 'binnt') + os.pathsep + env['PATH']
    for sub in ('bin', '.build', 'results'):
        (base / sub).mkdir(exist_ok=True)
    log = []

    def run(args):
        command = [str(x) for x in args]
        proc = subprocess.run(command, cwd=base / 'src', env=env, capture_output=True)
        output = (proc.stdout + proc.stderr).decode('utf-8', errors='replace')
        log.extend(['$ ' + ' '.join(command).replace(str(watcom), '$WATCOM'), output])
        if proc.returncode:
            raise RuntimeError(folder + ': ' + output)

    for program in manifest['programs']:
        objects = []
        for source in program['sources']:
            path = Path(source)
            stem = path.stem + ('_c' if path.suffix.lower() == '.c' else '')
            obj = Path('../.build') / (stem + '.obj')
            if path.suffix.lower() == '.c':
                run([tools / 'wcc.exe', '-q', '-0', '-ms', '-od', '-d2', '-bt=dos',
                     '-fo=' + str(obj), source])
            else:
                run([tools / 'wasm.exe', '-q', '-0', '-fo=' + str(obj), source])
            objects.append(obj)
            result = '../results/' + stem
            run([tools / 'wdis.exe', '-l=' + result + '.disasm.txt', obj])
            listing = base / 'results' / (stem + '.disasm.txt')
            text = listing.read_text(encoding='utf-8')
            text = text.split('Segment: .debug_info', 1)[0]
            text = text.replace(str((base / 'src' / source).resolve()), source)
            listing.write_text(text, encoding='utf-8', newline='\n')
            if path.suffix.lower() == '.c':
                run([tools / 'wdis.exe', '-a', '-l=' + result + '.generated.asm', obj])
                listing = base / 'results' / (stem + '.generated.asm')
                text = listing.read_text(encoding='utf-8')
                text = text.split('`.debug_info`', 1)[0].rstrip() + '\n\t\tEND\n'
                listing.write_text(text, encoding='utf-8', newline='\n')
        name = program['name']
        args = [tools / 'wlink.exe', 'system', 'dos', 'option', 'quiet',
                'option', 'stack=' + str(program.get('stack', 4096)),
                'option', 'map=../results/' + name + '.map',
                'name', '../bin/' + name + '.exe']
        if not any(Path(source).suffix.lower() == '.c' for source in program['sources']):
            # Keep literal FAR opcodes for single-step instruction experiments.
            args.extend(['option', 'nofarcalls'])
        for obj in objects:
            args.extend(['file', obj])
        run(args)
        map_path = base / 'results' / (name + '.map')
        if map_path.exists():
            content = map_path.read_text(encoding='utf-8', errors='replace')
            for path, replacement in ((str(watcom), '$WATCOM'), (str(ROOT), '$REPO')):
                content = re.sub(re.escape(path), lambda _: replacement, content, flags=re.I)
            map_path.write_text(content, encoding='utf-8', newline='\n')
        print('Built', folder + '/bin/' + name + '.exe', flush=True)
    (base / 'results/build_log.txt').write_text('\n'.join(log), encoding='utf-8', newline='\n')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--watcom', required=True, type=Path)
    parser.add_argument('--only', choices=('5', '6', '7', '8', 'all'), default='all')
    args = parser.parse_args()
    folders = FOLDERS if args.only == 'all' else (FOLDERS[int(args.only) - 5],)
    for folder in folders:
        build(folder, args.watcom.resolve())


if __name__ == '__main__':
    main()
