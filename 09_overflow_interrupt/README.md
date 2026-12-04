# 实验九：重写溢出中断服务程序

## 实验目的与环境

研究 16 位加减法的 CF、OF 标志，使用 C 内联汇编执行 `INTO`，安装自定义 4 号中断服务程序，观察中断栈和 `IRET` 的现场恢复。窄位运算溢出后，以 32 位结果保存精确值。

目标为 8086 指令集、16 位 DOS 实模式、small 内存模型；使用 Open Watcom 的 WCC、WASM、WLINK、WDIS，运行与调试使用 DOSBox Staging 0.83.0 和 FreeDOS DEBUG 2.51。`int/unsigned` 为 16 位，`long` 为 32 位。主程序栈为 4096 字节，调试入口栈为 1024 字节。

## 程序与材料

| 文件 | 内容 |
|---|---|
| [src/overflow.c](src/overflow.c) | 参数检查、C 内联汇编、向量安装与恢复、32 位结果与运行后核对 |
| [src/isr.asm](src/isr.asm) | 两个程序共用的 FAR 中断服务程序，保存现场并以 IRET 返回 |
| [src/ovtrace.asm](src/ovtrace.asm) | 独立 DEBUG 观察入口，提供 OF=0、OF=1 两条路径 |
| [bin/overflow.exe](bin/overflow.exe)、[bin/ovtrace.exe](bin/ovtrace.exe) | DOS 可执行文件 |
| [BACKGROUND.md](BACKGROUND.md) | FLAGS、实模式 IVT、除法错误及 C/Java/Python 的比较与资料依据 |
| [DEBUG_NOTES.md](DEBUG_NOTES.md) | 实际 CS、IP、SP、FLAGS 与中断向量观察；DEBUG 的 T/G 差异 |
| [disassembly-notes.md](disassembly-notes.md) | C 与机器指令对应关系及中文注释清单 |
| [DEVELOPMENT_LOG.md](DEVELOPMENT_LOG.md) | 编码、编译、运行与调试问题记录 |

## 算术与溢出处理

输入范围为 −32768～32767，可选择加法或减法。两个操作数先由 `CWD` 符号扩展；低字执行 `ADD` 或 `SUB` 后，立即保存 FLAGS，再执行 `INTO`。期间的 `MOV`、`PUSHF`、普通 `POP` 不改变算术标志。

- OF=0：INTO 顺序执行，不进入 ISR。
- OF=1：INTO 根据向量 4 转入自定义 ISR；保存计数、返回地址和标志，恢复寄存器后执行 IRET。
- 返回后：保留低字结果，以恢复的 CF 完成高字 `ADC` 或 `SBB`，得到精确的 32 位结果。

程序中不使用 JO/JNO 控制溢出路径。C 中的范围比较只在运算结束后核对结果，不能替代 INTO 的触发。ISR 负责记录现场，32 位结果修正在返回后的内联汇编中完成；仅清除 OF 无法恢复窄位丢失的信息。

CF 表示无符号进位或借位，OF 表示按有符号解释时超出当前位宽，两者不能互相代替。例如：

| 运算 | 低 16 位 | CF | OF | ISR 次数 | 精确结果 |
|---|---|---:|---:|---:|---:|
| 32767 + 1 | 8000h | 0 | 1 | 1 | 32768 |
| −32768 + (−1) | 7FFFh | 1 | 1 | 1 | −32769 |
| −1 + 1 | 0000h | 1 | 0 | 0 | 0 |
| 123 + 456 | 0243h | 0 | 0 | 0 | 579 |
| −32768 − 1 | 7FFFh | 0 | 1 | 1 | −32769 |
| 0 − 1 | FFFFh | 1 | 0 | 0 | −1 |

C 参考表达式在运算前将操作数转为 `long`，避免在 16 位有符号 C 表达式中先发生未定义行为。最后从两个无符号字重建 `long`，也避免依赖超界的有符号窄化转换。

## 中断向量与现场保护

标准 DOS 实模式 IVT 的第 4 项位于 `0000:0010`：前两个字节为入口 IP，后两个为入口 CS。主程序通过 `_dos_getvect(4)` 保存原向量，通过 `_dos_setvect(4, overflow_isr)` 安装并读回验证；完成计算后恢复原向量，再读回核对。参数错误在安装向量前返回，安装读回不符也经过恢复路径。程序不驻留内存。

