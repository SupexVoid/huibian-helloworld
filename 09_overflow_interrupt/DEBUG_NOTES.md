# INT 4 / INTO / IRET 的真实 DEBUG 记录

`ovtrace.asm` 是独立的汇编调试入口，与 C 主程序链接同一份 `isr.obj`。
它通过 DOS `INT 21H/AH=35H` 保存、读回向量，通过 `AH=25H` 安装、恢复向量；
两组算术均直接执行 `INTO`，没有用 `JO/JNO` 代替中断。
正常执行路径先恢复向量，再输出信息、退出。中断服务例程内没有 DOS 调用。

先按 `build.json` 编译，再从仓库根目录运行：

```powershell
python 09_overflow_interrupt/scripts/trace.py --dosbox C:\DOSBox\dosbox.exe --debug C:\FreeDOS\DEBUG.COM
```

脚本首先用一次只执行 `R/Q` 的 DEBUG 会话确定 EXE 装入基址，再根据链接 MAP
生成带实际段地址的 DEBUG 命令。`debug/*.dbg` 保存原始命令，
`results/*trace*.txt` 和 `results/overflow_into_t_probe.txt` 保存未经改写的真实输出，
`results/overflow_trace_states.json` 保存机器解析的寄存器、内存字和断言结果。
段地址随装入环境变化，重新运行会重新生成，不能将本次地址当作永久常量。

本次主记录 `results/overflow_debug_trace.txt` 中：

| 观察点 | 实测结果 |
| --- | --- |
| IVT 第 4 项 `0000:0010`，安装前 | `F4 00 70 00`，即 `0070:00F4` |
| 安装后 | `06 00 91 07`，即共享 ISR 的 `0791:0006` |
| 恢复后 | `F4 00 70 00`，与原值完全相同 |
| `FFFFH + 1`，OF=0 的 `INTO` | FLAGS=`0257H`，CF=1；IP 从 `0048H` 到 `0049H`，SP=`0400H`，计数保持 0 |
| `7FFFH + 1`，OF=1 的 `INTO` | FLAGS=`0A96H`，CF=0；进入 `0791:0006`，SP 从 `0400H` 到 `03FAH`，计数最终为 1 |
| CPU 六字节栈帧 `SS:03FA` | `6D 00 87 07 96 0A`，依次为返回 IP=`006DH`、CS=`0787H`、FLAGS=`0A96H` |
| ISR 最早的 `PUSHF` 记录 | `0896H`，IF=0、TF=0；记录发生在 `INC` 修改标志之前 |
| `IRET` 后 | `0787:006D`，SP=`0400H`，AX=`8000H`，FLAGS=`0A96H`；两组算术前后 FLAGS/SP 均一致 |

主记录在 OF=1 的 `INTO` 处使用 `G ISR地址`，在 ISR 的第一条 `PUSH BP`
之前停住，再查看 `D SS:SP L 6`。这样可以观察未被例程压栈改变的 CPU 六字节帧，
也避免 DEBUG 单步使用的 TF 混入这份主记录。CPU 保存的是 `INTO` 后一条指令的地址。

## 单步 `T` 的实测差异

另一个完整会话 `results/overflow_into_t_probe.txt` 专门对 OF=1 的 `INTO` 使用 `T`。
本版本 FreeDOS DEBUG 没有停在 ISR 第一条指令，而是在整个 ISR 返回后，
又执行了返回点的 `PUSHF` 才停下：`CS:IP=0787:006E`、`SP=03FEH`。
因此不能把这次 `T` 后的 SP 误认为 INTO 的六字节 CPU 帧。

这次 ISR 记录的被中断 FLAGS=`0B96H`，比 `G` 会话多 TF 位 `0100H`；
入口 FLAGS 仍为 `0896H`，同时清除了 IF 和 TF。它提供了 TF 在真实单步环境中
被 CPU 保存、随后清除的证据。两次会话都恢复原向量并正常退出。
主记录的返回 FLAGS 比较使用 `G` 会话；`T` 会话作为调试器行为的单独证据保留。
