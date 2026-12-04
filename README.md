# 8086 汇编语言实验

本实验以 8086 指令系统和 DOS 中断为基础，分别研究字符串输出、双重循环、整数求和、乘法运算、过程调用以及溢出中断处理。通过汇编程序、C 程序及反汇编分析，观察寄存器、数据段、堆栈和控制转移指令的使用。

## 材料索引与最新复核

[材料与复现说明](SUBMISSION.md) 按九项实验汇总源码、可执行文件、运行记录和调试证据，并列出离线校验与重新构建步骤。2026-12-04 的独立复核重建了 18 个 EXE，散列均与仓库一致，基本及高级实验合计 7564 次程序运行通过。详细结果见[复核报告](docs/debugging/2026-12-04-reproduction.json)。该报告范围为实验一至八；实验九另有 [279 次 DOS 运行摘要](09_overflow_interrupt/results/validation.json)和 [19 项中断现场检查](09_overflow_interrupt/results/overflow_trace_states.json)。

## 实验内容

| 实验 | 文件夹 | 主要内容 |
|---|---|---|
| 一、Hello World | [01_hello_world](01_hello_world) | 汇编与链接；DEBUG 反汇编；直接输入机器码并运行 |
| 二、ASCII 表 | [02_ascii_table](02_ascii_table) | 每行输出 13 个小写字母；LOOP 双重循环；条件转移指令；C 反汇编分析 |
| 三、求和 | [03_sum](03_sum) | 寄存器、数据段和栈内存三种结果存储方式；十进制转换；输入 1～100 的整数求和 |
| 四、九九乘法表 | [04_multiplication](04_multiplication) | 倒三角乘法表；MUL；CALL/RET；过程调用中的寄存器保护与恢复 |
| 五、递归斐波那契数列 | [05_fibonacci](05_fibonacci) | 1～100 精确大整数；线性递归；栈空间与 DEBUG 单步；C 反汇编 |
| 六、公历月历 | [06_calendar](06_calendar) | 1900～2099 公历；双代码段；寄存器、数据段与栈传参；C 反汇编 |
| 七、多模块月历 | [07_calendar_modules](07_calendar_modules) | 四个独立模块；PUBLIC/EXTRN；宏；近、远调用与跳转的机器码比较 |
| 八、工资计算 | [08_salary](08_salary) | 21 年数据；16 字节 TABLE 记录；DWORD 收入与除法；模块化输出 |
| 九、溢出中断 | [09_overflow_interrupt](09_overflow_interrupt) | C 内联汇编；INTO 与自定义 INT 4；IRET、向量恢复；32 位精确结果 |

## 实验环境

