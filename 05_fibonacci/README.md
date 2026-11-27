# 实验五：递归求斐波那契数列

## 实验目的与环境

使用 8086 汇编实现递归过程、寄存器传参、十进制输入输出及多字大整数运算；通过 DEBUG 观察近调用与返回对堆栈的影响，并与 C 编译器产生的真实汇编比较。

工具为 Open Watcom V2 的 WASM、WCC、WLINK、WDIS，运行环境为 DOSBox Staging 0.83.0，调试器为 FreeDOS DEBUG。目标是 16 位实模式 DOS EXE，汇编与 C 编译均指定 `-0`，C 使用 small 内存模型。

## 输入、输出与范围

键盘输入十进制整数 `n`，要求 `1≤n≤100`。数列定义为 `F(0)=0`、`F(1)=1`、`F(n)=F(n-1)+F(n-2)`。程序输出实际输入的下标和精确值，例如：

```text
Enter n (1..100): 100
F(100) = 354224848179261915075
```

空行、0、负数、101、非数字、数字与字母混合、过长数字和前导空格均被拒绝，显示以 `Invalid input` 开头的信息并重新输入。合法输入由 1～3 个数字组成，允许如 `010` 这样的前导零，输出下标规范化为 `10`。F(0) 是内部递归基例，交互输入范围从 1 开始。

## 算法与数据表示

直接写两次递归调用会重复计算，无法高效完成 n=100。本实验仍执行真实递归，但每层仅递归一次，返回相邻项对：

```text
Pair(0) = (0, 1)
Pair(n-1) = (A, B)  =>  Pair(n) = (B, A+B)
```

`FibPair` 返回后，数组 `fib_a` 表示 F(n)，数组 `fib_b` 表示 F(n+1)。基例正确；若子调用得到 `(F(k),F(k+1))`，更新后为 `(F(k+1),F(k)+F(k+1))`，所以不变式对每层成立。n=100 时还保存 F(101)=573147844013817084101。

每个数组由六个 16 位字组成，以 10000 为基数、低位在前。六字容量为 `10000^6-1=10^24-1`，足以保存上述两个 21 位整数。逐位加法最大中间值为 `9999+9999+1=19999`，小于 65536，不会发生字长溢出。超过 9999 时减去 10000，并向下一字传递进位 1。这里的进位由 DX 显式保存，不依赖二进制 CF 代替十进制分组进位。

F(100) 的低位优先分组是 `[5075,6191,1792,4848,5422,3]`；输出时最高非零组不补零，后续每组严格输出四位，重建为 `3|5422|4848|1792|6191|5075`。复杂度为 O(6n)=O(n)，大整数数组占 24 字节，递归栈为 O(n)。数组共享，因此该过程采用单次、串行调用方式。

## 汇编过程约定与堆栈

`FibPair` 是 near 过程，入口 `BX=n`、`DS` 指向数据段；结果写入 `fib_a` 与 `fib_b`。AX、BX、CX、DX、SI、DI 均被保存并恢复，标志位不保证。过程内执行 `DEC BX / CALL FibPair`，返回后继续六字加法，最终 `RET`，因此不是循环伪装的递归。

每层入栈顺序为：CALL 保存的返回 IP，然后依次 PUSH AX、BX、CX、DX、SI、DI；退出时按 DI、SI、DX、CX、BX、AX 的逆序恢复，RET 最后弹出 IP。每层共占 `2+6×2=14` 字节。n=100 包含 n=0 基例，共 101 层，最大递归占用 `101×14=1414` 字节。

源程序 `.STACK 1000h` 和链接器 `option stack=4096` 声明 4096 字节堆栈。DOS 装载 MZ EXE 时，根据 EXE 头初始化 SS:SP；DEBUG 实测入口 SP=1000H。DS 则在 main 中用 `MOV AX,@data / MOV DS,AX` 初始化。递归内部没有 DOS 中断，打印只在递归全部返回后执行，因此打印临时栈不会与 101 层递归同时累积。

Stack Overflow 的原因是入栈需求超过已分配的堆栈，使向低地址增长的 SP 越过栈底并破坏数据；8086 实模式不提供现代进程式栈页保护。增加递归深度、遗漏 POP、在每层分配大数组都可能导致该问题。本程序通过输入上界、六字共享数组、严格对称保存恢复及 4096 字节栈控制该风险。手写汇编本身不自动做运行时边界检查，不能将无界输入直接送入递归。

## DEBUG 实际单步记录

完整原始输出保存在 `results/debug_trace.txt`，命令在 `results/debug_commands.txt`。为避免键盘和打印中断干扰观察，调试小程序固定 BX=3，调用正文与 `src/fib.asm` 完全相同的 `FibPair`。`scripts/build.py` 从源文件提取该过程生成 `results/ftrace.source.asm` 和 `.build/ftrace.exe`，不另写替代算法。下表来自真实 DEBUG 寄存器记录，本次装载 CS=0740H、SS=0749H；重新运行时段值可改变。

