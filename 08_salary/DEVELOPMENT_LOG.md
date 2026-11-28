# 工资计算开发记录

日期：2026-11-27，Asia/Shanghai。

## 实现与检查过程

1. 运行仓库的工资结果检查，得到预期失败 `Missing captured salary output`；新增二进制 TABLE 检查，在未有运行产物时得到预期失败 `Missing captured DOS TABLE segment`。
2. 将程序划分为入口、数据、计算、显示、无符号双字十进制输出五个独立汇编模块。以 PUBLIC/EXTRN 建立外部符号关系，由链接器解析实际 CALL 和数据引用。
3. 数据段保持年份字节串、收入 DWORD、人数 WORD；结果表使用原始 16 字节模板。计算模块复制数据并写入整数商，显示模块读取二进制字段。
4. 分析单次 `DIV BP` 的适用条件：人数均正，前 9 行收入高字为 0，后 12 行高字不超过 90、人数不小于 778。因此计算用 32/16 位 DIV 不溢出，所有商不超过 333。
5. 为避免大收入十进制转换时商超出 AX，单独实现每轮两次 DIV 的双字除 10。加入真实 DOS 边界测试；加入检查后先观察到缺失 `numbers.txt` 的失败，再运行测试入口生成原始结果。
6. 首次链接仅设置 WATCOM 时，WLINK 无法找到 DOS 系统配置。将 `binnt64` 加入 PATH 后，`system dos` 链接正常。汇编使用 `-0`，各源文件声明 `.8086`。
7. 检查链接 MAP，发现仅将 TABLE 划为不同 class 仍会发生自动帧归一化。增加显式 `TABLEFRAME GROUP TABLE`，确认 TABLE 起始偏移 `0000h`、长度 `0150h`，从而保证最后一条记录的段内起点是 `0140h`。
8. 用独立测试入口链接正式计算模块，在 DOSBox Staging 0.83.0 中运行，通过 DOS 文件服务直接写出 336 字节 TABLE.BIN；同时运行正式程序重定向工资表、运行数字边界测试程序。复制原始文件至 results，未用宿主计算结果替换 DOS 输出。
9. 在 FreeDOS DEBUG 2.51 中运行正式 EXE，执行 `g 3`，停于计算模块返回后的主程序处。CS=`0840h`；根据 MAP 中 TABLEFRAME 与代码段相差 `23h` 段落，使用 `d 0863:0 14f` 查看全部 21 行。记录末行实际为 `0863:0140`，收入字节 `68 97 5A 00`，人数字节 `88 45`，人均收入字节 `4D 01`。

## 最终验证

实际命令及结果：

```text
python scripts/verify_advanced.py AdvancedResults.test_salary_all_rows
Ran 1 test in 0.000s
OK

python 08_salary/tests/verify_table.py
PASS: 21 binary records, 336 bytes, all fields and separators verified
PASS: unsigned 32-bit decimal output including 0 and 4294967295
```

工资表共 21 行。首行为 `1975 16 3 5`，末行为 `1995 5937000 17800 333`。所有结果逐行与独立 Python 整数除法核对通过；TABLE 的全部字段和四个空格逐字节检查通过，二进制文件长度为 336 字节。数字边界程序输出五个期望值，并保持每行 12 字符列宽。

最终链接映射中 `_TEXT` 为 `0100:0000`，TABLEFRAME 为 `0123:0000`，其相对地址受链接布局影响；记录内部偏移和 TABLE 的总大小保持固定。正式程序为 `bin/salary.exe`；测试辅助程序位于被忽略的 `.build` 目录，不影响正式运行流程。


## 2026-11-28：BYTE 和 WORD 不能看着顺眼就换

今天单独复制了一份计算模块，把写人均收入的这一行改成了：

```asm
MOV BYTE PTR ES:[DI+0DH],AX
```

结果汇编没过，报的是：

```text
size_bad.asm(46): Error! E039: Operands must be the same size
```

原因很直接：AX 是 16 位，BYTE PTR 却说目标只有 8 位，两边大小对不上。这不是加了 PTR 就更明确，明确成了错误的大小，汇编器反而会拦住。

这一栏本来就是两个字节，所以改成 `MOV WORD PTR ES:[DI+0DH],AX` 后重新汇编，退出码就回到 0 了。也不能为了让它不报错就随手把 AX 改成 AL；那样虽然大小对上了，却会丢掉数值的高字节，比如 333 就放不进一个字节。

这次是在独立副本里对比 BYTE/WORD 的差别，正式计算代码继续使用原来的字长。[报错和修正后的结果](../docs/debugging/2026-11-28-operand-size.txt) 一起留了下来。以后遇到大小不匹配，先看字段到底占几个字节，再决定用 BYTE 还是 WORD。
