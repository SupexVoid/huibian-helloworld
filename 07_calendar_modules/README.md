# 实验七：多模块月历与调用指令分析

## 实验内容

读取 1900～2099 年及 1～12 月，输出以星期日开头的月历。程序分成四个独立汇编模块，使用 PUBLIC/EXTRN 声明跨文件接口，并以宏封装重复的初始化和现场保护指令。月历算法及 C 对照分析见[实验六](../06_calendar/README.md)，本实验重点考察目标模块链接、代码段与调用约定。

## 模块与接口

| 翻译单元 | 职责 | 外部接口 |
|---|---|---|
| `src/main.asm` | 初始化 DS，调用输入、计算与显示模块 | 引用 FAR `read_date`、`compute_calendar`、`show_month` |
| `src/data.asm` | 定义并导出 DATASEG 中的年份、月份、结果与字符串 | PUBLIC 数据标签 |
| `src/datecalc.asm` | 独立计算段 CALCCODE，处理公历天数与首日星期 | PUBLIC `compute_calendar FAR` |
| `src/dateio.asm` | 独立输入输出段 CALIO，包装输入与显示过程 | PUBLIC `read_date FAR`、`show_month FAR` |

四个 `.asm` 分别生成 OBJ 后链接为 `bin/calmod.exe`。`.inc` 用于包含数据声明、计算正文、输入输出正文及宏定义，不把包含文件本身计为独立目标模块。`externs.inc` 将共享标签的类型和数据段声明集中管理。

MAINFRAME、CALCFRAME、IOFRAME 分别固定三个代码段的地址帧。FAR 调用保留为 `9A`，返回使用 `RETF`。WLINK 使用 `OPTION NOFARCALLS`，避免将远调用改写成压入 CS 后的近调用。链接后布局见 [calmod.map](results/calmod.map)。

`compute_calendar` 接收 AX 中的年及 DS 中的月，返回 AX=首日星期、CX=月天数，并写回共享结果。输入输出的 FAR 包装过程保存工作寄存器；内部 `print_day` 仍以栈传一个 WORD 参数，建立 BP 帧后取 `[BP+4]`，用 `RET 2` 清理参数。

## 宏与过程的区别

`macros.inc` 定义 `INIT_DATA`、`SAVE_SCRATCH` 和 `RESTORE_SCRATCH`。前者展开数据段初始化，后两者展开成对的 PUSH/POP。它们在汇编时展开，没有宏调用的运行期返回地址；展开后的 PUSH 指令仍会改变 SP。过程则通过 CALL 在运行期转移，并使用 RET/RETF 返回。宏减少重复源码，但多处展开会增加机器码体积；过程能共享同一段机器码，但需要遵守参数和现场保护约定。

## 同段、跨文件和跨段 CALL 的比较

独立观察程序 `bin/calltest.exe` 由 `trace_main.asm`、`trace_same.asm`、`trace_far.asm` 三个模块组成。前两个模块的同名 PUBLIC 段合并；第三个模块使用不同地址帧。

| 情形 | 本次装入后的机器码 | 调用前后 CS:IP | SP 变化 | 返回指令 |
|---|---|---|---|---|
| 同文件、同代码段 | `E8 C8 00` | `0842:0005 → 0842:00D0` | `1000 → 0FFE` | `C3` / RET |
| 不同文件、合并为同代码段 | `E8 D5 00` | `0842:0008 → 0842:00E0` | `1000 → 0FFE` | `C3` / RET |
| 不同代码段 | `9A 00 00 51 08` | `0842:000B → 0851:0000` | `1000 → 0FFC` | `CB` / RETF |

这些地址来自[DEBUG 单步记录](results/call_debug_trace.txt)，重装程序后的段值可能不同。跨文件并不自动意味着 FAR：最终代码段是否相同，以及声明的调用距离，决定使用哪一种指令。

NEAR CALL 的 `E8 rel16` 相对下一条指令计算目标，只压入返回 IP。第一个调用的栈顶字节为 `08 00`，即返回 IP=0008；第二个为 `0B 00`。FAR CALL 的立即地址按 offset16、segment16 编码，先保存 CS、再保存下一条 IP，因此当前栈顶依次为 IP 与 CS。本次栈转储为 `10 00 42 08`，即 IP=0010、CS=0842。RETF 后恢复 `0842:0010`，SP 回到 1000。

[call_trace_states.json](results/call_trace_states.json) 保存 16 个解析自原始 DEBUG 输出的寄存器状态。观察过程中的 CALL 与 RET 都用 T 单步执行，同时转储 SS:SP 的活动栈。

## 短跳、近跳、远跳和条件跳转范围

观察程序还包含以下指令，代码与[机器码清单](results/trace_main.disasm.txt)、DEBUG 记录相互对应：

| 类型 | 本次机器码或形式 | 地址处理 |
|---|---|---|
| 短跳 | `EB 01` | 下一条 IP 加有符号 rel8，范围 -128～127 |
| 近跳 | `E9 A5 00` | 下一条 IP 加 rel16，CS 不变；本例越过 160 字节填充区 |
| 远跳 | `EA offset16 segment16` | 同时修改 CS 与 IP，不保存返回地址 |
| 8086 条件跳转 | `75 03` | 使用 rel8；本例条件不成立时越过后面的近跳 |

对超出 rel8 的条件目标，可用“条件取反，短跳过一条近 JMP”的结构。本例的 `JNE short condition_false / JMP near ptr long_target` 使真正的远距离同段目标由 E9 到达；若直接让 8086 的 Jcc 跨越整个填充区，则超出单字节位移范围。

## 构建、运行与复核

在仓库根目录执行，工具路径替换为本机安装位置：

```powershell
python scripts/build_advanced.py --watcom C:\WATCOM --only 7
python scripts/run_advanced.py --dosbox C:\DOSBox\dosbox.exe --only 7
python scripts/trace_calls.py --dosbox C:\DOSBox\dosbox.exe --debug C:\FreeDOS\DEBUG.COM
```

逐模块编译、链接命令见 [build_log.txt](results/build_log.txt)，输入输出样例见 [2026 年 11 月](results/calmod_2026_11.txt)。[calendar_validation.json](results/calendar_validation.json) 记录 1900～2099 全部 2400 个月的独立校验计数与输出摘要散列，样例原始输出保存在 `calendar_cases.json`。输入边界及重输记录见 `invalid_cases.json`。

本实验的定位与修正过程见[开发与调试日志](DEVELOPMENT_LOG.md)。
