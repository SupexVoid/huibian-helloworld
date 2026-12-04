# 实验九背景报告：算术溢出、INTO 与中断处理

本文说明本实验的体系结构依据及适用范围。实验对象为 8086 指令集下的 16 位 DOS 实模式程序；现代操作系统和高级语言的行为用于比较，不作为 DOS 程序的运行前提。资料核对日期：2026 年 12 月 4 日。

## 一、CF 与 OF 分别回答什么问题

对同一组二进制位，处理器可以同时给出无符号和有符号运算的状态。对 `ADD/SUB` 而言，`CF` 位于 FLAGS 第 0 位，记录无符号加法的最高位进位或减法的借位；`OF` 位于第 11 位，表示按补码有符号数解释时，数学结果超出当前目的操作数位宽的表示范围。不能用 `CF` 代替 `OF` 判断有符号溢出。[Intel SDM 卷 1，§3.4.3.1，印刷页 3-16～3-17](https://cdrdv2-public.intel.com/929351/253665-093-sdm-vol-1.pdf#page=80)

以 16 位为例，无符号范围为 0～65535，有符号范围为 −32768～32767。依据上述定义可得到以下对照；表内值均指 16 位指令执行后的状态。

| 指令及操作数位型 | 保留的结果位型 | CF | OF | 解释 |
|---|---:|---:|---:|---|
| `7FFFh + 0001h` | `8000h` | 0 | 1 | 无符号 32768 可表示；有符号 32767＋1 不可表示 |
| `FFFFh + 0001h` | `0000h` | 1 | 0 | 无符号 65535＋1 发生进位；有符号 −1＋1 正常 |
| `8000h + FFFFh` | `7FFFh` | 1 | 1 | 有符号 −32768＋(−1) 超出下界，同时有无符号进位 |
| `0000h − 0001h` | `FFFFh` | 1 | 0 | 无符号需要借位；有符号 0−1 正常 |
| `8000h − 0001h` | `7FFFh` | 0 | 1 | 无符号 32768−1 正常；有符号 −32768−1 超出下界 |

因此，“OF＝1”应准确表述为“该结果无法用当前位宽的有符号数完整表示”。它是否构成业务错误，要看程序约定：若要求精确的有符号结果，就必须处理；若在执行预定的无符号或模运算，则不能仅凭 OF 宣布整个计算错误。这里的数学解释也不能直接替代 C 语言规则，后文另述。

## 二、从运算标志到 4 号中断

`ADD/SUB` 更新标志，但不会因为 OF＝1 自动调用 4 号处理程序。`INTO` 才是本实验显式加入的检查点：OF＝0 时顺序继续，OF＝1 时产生向量 4 的溢出异常 `#OF`。该异常属于 trap，保存的返回地址指向 `INTO` 后面的指令，而不是此前的 `ADD/SUB`。[Intel SDM 卷 3A，Event 4—Overflow Exception，印刷页 7-30](https://cdrdv2-public.intel.com/929359/253668-093-sdm-vol-3a.pdf#page=232)

`INTO` 的机器码是单字节 `CEh`；普通 `INT 4` 编码为 `CD 04`，会无条件请求向量 4。两者不能直接替换，否则“无溢出不进入处理程序”的实验条件就丢失了。`INTO` 在 64 位模式中无效，因而本实验应在指定的 16 位环境中执行。[Intel SDM 卷 2A，INT n/INTO/INT3/INT1，印刷页 3-467](https://cdrdv2-public.intel.com/929353/253666-093-sdm-vol-2a.pdf#page=585)

在本实验的 16 位实模式中，OF＝1 时的转移过程为：保存 FLAGS，清除 IF、TF，再保存 CS 和返回 IP，并从向量表取得处理程序入口。处理程序刚进入、尚未自行压栈时，栈顶布局如下；本异常没有额外错误码。[Intel SDM 卷 2A，实模式操作定义，印刷页 3-470](https://cdrdv2-public.intel.com/929353/253666-093-sdm-vol-2a.pdf#page=588)

| 相对于入口 SP 的位置 | 内容 |
|---|---|
| `SS:[SP]` | 返回 IP，即 INTO 后的指令 |
| `SS:[SP+2]` | 原 CS |
| `SS:[SP+4]` | 保存的 FLAGS，包括导致此次转移的 OF |

清除 IF 限制可屏蔽外部中断的响应，不等于屏蔽所有异常。处理程序最后应使用 `IRET`，依次恢复 IP、CS、FLAGS；普通近返回或远返回均不能完整恢复此中断栈帧。若保持保存的 FLAGS 不变，返回后原来的 CF、OF 等状态也会恢复。[Intel SDM 卷 2A，IRET/IRETD/IRETQ 指令条目](https://cdrdv2-public.intel.com/929353/253666-093-sdm-vol-2a.pdf)

本实验在 C 的内联汇编中产生指定的 16 位 `ADD/SUB`，紧接着用 `PUSHF` 和普通 `POP` 保存标志快照，再执行 `INTO`。这里不能插入会改写 OF 的算术或比较指令。处理程序记录现场并返回后，主程序再完成显示和扩展位宽的计算；这样能够分别观察“窄位运算结果”“真实中断是否发生”和“宽位数学结果”。

## 三、向量号怎样定位处理程序

经典 8086 实模式的中断向量表 IVT 位于物理地址 `00000h～003FFh`，共 256 个表项，每项 4 字节：低地址的一个字是入口偏移 IP，随后一个字是入口段值 CS。向量 n 的表项起点为 `4n`。8086 的表基址固定；后续 IA-32 处理器虽仍支持实模式，但可通过 IDTR 改变表基址，因此“永远固定在物理零地址”不能泛指所有后续实模式配置。[Intel SDM 卷 3B，§23.1.1，印刷页 23-4](https://cdrdv2-public.intel.com/929360/253669-093-sdm-vol-3b.pdf#page=425)

在本实验采用的标准 DOS 布局下，由 `4×4＝10h` 可推出：

| 向量 4 的字段 | 实模式地址 | 物理地址 |
|---|---|---|
| ISR 入口偏移 | `0000:0010` | `00010h` |
| ISR 入口段值 | `0000:0012` | `00012h` |

这两个地址存放的是处理程序的指针，并不是说处理程序本身必须位于 `0000:0010`。向量号也不是外设 IRQ 号；除法错误为向量 0，溢出异常为向量 4，它们是体系结构规定的不同入口。[Intel SDM 卷 3A，第 7 章异常向量及各异常条目](https://cdrdv2-public.intel.com/929359/253668-093-sdm-vol-3a.pdf)

Open Watcom 的 `_dos_getvect(4)` 返回当前处理程序的远指针，`_dos_setvect(4, handler)` 安装新入口。程序必须先保存原向量，实验结束时恢复，再退出进程；否则向量可能继续指向已释放的程序内存。官方示例也采用“保存—安装—恢复”的顺序。[Open Watcom C Library Reference，_dos_getvect / _dos_setvect](https://open-watcom.github.io/open-watcom-1.9/clib.html#_dos_getvect)

本实验的汇编 ISR 除了依照栈布局记录现场，还须保存并恢复所用通用寄存器及 DS、ES，正确建立数据段访问。硬件自动保存的三个字并不包含这些寄存器。ISR 仅记录数据，输出交给返回后的主程序完成，以便保持处理路径短小、清楚，并避免在此路径调用 DOS 或 `printf`。

## 四、窄位溢出后的“修复”含义

16 位计算留下的低 16 位不能单独还原全部数学结果。本实验先保留操作数和窄位标志，再把有符号操作数符号扩展为 32 位，使用低字 `ADD/SUB` 与高字 `ADC/SBB` 组成多字运算。`ADC/SBB` 传递的是低字产生的 CF，即进位或借位；OF 用于判定有符号窄位是否超界，两者承担不同职责。[Intel SDM 卷 1，§3.4.3.1，多精度运算说明](https://cdrdv2-public.intel.com/929351/253665-093-sdm-vol-1.pdf#page=81)

例如，32767＋1 的窄位结果是 `8000h`，按 16 位有符号数解释为 −32768；扩展后正确结果为 `0000:8000h`，即 32768。−32768−1 的正确 32 位结果则为 `FFFF:7FFFh`，即 −32769。这些例子说明修复是“在更宽的表示中重新得到数学结果”，并非清除 OF 就使原来的 16 位结果变得精确。

## 五、零除、商超界与加减溢出的区别

整数 `DIV/IDIV` 遇到零除数或商不能装入规定目的寄存器时，直接产生除法错误 `#DE`，对应向量 0；它们不通过 `INTO` 请求向量 4。执行除法后的 OF、CF 等算术状态标志未定义，因此“DIV 后用 INTO 检测商超界”没有指令集依据。[Intel SDM 卷 2A，DIV 与 IDIV 的 Flags Affected / Exceptions 条目](https://cdrdv2-public.intel.com/929353/253666-093-sdm-vol-2a.pdf#page=383)

例如，16 位无符号除法的被除数是 `DX:AX`。即便除数非零，商若大于 65535，也会产生除法错误。故“0 号中断只代表除数为零”同样不完整。本实验重点是 `ADD/SUB→OF→INTO→向量4`，不把除法错误处理混入该路径，也不将 INTO 的返回地址规则推广到其他年代、其他类型的异常。

## 六、硬件、操作系统与高级语言的职责

硬件给出指令和异常的规则；操作系统决定如何把异常交付给进程；语言和运行时另行规定表达式的可观察行为。三层不能合并成“溢出必然报错”或“所有零除都由同一个硬件中断处理”。

### 1. 操作系统层

Windows 提供 SEH，能够统一处理硬件和软件异常，异常代码中包括整数零除及整数溢出。但存在这些异常代码，并不意味着普通 x86 `ADD` 一设置 OF，Windows 就会收到异常；仍须先满足相应指令或软件触发机制。[Microsoft：Structured Exception Handling](https://learn.microsoft.com/en-us/windows/win32/debug/structured-exception-handling)、[Microsoft：Hardware exceptions](https://learn.microsoft.com/en-us/cpp/cpp/hardware-exceptions?view=msvc-170)

以已核对的 Linux v6.12 x86 源码为具体例子，`exc_divide_error` 使用 `SIGFPE/FPE_INTDIV`，`exc_overflow` 使用 `SIGSEGV`。因此不能凭“算术异常”的名称把 #OF 一律写成 SIGFPE；也不能把这一版本的内核映射当成所有平台的语言承诺。[Linux v6.12 官方仓库：arch/x86/kernel/traps.c](https://github.com/torvalds/linux/blob/v6.12/arch/x86/kernel/traps.c#L222)

本实验安装的是 DOS 实模式 IVT 处理程序。现代受保护进程的异常处理应通过所在操作系统的接口进行，不能把修改 `0000:0010` 的实验方式直接当成现代用户进程的异常注册方法。

### 2. C、Java 与 Python 的整数规则

| 语言或对象 | 普通整数加减超界 | 整数零除 |
|---|---|---|
| C 的有符号整数 | 若表达式结果无法在其类型中表示，属于未定义行为（UB） | `/`、`%` 的除数为零属于 UB；商不可表示也属 UB |
| C 的无符号整数 | 按最大值加一取模；须结合整数提升后的实际运算类型分析 | 不因无符号而获得零除的定义 |
| Java `int/long` | 普通加减按固定宽度保留低位；可用 `Math.addExact/subtractExact` 检测并抛出异常 | 抛出 `ArithmeticException` |
| Python 内建 `int` | 任意精度，不按 16/32/64 位固定边界回绕；实际仍受内存等资源限制 | 内建除法或取模的零除数引发 `ZeroDivisionError` |

C 的依据为 WG14 的 C11 委员会草案 N1570：§6.5 第 5 段规定不可表示结果的 UB，§6.2.5 第 9 段规定无符号取模，§6.5.5 第 5～6 段规定除法和取模的边界。本文采用该公开草案作为可查阅的一手文本，不将它称为付费 ISO 正式标准全文。[WG14 N1570](https://www.open-std.org/jtc1/sc22/wg14/www/docs/n1570.pdf)

UB 不等于“必然回绕”、必然抛出某个异常或必然产生特定指令。编译器可以依据无 UB 的前提优化代码，所以不能先让 C 有符号表达式溢出，再假定事后的比较检查一定保留。本实验把窄位运算放在指定内联汇编中观察，并在更宽且可表示的类型中计算参考结果，避免用 C 的 UB 充当硬件证据。

Java 普通整数运算不自动报告溢出；一个特别有区分度的例子是 `Integer.MIN_VALUE / -1`：结果仍为 `Integer.MIN_VALUE`，不因该次整数溢出抛出异常。这与 x86 `IDIV` 商不可表示时的硬件规则不同，实现必须满足 Java 语义。[Oracle JLS §4.2.2](https://docs.oracle.com/javase/specs/jls/se21/html/jls-4.html#jls-4.2.2)、[JLS §15.17.2](https://docs.oracle.com/javase/specs/jls/se21/html/jls-15.html#jls-15.17.2)。需要检查加减时，`Math` 的 Exact 方法另有异常保证。[Oracle Math API](https://docs.oracle.com/en/java/javase/25/docs/api/java.base/java/lang/Math.html#addExact(int,int))

Python 的结论限于内建 `int`，不推广到第三方固定宽度数值类型；内存耗尽也不是固定字宽的有符号溢出。整数 `/` 会产生浮点结果，涉及浮点表示时还需另作分析。[Python Numeric Types](https://docs.python.org/3/library/stdtypes.html#numeric-types-int-float-complex)、[Python ZeroDivisionError / MemoryError](https://docs.python.org/3/library/exceptions.html#ZeroDivisionError)

### 3. 浮点数的范围说明

本文中的“零除”和“溢出”主要比较整数。浮点运算还有无穷大、NaN、异常屏蔽及语言规则。例如 Java 浮点除以零可得到无穷大或 NaN，而不是整数零除的 `ArithmeticException`；Python 内建浮点除以零则会抛出 `ZeroDivisionError`。不能把整数向量 0/4 的实验结论照搬到全部浮点运算。[Oracle JLS §15.17.2](https://docs.oracle.com/javase/specs/jls/se21/html/jls-15.html#jls-15.17.2)、[Python 内建异常说明](https://docs.python.org/3/library/exceptions.html#ZeroDivisionError)

## 七、实验应证明的内容

1. 用 CF、OF 不同组合的输入，证明无符号进位/借位和有符号窄位溢出是不同条件。
2. 用同一个处理程序观察 OF＝0 和 OF＝1 两条路径，证明 INTO 的条件触发及中断返回；单独执行无条件 `INT 4` 不能替代此验证。
3. 对照保存的 FLAGS、向量指针及返回地址，证明控制流确实经过已安装的 4 号 ISR。
4. 对照窄位结果和扩展后的精确结果，解释“发生了何种溢出”以及“为什么扩展位宽能够得到本实验输入的数学结果”。

这些证明对应体系结构层的可观测事实；C 的 UB、操作系统信号、Java/Python 异常用于说明边界，不作为本实验已经在各平台上运行验证的结论。