发生 INTO 中断时，CPU 保存 FLAGS、CS、返回 IP，共 6 字节，栈顶依次为 IP、CS、FLAGS。ISR 的 `PUSH BP / MOV BP,SP` 之后，`SS:[BP+2]`、`[BP+4]`、`[BP+6]` 分别对应这三个值。返回 IP 指向 INTO 的下一条指令。

ISR 保存 BP、AX、BX、CX、DX、SI、DI、DS、ES，共 18 字节，临时 PUSHF 再占 2 字节，含 CPU 帧的最大额外占用为 26 字节。先建立 DS，并在 INC 等修改标志的指令之前保存入口 FLAGS。CPU 进入中断时清除 IF、TF；IRET 从原 CPU 帧恢复 FLAGS，因此高字 ADC/SBB 可以继续使用低字产生的 CF。ISR 内不调用 DOS 或 printf，输出在返回之后进行。

C 与汇编之间通过 PUBLIC/EXTRN 及远入口声明连接。本工具链 C 函数 `overflow_isr` 对应汇编符号 `overflow_isr_`，全局变量 `ov_count` 对应 `_ov_count`。两个 EXE 链接同一份 ISR 源码。

## 构建、运行与结果校验

从仓库根目录执行，工具路径替换为本机安装位置：

```powershell
python 09_overflow_interrupt/scripts/build.py --watcom C:\WATCOM
python 09_overflow_interrupt/scripts/capture.py --dosbox C:\DOSBox\dosbox.exe
python 09_overflow_interrupt/scripts/trace.py --dosbox C:\DOSBox\dosbox.exe --debug C:\FreeDOS\DEBUG.COM
python 09_overflow_interrupt/scripts/verify.py
```

构建依据 [build.json](build.json)，生成两个 EXE、链接 MAP、C 生成汇编及机器码清单。中文注释清单为生成清单的加注版本，重新构建后应对照确认。

DOSBox 中挂载仓库后运行：

```dos
c:
cd 09_overflow_interrupt\bin
overflow
overflow add 32767 1
overflow sub -32768 1
ovtrace
```

无参数时运行八个样例；指定参数时仅运行一次。非法操作、缺少参数、非十进制整数及范围外输入返回错误码 2，且不安装向量。

输出的 `raw` 是低字十六进制值，`result` 是精确的十进制结果，`hits` 是本次 ISR 次数；`before/after` 为 INTO 前后的 FLAGS，`saved/entry` 为中断保存和入口标志；`sp_before/sp_after/frame_sp` 分别表示调用前后及 CPU 帧地址。`RESTORE ok=1` 表示已恢复原向量，`STATUS=PASS` 表示该次内部核对通过。段地址和 SP 以当前运行记录为准。

## 2026-12-04 实验结果

[运行摘要](results/validation.json)记录了 279 次真实 DOS 程序执行：262 次独立合法输入（162 个边界组合、100 个固定种子随机输入）、一次八样例演示、16 次非法输入。共核对 270 个合法算术案例，CF/OF 四种组合全部出现，失败数为 0。Python 校验独立计算整数结果、进位/借位及六个算术标志，不以程序自报 PASS 作为唯一依据。

六组离线检查通过；[DEBUG 状态记录](results/overflow_trace_states.json)的 19 项检查通过。主记录观察到 CPU 压入 6 字节，IRET 恢复返回 CS:IP、SP 和 FLAGS；向量表恢复后四个字节与原值一致。原向量实际为 `0070:00F4`，不把题图中的默认地址当作本机固定值。

运行证据：[默认八样例](results/demo.txt)、[32767＋1](results/add_32767_1.txt)、[−32768−1](results/sub_m32768_1.txt)、[全部合法输入](results/cases.json)、[非法输入](results/invalid_cases.json)、[DEBUG 原始记录](results/overflow_debug_trace.txt)。INTO 的 T 单步会受到调试器 TF 和停点策略影响，其单独记录及说明见 [DEBUG_NOTES.md](DEBUG_NOTES.md)。

本实验说明 16 位加减的中断处理和宽位结果恢复；DIV/IDIV 的零除或商超界属于向量 0，不能以其未定义的 OF 再执行 INTO 判断。现代操作系统和高级语言的差异为资料分析，未声称已在各平台运行验证。
