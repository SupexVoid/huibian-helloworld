# 实验八：工资计算（王爽课程设计 1）

## 一、实验目的与运行方法

将 1975—1995 年的年份、收入和员工人数整理为 21 条二进制记录，计算每年的整数人均收入，再以对齐的十进制表格输出。计算规则为无符号整数除法 `收入 / 员工人数`，舍去余数。

收入与人均收入的单位均为千美元，员工人数的单位为人。

在 DOS 或 DOSBox 中运行 `bin\salary.exe`，无须输入参数。命令 `salary.exe > salary.txt` 可将相同的 21 行结果重定向到文本文件。显示使用 DOS 标准输出，便于屏幕查看和数值核对。

## 二、源程序结构与模块接口

| 文件 | 责任与接口 |
|---|---|
| `src/main.asm` | 定义 EXE 入口和堆栈；以 `EXTRN ...:NEAR` 引用并实际调用计算模块、显示模块 |
| `src/data.asm` | 以 `PUBLIC` 导出 `years:BYTE`、`revenues:DWORD`、`staff:WORD` 和 `table_records:BYTE` 对应的标签 |
| `src/compute.asm` | 导出近过程 `build_table`，将 DATA 内容复制到 TABLE 并计算人均收入 |
| `src/display.asm` | 导出近过程 `display_table`，读取 TABLE 并跨模块调用 `print_u32` |
| `src/numbers.asm` | 导出近过程 `print_u32`，完成完整无符号双字的十进制转换 |

以上模块分别汇编为 OBJ 后链接，不采用文本包含代替模块化。代码模块使用相同的 `_TEXT` 公共组合段，因此链接后可以使用跨模块近调用。调用关系为 `start → build_table`、`start → display_table → print_u32`。

`build_table` 无输入参数，保存通用寄存器和 DS、ES；`display_table` 无输入参数，保存其修改的寄存器和 DS；`print_u32` 接收 `DX:AX` 无符号 32 位数和 CX 最小列宽，保存全部通用寄存器。过程不承诺保存标志寄存器。

## 三、DATA 与 TABLE 的存储布局

DATA 中首先存放 21 个 4 字节 ASCII 年份，占 84 字节；随后是 21 个 DWORD 收入，占 84 字节；最后是 21 个 WORD 人数，占 42 字节。对应标签段内偏移为 `0000h`、`0054h`、`00A8h`，总长 `00D2h`。

TABLE 由 `DB 21 DUP ('year summ ne ?? ')` 初始化。引号内恰有 16 个字节，故总长 `21 × 16 = 336 = 0150h`。每条记录的字段如下：

| 记录内偏移 | 长度 | 内容与类型 |
|---|---:|---|
| `00h—03h` | 4 | 年份，ASCII 字节 |
| `04h` | 1 | 空格 `20h` |
| `05h—08h` | 4 | 年收入，DWORD，小端序 |
| `09h` | 1 | 空格 `20h` |
| `0Ah—0Bh` | 2 | 员工人数，WORD，小端序 |
| `0Ch` | 1 | 空格 `20h` |
| `0Dh—0Eh` | 2 | 整数人均收入，WORD，小端序 |
| `0Fh` | 1 | 空格 `20h` |

TABLE 单独归入 `TABLEFRAME GROUP TABLE`，避免链接器将其地址归一化到 DATA 的共同帧。`table_records` 的段内偏移固定为 `0000h`，各行起始偏移为 `0000h、0010h、…、0140h`，末字节为 `014Fh`。显示过程仅读取该表，不将收入、人数或人均收入改写为字符数字。

例如末行 1995 年的二进制内容为：

```text
31 39 39 35 20 68 97 5A 00 20 88 45 20 4D 01 20
```

其中 `005A9768h = 5937000`，`4588h = 17800`，`014Dh = 333`。这里的 `DWORD`、`WORD` 表示对象长度；访问双字的低、高字时使用 `WORD PTR`，不能将大于 65535 的收入当作单个 WORD 读取。

## 四、计算与除法溢出分析

计算循环分别使用 SI 索引 DWORD 年份/收入（每轮加 4）、BX 索引 WORD 人数（每轮加 2），DI 指向目标记录（每轮加 16）。DS 指向 DATA，ES 指向 TABLEFRAME。

