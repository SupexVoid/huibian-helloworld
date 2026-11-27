# 实验六：跨代码段调用的公历月历

## 目的与运行

本实验在 8086 实模式 DOS 环境下，读取 1900—2099 年和 1—12 月，输出以星期日为首列的公历月历。汇编程序为 `bin/calendar.exe`，C89 对照程序为 `bin/calendar_c.exe`。输入年和月后分别回车；非法输入显示以 `Invalid input` 开头的提示，并仅重新读取发生错误的字段。支持重定向输入；到达输入流末尾时正常退出。

`results/calendar.txt` 与 `results/calendar_c.txt` 是实际 DOSBox 重定向结果。2026 年 11 月部分如下：

```text
2026 November
Su Mo Tu We Th Fr Sa
 1  2  3  4  5  6  7
 8  9 10 11 12 13 14
15 16 17 18 19 20 21
22 23 24 25 26 27 28
29 30
```

每个日期占两个字符，右对齐；格间一个空格，行末不附加空格。首日之前每个空格占三列。

## 文件与分段

| 文件 | 职责 |
|---|---|
| `src/calendar.asm` | 定义数据段、栈段、MAINCODE 与 CALCCODE 两个代码段，包含主流程 |
| `src/caldata.inc` | 只声明 DS 数据，包括输入、计算结果、月份表、字符串 |
| `src/calc.inc` | 不含段包装的 `compute_calendar FAR` 过程 |
| `src/io.inc` | 输入、校验、十进制输出、月历渲染的 NEAR 过程 |
| `src/calendar.c` | 使用相同公历规则及输出格式的 C89 对照实现 |
| `results/calendar.disasm.txt` | WASM 对象文件的实际反汇编 |
| `results/calendar_c.disasm.txt` | WCC 对象文件的实际指令、机器码及偏移 |
| `results/calendar_c.generated.asm` | WDIS 生成的汇编形式，保留实际代码 |
| `results/calendar_c.annotated.asm` | 在实际 WDIS 代码上加入中文解释的副本 |

MAINFRAME 与 CALCFRAME 分别固定两个代码段的物理地址帧；链接时使用 `OPTION NOFARCALLS` 保留远调用编码，避免自动组织段与调用优化影响观察。最终段地址见 `results/calendar.map`。

这是一个汇编翻译单元、两个代码段。入口 `start` 用 FAR JMP 到 CALCCODE 初始化 DS，再 FAR JMP 回 MAINCODE；MAINCODE 真正使用 FAR CALL 调用 CALCCODE 中的计算过程，后者使用 RETF 返回。预处理包含文件用于职责拆分，不把它们误称为独立目标模块。

## 算法与参数约定

闰年规则为 `year % 400 == 0 || (year % 4 == 0 && year % 100 != 0)`。因此 1900 为平年、2000 为闰年、2099 为平年。月份天数先查普通年表，二月再加闰年标志。

首日星期使用整数公式。令一、二月的计算年 `y=year-1`，其他月份 `y=year`，偏移表为 `{0,3,2,5,0,3,5,1,4,6,2,4}`，则

```text
weekday = (y + y/4 - y/100 + y/400 + offset[month-1] + 1) % 7
```

除法为非负整数除法，结果 0—6 对应星期日到星期六。1900—2099 范围内中间和不超过 16 位。显示过程根据首日星期补空格，逐日输出，遇第七列或本月最后一天换行。

| 参数方式 | 实际位置与约定 |
|---|---|
| 寄存器 | `compute_calendar FAR`：AX 输入年，AX 返回首日星期，CX 返回月天数 |
| 数据段 | 同一过程从 `DS:input_month` 读取月，写入 `first_weekday/month_days/leap_year`；保留 BX、DX、SI、DI、BP |
| 堆栈 | `PUSH render_day; CALL print_day`；NEAR 过程建立 BP 帧后取 `[BP+4]`，`RET 2` 回收一个 WORD 参数 |
| 字符输出 | `put_char` 用 DL 传字符，保存 AX/DX；`print_uint` 用 AX 传数，保存 AX/BX/CX/DX |

`read_number` 返回 AX 与 CF：CF=0 为 1—4 个十进制数字，CF=1 为非法行。拒绝空行、符号、空格、混合字符及超长输入，并消费完整错误行。字符计数饱和为 5，避免极长行计数回绕。调用者继续执行范围校验；读取月失败时已确认的年保留。

## 构建

在 `src` 目录执行以下工具，环境变量 `WATCOM` 指向 Open Watcom 根目录，`INCLUDE` 指向其 `h`，并将 `binnt64`、`binnt` 加入 PATH。路径参数作为一个完整参数传入；PowerShell 中建议给含 `/` 的参数加引号。

```text
wasm -q -0 -fo=../.build/calendar.obj calendar.asm
wlink system dos option quiet option nofarcalls name ../bin/calendar.exe file ../.build/calendar.obj
wcc -q -0 -ms -od -d2 -bt=dos -fo=../.build/calendar_c.obj calendar.c
wlink system dos option quiet name ../bin/calendar_c.exe file ../.build/calendar_c.obj
wdis -l=../results/calendar.disasm.txt ../.build/calendar.obj
wdis -l=../results/calendar_c.disasm.txt ../.build/calendar_c.obj
wdis -a -l=../results/calendar_c.generated.asm ../.build/calendar_c.obj
```

发布的反汇编保留代码、数据与符号，去除含本机路径的调试元数据。对象中的未链接重定位字段不应当作 EXE 运行时地址。更多说明见 `disassembly-notes.md`。

## 验证证据

本模块的初步验证实际运行了两份 DOS EXE，共 26 次：7 个月份各运行汇编与 C（1900-02、2000-02、2099-02、2026-11、1900-01、2099-12、2026-08），另运行 6 种错误输入各两次（年越界、月越界、超长、空行、字母、负数）。每一例以 Python `calendar.Calendar(firstweekday=6)` 的逐行输出为独立基准；结果见 `results/smoke_validation.json`。

全范围 2400 个月的项目级验证由仓库统一运行脚本产生，结果放在本目录 `results/calendar_validation.json`，不能将初步验证计数混同为全范围执行记录。