| 单步位置 | 单步前 SP | 单步后 SP | 单步后 IP | 说明 |
|---|---:|---:|---:|---|
| 0008 CALL 0010，BX=3 | 1000 | 0FFE | 0010 | 栈顶写入返回 IP=000B |
| 0037 CALL 0010，BX=2 | 0FF2 | 0FF0 | 0010 | 栈顶写入 003A |
| 0037 CALL 0010，BX=1 | 0FE4 | 0FE2 | 0010 | 栈顶写入 003A |
| 0037 CALL 0010，BX=0 | 0FD6 | 0FD4 | 0010 | 栈顶写入 003A |
| 006D RET，基例已恢复六寄存器 | 0FD4 | 0FD6 | 003A | 从当前栈顶取回递归返回地址 |
| 006D RET，BX=1 | 0FE2 | 0FE4 | 003A | 第二次返回 |
| 006D RET，BX=2 | 0FF0 | 0FF2 | 003A | 第三次返回 |
| 006D RET，BX=3 | 0FFE | 1000 | 000B | 返回主程序，SP 完全恢复 |

最深层完成六次 PUSH 后，在 001A 断点处 SP=0FC8H，消耗 `1000H-0FC8H=56` 字节，恰好为 `4×14`。内存窗口中 `SS:0FFE` 的字节 `0B 00` 是小端存储的 000BH，`SS:0FD4` 的 `3A 00` 是 003AH。最后 DS:000E 的首字为 0002H，DS:001A 的首字为 0003H，验证返回结果对 `(F(3),F(4))=(2,3)`。

DEBUG 的 `G` 只用于到达 CALL/RET 前的断点，`T` 执行该条 CALL/RET，前后均执行栈转储；没有用 G 跨过被观察的调用或返回。调试器陷阱中断会写入当前 SP 以下的非活动区域，因此应以当前 SP 指向的活动栈为准，不能把栈底残留字节误认作仍在使用的数据。`TRACE_VERIFICATION.txt` 核验全部 19 个实际寄存器状态。

## C 与编译器汇编分析

`src/fib.c` 是 C89 实现，`unsigned int` 在此目标上为 16 位，没有使用 long long，也未把大整数交给宿主 Python 计算。Python 只在程序运行结束后独立校验结果。

`results/fib_c.disasm.txt` 是 WDIS 对真实 `.obj` 的反汇编，`fib_c.generated.asm` 是 WDIS 的汇编形式，`fib_c.annotated.asm` 保留相同指令并追加中文注释。已去除含本机构建路径的调试信息区；对象文件中的地址尚待链接重定位，`CALL` 字节的 0000 位移不应被误读为最终 EXE 的目标地址。WDIS 输出头的 `.386p/.387` 属于工具格式，本次实际编译参数为 `-0`。

| 真实对象代码偏移 | 指令或结构 | 含义 |
|---|---|---|
| 0000～0007 | PUSH AX、MOV AX,001CH、CALL __STK、POP AX | 暂存寄存器参数，执行 Watcom 栈检查，恢复参数 |
| 0008～0010 | 六次 PUSH、MOV BP,SP、SUB SP,000EH | 保存寄存器，建立栈帧并分配 14 字节局部空间 |
| 0014 | MOV [BP-000C],AX | 形参 n 由 AX 传递并存入本层栈帧 |
| 0055～0059 | MOV AX,[BP-000C]、DEC AX、CALL fib_pair_ | n-1 的真实递归调用 |
| 0092 | CMP WORD PTR [BP-0004],2710H | 与十进制基数 10000 比较 |
| 00B9 | ADD WORD PTR [BP-0004],D8F0H | 模 65536 下等价于减 10000，D8F0H=65536-10000 |
| 00DB～00E3 | MOV SP,BP、逆序 POP、RET | 回收局部量与保存寄存器，恢复调用者 IP |
| 02B5～02B8 | MOV AX,[BP-0006]、CALL fib_pair_ | main 将合法 n 经 AX 送入过程 |
| 02BE～02C6 | PUSH n、PUSH 格式串、CALL printf_、ADD SP,4 | printf 是可变参数函数，使用栈传参并由调用方清理 |

C 递归层的持久占用为六个保存字 12 字节、局部空间 14 字节、返回地址 2 字节，即 28 字节；101 层为 2828 字节。main 保存寄存器与局部空间共 20 字节，连同其返回地址 22 字节。运行库启动和 `__STK` 仍有额外短暂开销，不能把 2828 当成整个 C 程序的全部用栈量。4096 字节为其保留余量；真实 C EXE 已完成全部 1～100 输入，编译器保留的 `__STK` 同时提供边界检查。输入与 printf 调用均不位于递归内部。

## 复现方法与实验结果

在仓库根目录执行（工具路径可按安装位置调整）：

```powershell
python 05_fibonacci/scripts/build.py --watcom ../../work/tools/watcom
python 05_fibonacci/scripts/capture.py --dosbox ../../work/tools/dosbox/dosbox-staging-v0.83.0/dosbox.exe --debug ../../work/tools/freedos-debug/BIN/DEBUG.COM
python -m unittest scripts.verify_advanced.AdvancedResults.test_fibonacci_all_inputs_and_large_value scripts.verify_advanced.AdvancedResults.test_fibonacci_invalid_input
```

编译命令要点：WASM `-q -0`；WCC `-q -0 -ms -od -d2 -bt=dos`；WLINK `system dos option stack=4096`。完整实际命令和诊断见 `results/BUILD_LOG.txt`。

汇编与 C 各 100 个合法输入全部通过，16 个非法输入恢复案例全部通过；F(1)=1、F(2)=1、F(10)=55、F(100)=354224848179261915075。逐例原始 DOS 输出保存在 `fib_asm_cases.json`、`fib_c_cases.json`、`invalid_cases.json`，F(100) 另保存独立文本文件。DEBUG 四次 CALL 与四次 RET 单步栈变化均吻合 near 调用语义，最终 SP 与入口完全一致。
