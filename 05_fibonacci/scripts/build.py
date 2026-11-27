"""Build the 8086 DOS programs and a DEBUG fixture from the SAME FibPair text."""
import argparse
import os
from pathlib import Path
import re
import subprocess

BASE = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--watcom', type=Path, required=True)
    args = parser.parse_args()
    watcom = args.watcom.resolve()
    tools = watcom / 'binnt64'
    env = os.environ.copy()
    env.update(WATCOM=str(watcom), INCLUDE=str(watcom / 'h'))
    env['PATH'] = str(tools) + os.pathsep + str(watcom / 'binnt') + os.pathsep + env['PATH']
    for name in ('bin', 'results', '.build'):
        (BASE / name).mkdir(exist_ok=True)
    log = []

    def run(command, cwd=BASE / 'src'):
        result = subprocess.run([str(x) for x in command], cwd=cwd, env=env,
                                capture_output=True, text=True)
        log.append('$ ' + ' '.join(str(x).replace(str(watcom), '$WATCOM') for x in command))
        log.append(result.stdout + result.stderr)
        if result.returncode:
            raise RuntimeError(log[-1])

    for source, stem in [('fib.asm', 'fib'), ('fib.c', 'fib_c')]:
        if source.endswith('.asm'):
            run([tools / 'wasm.exe', '-q', '-0', '-fo=../.build/' + stem + '.obj', source])
        else:
            run([tools / 'wcc.exe', '-q', '-0', '-ms', '-od', '-d2', '-bt=dos',
                 '-fo=../.build/' + stem + '.obj', source])
        run([tools / 'wlink.exe', 'system', 'dos', 'option', 'quiet', 'option', 'stack=4096',
             'option', 'map=../.build/' + stem + '.map', 'name', '../bin/' + stem + '.exe',
             'file', '../.build/' + stem + '.obj'])
        run([tools / 'wdis.exe', '-l=../results/' + stem + '.disasm.txt', '../.build/' + stem + '.obj'])
        listing = BASE / 'results' / (stem + '.disasm.txt')
        text = listing.read_text().split('Segment: .debug_info', 1)[0]
        text = re.sub(r'^Module: .*', 'Module: ' + source, text)
        listing.write_text(text, encoding='utf-8')
        if stem == 'fib_c':
            run([tools / 'wdis.exe', '-a', '-l=../results/fib_c.generated.asm', '../.build/fib_c.obj'])
            generated = BASE / 'results/fib_c.generated.asm'
            generated.write_text(generated.read_text().split('`.debug_info`', 1)[0].rstrip() + '\n\t\tEND\n', encoding='utf-8')
            annotations = {
                'mov\t\tax,1cH': '编译器申请检查 28 字节的递归栈空间。',
                'call\t\tnear ptr __STK': 'Watcom 运行库的栈边界检查，属于真实编译输出。',
                'push\t\tbp': '保存调用者 BP，随后建立当前栈帧。',
                'mov\t\tbp,sp': 'BP 固定定位局部变量；SP 继续向低地址分配空间。',
                'sub\t\tsp,0eH': '递归函数为局部量和临时量保留 14 字节。',
                'call\t\tnear ptr fib_pair_': '真实近调用；参数通过 AX 传递，递归调用处为 n-1；返回 IP 入栈。',
                'cmp\t\tword ptr -4[bp],2710H': '2710H=10000，判断这一位是否向高位进位。',
                'add\t\tword ptr -4[bp],0d8f0H': 'D8F0H 在 16 位模运算中等价于减 10000。',
                'mov\t\tsp,bp': '回收当前函数的局部栈空间。',
                'ret': '从 SS:SP 弹出返回 IP，SP 增加 2。',
                'call\t\tnear ptr printf_': '可变参数 printf 使用栈传参，后续 ADD SP 由调用者清理。',
            }
            annotated = ['; 本文件的指令来自真实 WDIS 输出；仅在行末添加中文分析。',
                         '; -0 指定 8086；WDIS 文件头的 .386p/.387 是格式声明，不代表使用这些指令。']
            for line in generated.read_text(encoding='utf-8').splitlines():
                note = annotations.get(line.strip())
                annotated.append(line + (' ; ' + note if note else ''))
            (BASE / 'results/fib_c.annotated.asm').write_text('\n'.join(annotated) + '\n', encoding='utf-8')

    source = (BASE / 'src/fib.asm').read_text(encoding='utf-8')
    routine = source.split('FibPair PROC NEAR', 1)[1].split('FibPair ENDP', 1)[0]
    fixture = '''; Auto-extracted FibPair, n=3, no input/output calls during recursion.
.8086
.MODEL small
.STACK 1000h
.DATA
fib_a DW 6 DUP(0)
fib_b DW 6 DUP(0)
.CODE
start:
    mov ax,@data
    mov ds,ax
    mov bx,3
    call FibPair
    mov ax,4c00h
    int 21h
FibPair PROC NEAR''' + routine + '\nFibPair ENDP\nEND start\n'
    (BASE / '.build/ftrace.asm').write_text(fixture, encoding='utf-8')
    (BASE / 'results/ftrace.source.asm').write_text(fixture, encoding='utf-8')
    run([tools / 'wasm.exe', '-q', '-0', '-fo=ftrace.obj', 'ftrace.asm'], BASE / '.build')
    run([tools / 'wlink.exe', 'system', 'dos', 'option', 'quiet', 'option', 'stack=4096',
         'name', 'ftrace.exe', 'file', 'ftrace.obj'], BASE / '.build')
    run([tools / 'wdis.exe', '-l=../results/ftrace.disasm.txt', 'ftrace.obj'], BASE / '.build')
    listing = BASE / 'results/ftrace.disasm.txt'
    listing.write_text(re.sub(r'^Module: .*', 'Module: ftrace.asm', listing.read_text()), encoding='utf-8')
    (BASE / 'results/BUILD_LOG.txt').write_text('\n'.join(log), encoding='utf-8')
    print('Built fib.exe, fib_c.exe, and the identical-routine DEBUG fixture.')


if __name__ == '__main__':
    main()
