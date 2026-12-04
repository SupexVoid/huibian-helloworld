# 汇编语言实验材料与复现说明

## 材料范围

本仓库包含九项 8086 汇编语言实验。各实验保留源程序、DOS 可执行文件、运行结果及说明，递归、段间调用及溢出中断实验另附 DEBUG 记录。

| 实验 | 源程序目录 | 主要结果与分析 |
|---|---|---|
| 一、Hello World | [01_hello_world/src](01_hello_world/src) | [EXE 输出](01_hello_world/results/hello.txt)、[DEBUG 写入机器码](01_hello_world/results/debug_e.txt)、[单步与数据段](01_hello_world/results/debug_u.txt) |
| 二、ASCII 表 | [02_ascii_table/src](02_ascii_table/src) | [LOOP 版](02_ascii_table/results/ascloop.txt)、[条件跳转版](02_ascii_table/results/ascjump.txt)、[C 反汇编分析](02_ascii_table/disassembly-notes.md) |
| 三、求和 | [03_sum/src](03_sum/src) | [寄存器结果](03_sum/results/sumreg.txt)、[数据段结果](03_sum/results/sumdata.txt)、[栈内存结果](03_sum/results/sumstack.txt)、[输入 100](03_sum/results/input_100.txt) |
| 四、九九乘法表 | [04_multiplication/src](04_multiplication/src) | [45 个算式](04_multiplication/results/mult.txt)、[过程保护与 C 分析](04_multiplication/disassembly-notes.md) |
| 五、递归 Fibonacci | [05_fibonacci/src](05_fibonacci/src) | [F(100)](05_fibonacci/results/n100.txt)、[递归单步](05_fibonacci/results/debug_trace.txt)、[实验说明](05_fibonacci/README.md) |
| 六、公历月历 | [06_calendar/src](06_calendar/src) | [汇编范围校验](06_calendar/results/calendar_validation.json)、[C 范围校验](06_calendar/results/calendar_c_validation.json)、[反汇编分析](06_calendar/disassembly-notes.md) |
| 七、多模块月历 | [07_calendar_modules/src](07_calendar_modules/src) | [月历范围校验](07_calendar_modules/results/calendar_validation.json)、[近远调用单步](07_calendar_modules/results/call_debug_trace.txt)、[模块与宏说明](07_calendar_modules/README.md) |
| 八、工资表 | [08_salary/src](08_salary/src) | [21 行输出](08_salary/results/salary.txt)、[336 字节表](08_salary/results/table.bin)、[DWORD 输出边界](08_salary/results/numbers.txt)、[段内存观察](08_salary/results/debug.txt) |
| 九、溢出中断 | [09_overflow_interrupt/src](09_overflow_interrupt/src) | [八样例](09_overflow_interrupt/results/demo.txt)、[运行摘要](09_overflow_interrupt/results/validation.json)、[中断现场](09_overflow_interrupt/DEBUG_NOTES.md)、[C 反汇编](09_overflow_interrupt/disassembly-notes.md) |

各题的 `bin/` 存放可执行文件，合计 20 个 EXE 和实验一的 1 个 COM。C 源程序与中文反汇编注释位于实验二、三、四、五、六、九。实验七为四个独立汇编目标模块；实验八为五个独立汇编目标模块。

## 校验已保存的结果

在仓库根目录执行以下命令，仅需 Python，无须启动 DOSBox：

```powershell
python scripts/verify.py
python scripts/verify_advanced.py
python 08_salary/tests/verify_table.py
python 09_overflow_interrupt/scripts/verify.py
```

前两条命令分别执行 7 组和 8 组检查，覆盖基本输出、输入恢复、全部 Fibonacci 下标、月历样例与范围报告、真实调用状态以及工资表二进制布局。第三条进一步核对 TABLE 的字段及无符号双字输出边界，第四条执行溢出中断的六组检查。这些命令校验仓库中保存的结果；重新执行 DOS 程序的步骤见下节。

## 从源码重新构建和运行

本次复现使用 Windows、Python 3.12、Open Watcom V2、DOSBox Staging 0.83.0 和 FreeDOS DEBUG 2.51。脚本使用 Python 标准库，工具安装版本与校验值见 [TOOLCHAIN.md](TOOLCHAIN.md)。使用相同工具链进行机器码散列比较。