- 指令集与目标平台：8086、16 位 DOS，small 内存模型。
- 汇编与 C 编译工具：[Open Watcom V2](https://github.com/open-watcom/open-watcom-v2/releases/tag/Current-build) 的 WASM、WCC、WLINK。
- 反汇编工具：WDIS、FreeDOS DEBUG 2.51。
- 运行环境：[DOSBox Staging 0.83.0](https://github.com/dosbox-staging/dosbox-staging/releases/tag/v0.83.0)。

汇编程序采用 MASM 风格语法；C 程序以 8086 指令集编译，并关闭优化，以便分析变量与指令的对应关系。工具版本和校验值见 [TOOLCHAIN.md](TOOLCHAIN.md)。

## 文件结构

各实验目录中的 `src/` 存放源代码，`bin/` 存放 DOS 可执行程序，`results/` 存放运行记录、机器码和反汇编清单。各目录的 README 说明程序原理与实验步骤。

实验一的 `debug/` 存放 DEBUG 操作脚本与指令分析。实验二至四的 `disassembly-notes.md` 说明 C 语句与汇编指令的对应关系：`*.disasm.txt` 记录机器码和段内地址，`*.generated.asm` 记录 WDIS 导出的指令与常量，`*.annotated.asm` 在相同指令上添加中文注释。反汇编清单省略 DWARF 调试元数据。

## 开发与调试记录

[开发与调试日志](DEVELOPMENT_LOG.md) 记录数据段定位、循环计数、数值转换、输入边界、寄存器保护以及符号级错误的诊断过程，并附 2026-11-06 的编译和运行复查记录。各条记录说明问题现象、原因、处理方法和验证依据。

## 编译与运行

在 Windows PowerShell 中，从仓库根目录运行以下命令，工具路径应替换为本机安装路径：

```powershell
python scripts/build.py --watcom C:\WATCOM
python scripts/run_dos.py --dosbox C:\DOSBox\dosbox.exe
```

实验一至四的构建脚本生成 11 个 EXE 及反汇编清单；实验一的 COM 通过 DEBUG 的 `e`、`w` 命令生成，操作步骤见该实验说明。运行脚本在 DOSBox 中批量执行程序，将输出保存到各实验的 `results/`，并核对结果与格式。脚本使用 Python 标准库，中间文件存放于 `.build/` 和 `.run/`。

也可在 DOSBox 中挂载实验目录，进入相应的 `bin` 文件夹运行。以下以求和实验为例，挂载路径应替换为本机路径：

```dos
mount c "C:\path\huibian-helloworld"
c:
cd 03_sum\bin
sumreg
sumdata
sumstack
sumn
```

`sumn` 读取 1～100 的整数并输出求和结果。其他实验的程序分别为 `hello`、`helloe`、`ascloop`、`ascjump`、`ascii_c`、`sum_c`、`mult` 和 `mult_c`。程序使用 DOS 中断，在 DOS 或 DOSBox 中运行。各实验说明另列出单独编译和 DEBUG 调试命令。

## 实验五至八的构建与调试

```powershell
python scripts/build_advanced.py --watcom C:\WATCOM
python scripts/run_advanced.py --dosbox C:\DOSBox\dosbox.exe
python scripts/verify_advanced.py
```

`--only 5`、`--only 6`、`--only 7`、`--only 8` 可分别构建或运行相应实验。各目录的 `build.json` 列出独立目标模块与链接次序。Fibonacci 以六个 base-10000 字保存大整数，F(100) 精确值为 `354224848179261915075`；月历按公历规则处理 1900 与 2000 年二月；工资表始终保留二进制 DWORD/WORD 字段。

实验五附递归 CALL/RET 的 DEBUG 单步记录；实验七的调用观察程序使用显式代码地址帧和 `OPTION NOFARCALLS`，保留实际 FAR CALL 机器码，记录 CS、IP、SP 及返回地址。实验八附 336 字节表内存转储与无符号双字十进制边界测试。各题的 `DEVELOPMENT_LOG.md` 记录本题的定位、修正和复核过程。

2026-11-27 的统一运行包括 **7445 次 DOS 程序执行**：汇编/C Fibonacci 共 200 个合法输入及 16 个错误后恢复用例；双代码段汇编、C、多模块汇编三种月历各 2400 个月，共 7200 个月份及 27 个错误后恢复用例；另含调用演示和工资表程序。八组新实验检查全部通过，证据见[运行摘要](docs/debugging/2026-11-27-advanced-run.json)与[测试记录](docs/debugging/2026-11-27-advanced-tests.txt)。DEBUG 会话、工资表内存和数值边界检查另见各实验目录。

## 实验结果与分析

2026-10-23 的运行记录包含 119 次程序执行，7 组检查均通过：

- EXE 与 COM 两种字符串输出程序均输出 `Hello, World!`。
- ASCII 表的两种汇编实现与 C 实现结果一致，每行输出 13 个字母。
- 三种存储方式的求和程序及 C 程序均输出 `5050`。输入求和覆盖 n=1～100，并检查 8 类非法输入。
- 汇编与 C 乘法表均按行因子从 9 到 1 输出，共 45 个正确算式。

实验一的 DEBUG 记录分别为 [e 命令写入与运行](01_hello_world/results/debug_e.txt) 和 [u 命令反汇编及单步观察](01_hello_world/results/debug_u.txt)。生成的 COM 长度为 30 字节，与输入的机器码一致。

运行结果：[ASCII 表](02_ascii_table/results/ascloop.txt)、[固定求和](03_sum/results/sumreg.txt)、[输入 100 求和](03_sum/results/input_100.txt)、[九九乘法表](04_multiplication/results/mult.txt)。相关记录见 [编译日志](BUILD_LOG.txt)、[模拟器日志](DOSBOX_LOG.txt) 和 [测试记录](TEST_REPORT.txt)。

对已保存的运行结果进行校验：

```powershell
python scripts/verify.py
```


## 实验九的构建与中断观察

```powershell
python 09_overflow_interrupt/scripts/build.py --watcom C:\WATCOM
python 09_overflow_interrupt/scripts/capture.py --dosbox C:\DOSBox\dosbox.exe
python 09_overflow_interrupt/scripts/trace.py --dosbox C:\DOSBox\dosbox.exe --debug C:\FreeDOS\DEBUG.COM
python 09_overflow_interrupt/scripts/verify.py
```

主程序通过 C 内联汇编执行 ADD/SUB、INTO 和 ADC/SBB，16 位有符号窄位溢出后得到精确的 32 位结果。共享 ISR 保存寄存器并以 IRET 返回，程序退出前恢复原向量。实验附真实 DOS 输出、IVT 与六字节中断帧、C 反汇编中文注释，以及硬件、操作系统和 C/Java/Python 的[背景比较](09_overflow_interrupt/BACKGROUND.md)。实验九独立增加两个 EXE，详细原理和验证范围见[本题报告](09_overflow_interrupt/README.md)。
