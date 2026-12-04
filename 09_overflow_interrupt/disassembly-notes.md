# C 内联汇编与中断服务程序的反汇编分析

## 清单来源

[overflow_c.disasm.txt](results/overflow_c.disasm.txt) 是 WDIS 的机器码、段内偏移与符号清单；[overflow_c.generated.asm](results/overflow_c.generated.asm) 为同一目标模块导出的汇编文本；[overflow_c.annotated.asm](results/overflow_c.annotated.asm) 保留全部指令、常量和标签，逐段添加中文注释。清单不包含 DWARF 调试元数据。

文件顶部 `.387`、`.386p` 是 WDIS 导出文本的汇编器模式声明，不能据此认为程序使用了 386 指令。实际 C 编译参数含 `-0 -ms -od -bt=dos`，ISR 声明 `.8086`，应以机器码和真实指令判断。C 运行库的启动、栈检查和格式化输出由链接器加入；此处 C 清单对应 overflow_c.obj。

## 低字、INTO 与高字的对应关系

下表偏移位于本次 C 目标模块的 `_TEXT` 段内，链接后的运行地址须结合 MAP 和装入基址，不可直接把这些值用作 DEBUG 绝对地址。

| 位置 | 指令或机器码 | 作用 |
|---|---|---|
| 0025h | `03 C3` / ADD AX,BX | 执行低字加法，产生 CF、OF |
| 0027h～002Fh | PUSHF、POP、MOV | 记录 FLAGS 和 SP，不改变算术标志 |
| 0030h | `CE` / INTO | OF=1 时进入自定义向量 4 |
| 0031h～003Ch | MOV、PUSHF、POP、MOV | 返回后记录 SP/FLAGS，保存低字 |
| 003Dh | `13 D7` / ADC DX,DI | 用低字进位完成高字加法 |
| 0071h | `2B C3` / SUB AX,BX | 执行低字减法 |
| 007Ch | `CE` / INTO | 减法的条件溢出中断入口 |
| 0089h | `19 FA` / SBB DX,DI | 用低字借位完成高字减法 |

`add_words_` 与 `subtract_words_` 的序言分别保存 BX、CX、DX、SI、DI、BP，并调用运行库栈检查；尾声逆序恢复。内联汇编里先用 CWD 得到两个高字，后续 ADD/SUB 与 ADC/SBB 构成同一次多字运算。中间没有破坏 CF 的算术指令，ISR 的 IRET 恢复原 FLAGS。

`signed_result_` 把两个字重建为 long。`run_case_` 的比较与条件跳转用于独立核对执行后的结果，未取代 INTO。实际生成清单中无 JO/JNO 指令。

## ISR 的栈偏移和返回

[isr.disasm.txt](results/isr.disasm.txt) 中 `overflow_isr_` 为 70 字节。0000h PUSH BP，0001h MOV BP,SP，随后保存其余八个寄存器。0010h PUSHF 抓取入口标志；此时先前只执行 PUSH/MOV，不会改写算术标志。

0015h、001Bh、0021h 分别从 `[BP+2]`、`[BP+4]`、`[BP+6]` 读取 CPU 保存的 IP、CS、FLAGS。BP 寻址默认使用 SS，因此这些访问不会误读已经建立的 DS。0032h 的 `[BP-2]` 取得例程保存的 AX，也就是低字运算结果。0038h INC 更新次数，最后从 003Ch 开始恢复寄存器，0045h 的 `CF` 是 IRET 的机器码。

IRET 同时恢复返回地址与 FLAGS；普通 RET/RETF 无法完整弹出该中断帧。实际帧和返回状态见 [DEBUG 说明](DEBUG_NOTES.md)。ISR 清单中没有 DOS 中断或过程调用。
