# 实验六反汇编与控制转移分析

以下偏移取自实际 `results/calendar.disasm.txt` 和 `results/calendar_c.disasm.txt`，均是对应对象文件内的段相对偏移。链接时尚未解析的地址由 OMF 重定位修正。

## SHORT、NEAR、FAR

| 位置 | 实际编码 | 作用 |
|---|---|---|
| MAINCODE:0098 | `EB 2D` | SHORT JMP，2 字节；下一条 IP=009Ah，加 2Dh 到 00C7h |
| MAINCODE:00E9 | `E9 0F 00` | NEAR JMP，3 字节；下一条 IP=00ECh，加 000Fh 到 00FBh，CS 不变 |
| MAINCODE:0000 | `EA 00 00 00 00` | FAR JMP，5 字节；段和偏移由链接器重定位，执行后同时改变 CS:IP |
| CALCCODE:0005 | `EA 05 00 00 00` | FAR JMP 回 MAINCODE:0005；段值仍由链接确定 |
| MAINCODE:000B | `9A 0A 00 00 00` | FAR CALL 到 CALCCODE:000A，压入返回 CS 与 IP；不是普通 NEAR CALL |
| CALCCODE:0099 | `CB` | RETF，恢复 IP 与 CS，与 FAR CALL 成对 |
| MAINCODE:0144 | `C2 02 00` | RET 2，近返回后额外移除 2 字节日期参数 |

8086 SHORT 相对位移是有符号 8 位，范围为相对“下一条指令”的 -128—127 字节。NEAR 相对位移为有符号 16 位；实模式 16 位 IP 在当前 CS 中计算。FAR 是段间直接指针（立即数偏移16位、段16位），不限于相对位移。

8086 的条件跳转只有短格式，不能把 80386 的 `0F 8x rel16` 当作 8086 指令。源程序对解析错误路径明确使用条件反转跳板：

```asm
jnc short ry_range
jmp near ptr ry_invalid
ry_range:
```

实际 MAINCODE:00E7 为 `73 03`（JAE/JNC，同为 CF=0），跨过 3 字节 NEAR JMP 到 00ECh。即使未来错误处理块扩展到短条件位移范围外，条件跳转仍只越过该 NEAR JMP，NEAR JMP 承担远距离的段内转移。当前相邻块不强求跨过 127 字节；本例有意显式展示稳定的实现方式。循环 `LOOP/JCXZ` 同样只有 rel8，需要扩展时也必须用局部跳板。

## 栈帧与三种传参

NEAR CALL 压入 2 字节返回 IP。`print_day` 随后 PUSH BP、MOV BP,SP，因此旧 BP 在 `[BP]`，返回 IP 在 `[BP+2]`，调用者压入的日期在 `[BP+4]`。`RET 2` 先恢复返回 IP，再移除日期 WORD。若把这个过程改成 FAR，返回地址占 4 字节，日期应改为 `[BP+6]`；本程序没有混用这两种布局。

`compute_calendar FAR` 直接使用寄存器 AX 年和 DS 中的月，不从调用栈读取参数，所以 FAR 返回地址的额外 WORD 不影响其接口。DS 在跨代码段调用时保持不变；CS 与 DS 各司其职。CALCCODE 中通过月偏移访问月天数、星期偏移，输出同时经 AX/CX 和 DS 结果变量返回。

## C 的真实生成代码

编译选项是 `-0 -ms -od -d2 -bt=dos`。WDIS 文本头自动输出 `.386p/.387`，这是反汇编器的通用汇编模式声明，并非 WCC 的目标选项；列出的程序指令使用 8086 指令集。没有把该自动声明改写成伪造的编译记录。

* `_TEXT:017B` 的 `compute_calendar_` 建立 BP 帧；018D、0190、0193 分别把 AX（年）、DX（月）、BX（days 指针）存入局部槽。默认 Watcom 寄存器调用约定决定这些位置，不能一概宣称 C 形参都经栈传递。
* `_TEXT:02B0—02B9` 的调用点依次使用 `LEA BX,[BP-8]`、`MOV DX,[BP-0Ah]`、`MOV AX,[BP-0Ch]`、`CALL compute_calendar_`，直接验证上述约定。
* `_TEXT:012D` 常数 `0190h=400`；0140 使用位掩码 `0003h` 检查年是否整除4；014A 常数 `0064h=100`。DIV 后 DX 为余数，TEST DX,DX 配合短路分支完成完整公历闰年规则。
* `_TEXT:01CB—020B` 实现星期公式：两次 SHR 算除4，DIV 计算除100、除400，ADD 表项，再除7并把余数 DX 搬到 AX 返回。即使 `-od`，编译器仍会采用合法的指令选择（如除4的移位），不意味着高层循环被开启优化。
* `_TEXT:02C4—02D3` 把月份字符串指针、年、格式串压栈，CALL printf_ 后 ADD SP,6。可变参数 stdio 实际经栈传递，调用者清栈；它与普通内部函数的寄存器参数并存。
* `_TEXT:0308—0313` 把日期与 `%2u` 格式串压栈，调用后 ADD SP,4。字段宽度来自 C 格式串，汇编版本用 `print_day` 显式补一个前导空格。
* `_TEXT:006F—007C` 展示了 C 编译器也使用短 Jcc 加 NEAR JMP 的组合。对象文件中 CALL 的 `00 00` 是链接重定位，不表示运行时“调用下一条”。

`calendar_c.annotated.asm` 保留实际 WDIS 生成代码行，仅添加解释性注释；注释副本与原始生成稿可逐行排除注释后核对。