把下面的工具路径替换为本机安装位置，然后在仓库根目录执行：

```powershell
python scripts/build.py --watcom C:\WATCOM
python scripts/build_advanced.py --watcom C:\WATCOM
python scripts/run_dos.py --dosbox C:\DOSBox\dosbox.exe
python scripts/run_advanced.py --dosbox C:\DOSBox\dosbox.exe
```

上述两条构建命令生成实验一至八的 18 个 DOS EXE；COM 的 DEBUG 重建步骤见[实验一说明](01_hello_world/README.md)。基本运行脚本执行 119 次程序，高级运行脚本执行 7445 次程序。高级脚本的 `--only 5` 至 `--only 8` 可分别运行一题。

DOS 可执行文件在 DOS 或 DOSBox 中运行。`.build/`、`.run/` 是中间目录，已从 Git 跟踪中排除。重新运行会更新各实验 `results/` 中的当前输出；日期汇总按上海时区生成 `docs/debugging/YYYY-MM-DD-advanced-run.json`，不同日期的汇总分别保存。同一天再次运行会更新当天汇总，可通过 `scope` 区分完整运行和单题运行。

## 日期回归与单步记录

日期回归需要实际 DOSBox 环境，测试会在独立的忽略目录中执行 216 次 Fibonacci 程序，检查报告日期、输出文件名和历史摘要保护：

```powershell
$env:DOSBOX_EXE = 'C:\DOSBox\dosbox.exe'
python -m unittest discover -s tests -v
```

未设置 `DOSBOX_EXE` 时，该组集成测试会显示跳过；上面的已保存结果检查仍可单独运行。

实验七重新采集 DEBUG 调用过程：

```powershell
python scripts/trace_calls.py --dosbox C:\DOSBox\dosbox.exe --debug C:\FreeDOS\DEBUG.COM
```

实验五的递归观察方法见[本题复现步骤](05_fibonacci/README.md)。段地址与加载环境有关，分析时结合当前 MAP 和寄存器记录。

## 2026-12-04 复核结果

在独立目录复制材料，排除 `.git`、`.build`、`.run` 和缓存后重新构建并运行：

- 18 个 EXE 重建成功，SHA-256 与仓库中的对应 EXE 逐一相同。
- 基本实验 119 次、高级实验 7445 次程序运行通过，合计 7564 次。
- 日期回归另执行 216 次程序，3 项检查通过；原有 `2026-11-27` 汇总内容保持不变。
- 工资表 336 字节布局和五个数值边界通过检查。
- 近调用、远调用的 16 个寄存器状态重新采集并通过验证。

复核基于 `05061649` 及本次日期修正后的工作区；报告记录了被验证脚本与测试的散列。详细证据见[结构化复核报告](docs/debugging/2026-12-04-reproduction.json)、[实际命令输出](docs/debugging/2026-12-04-reproduction.txt)和[当天高级运行摘要](docs/debugging/2026-12-04-advanced-run.json)。原先的实验结果与不同日期的记录继续保留。

开发和调试过程见 [DEVELOPMENT_LOG.md](DEVELOPMENT_LOG.md) 及各题日志，分别标明原始观察、后续复查与受控错误复现。


## 实验九的独立构建与复现

```powershell
python 09_overflow_interrupt/scripts/build.py --watcom C:\WATCOM
python 09_overflow_interrupt/scripts/capture.py --dosbox C:\DOSBox\dosbox.exe
python 09_overflow_interrupt/scripts/trace.py --dosbox C:\DOSBox\dosbox.exe --debug C:\FreeDOS\DEBUG.COM
python 09_overflow_interrupt/scripts/verify.py
```

本题生成 `overflow.exe` 和 `ovtrace.exe`，分别为 C 内联汇编主程序与共享 ISR 的 DEBUG 入口。279 次 DOS 调用覆盖 262 次独立合法输入、一次八样例演示和 16 次非法输入；另有 19 项 DEBUG 中断现场检查。其结果与散列见[运行摘要](09_overflow_interrupt/results/validation.json)，原始记录及 `T` 单步差异见 [DEBUG 说明](09_overflow_interrupt/DEBUG_NOTES.md)。本节为新增实验九的验证，不计入上一节历史复核的 18 个 EXE、7564 次运行范围。