收入先装入 `DX:AX`，人数装入 BP，执行无符号 `DIV BP`，AX 得到向下取整的商。8086 的此种除法要求除数非零，且商不超过 `FFFFh`；等价的可检验条件为 `DX < BP`。本实验前 9 行收入不超过 50065，故 DX 为 0，人数均为正数；后 12 行收入高字最大为 90，而人数最小为 778，因此仍有 `DX < BP`。21 个实际商最大为 333，可以安全写入 WORD 字段。该结论针对本题给定数据；若替换数据，须重新检查这些条件。

十进制输出不能把完整收入直接除以 10，因为 `5937000 / 10` 的商 593700 已超过 WORD。`print_u32` 使用两次 16 位除法实现一次 32 位除以 10：令原数为 `H × 65536 + L`，先算 `H / 10`，取得高字商 `QH` 和余数 `RH`，再算 `(RH × 65536 + L) / 10`，取得低字商 `QL` 和最终十进制余数。新的双字商为 `QH:QL`。

第一次 DIV 的高字为 0，第二次 DIV 的高字是 `RH < 10`，因此两次商都可容纳于 16 位。反复转换到双字商为 0，将余数压栈后逆序输出。零也执行一次转换，输出 `0`。该模块覆盖 `0—4294967295`，不依赖本题收入大小，也不使用 386 寄存器或指令。

## 五、汇编与链接

工具为 Open Watcom WASM/WLINK，目标 CPU 为 8086，输出为 DOS MZ EXE。以下命令在仓库根目录执行，先按本机位置设置 WATCOM，且将其 `binnt64` 加入 PATH；WLINK 通过 PATH 找到 `wlink.lnk` 中的 DOS 系统配置。

```powershell
$env:WATCOM = (Resolve-Path '..\..\work\tools\watcom').Path
$env:PATH = (Join-Path $env:WATCOM 'binnt64') + ';' + $env:PATH
New-Item -ItemType Directory -Force 08_salary/.build | Out-Null
foreach ($m in @('main','data','compute','display','numbers')) {
    wasm -0 -zq "-fo=08_salary/.build/$m.obj" "08_salary/src/$m.asm"
    if ($LASTEXITCODE -ne 0) { throw "Assembly failed: $m" }
}
wlink system dos option quiet option map=08_salary/.build/salary.map name 08_salary/bin/salary.exe file 08_salary/.build/main.obj,08_salary/.build/data.obj,08_salary/.build/compute.obj,08_salary/.build/display.obj,08_salary/.build/numbers.obj
```

## 六、验证材料与复现

`results/salary.txt` 为 DOSBox 实际运行的原始标准输出，包含全部 21 行。`results/table.bin` 为同一计算模块生成的 336 字节 TABLE 原始内容。`results/numbers.txt` 为十进制转换边界值输出。`results/salary.map` 记录本次链接的段布局；`results/debug.txt` 是 FreeDOS DEBUG 2.51 实际读取表内存的记录。

测试辅助入口与正式程序入口分别链接，不增加工资程序的运行参数：

```powershell
wasm -0 -zq -fo=08_salary/.build/dump.obj 08_salary/tests/dump.asm
wlink system dos option quiet name 08_salary/.build/dump.exe file 08_salary/.build/dump.obj,08_salary/.build/data.obj,08_salary/.build/compute.obj
wasm -0 -zq -fo=08_salary/.build/numtest.obj 08_salary/tests/numbers.asm
wlink system dos option quiet name 08_salary/.build/numtest.exe file 08_salary/.build/numtest.obj,08_salary/.build/numbers.obj
```

在 DOS 中运行 `dump.exe`，程序调用正式的 `build_table`，通过 `INT 21h` 的 3Ch、40h、3Eh 功能建立、写入并关闭当前目录下的 `TABLE.BIN`，成功退出码为 0，文件操作失败为 1。运行 `numtest.exe > NUMBERS.TXT` 输出 0、65535、65536、5937000、4294967295。

本次 DEBUG 在执行 `g 3` 后停于主程序首次 CALL 返回处；CS 为 `0840h`。链接映射中 TABLEFRAME 与 `_TEXT` 相差 `23h` 个段落，因此实际表地址为 `0863:0000`，使用 `d 0863:0 14f` 检查全部记录。重启 DOS 或重新链接后段地址可能改变，应根据实际 CS 和当前映射重新计算；也可按本次布局使用等价命令 `d cs:230 37f`。

在仓库根目录执行：

```powershell
python scripts/verify_advanced.py AdvancedResults.test_salary_all_rows
python 08_salary/tests/verify_table.py
```

验证内容包括全部年份及三项数值、每条记录的四个空格、DWORD/WORD 小端存储、总长度与十进制转换边界。2026-11-27 实测两项检查均通过。
