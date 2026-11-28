# 实验七开发与调试日志

日期：2026-11-27。各项记录按观察、定位、处理、验证组织。

## 1. 包含文件与独立目标模块

将实验六的计算、输入输出内容分离后，保留 `.inc` 作为过程正文，另写 main、data、datecalc、dateio 四个翻译单元。仅使用 INCLUDE 不能体现跨目标模块链接，因此每个 `.asm` 单独汇编为 OBJ，并通过 PUBLIC/EXTRN 连接。数据声明按 BYTE、WORD 分别导出，调用距离明确写为 FAR。

验证：`results/build_log.txt` 包含四次 WASM 编译及一次包含四个目标文件的链接；map 列出各模块的符号来源。

## 2. 中文注释源码的读取编码

整理 main.asm 时，Python 默认以 GBK 读取含 UTF-8 中文注释的文件，出现 `UnicodeDecodeError: 'gbk' codec can't decode ...`。这发生在源文件处理阶段，不能通过修改汇编语法解决。读取和写回时显式指定 UTF-8，写回使用明确的换行约定；随后重新汇编通过。

## 3. 输入状态 CF 被输出过程跨调用使用

代码检查发现：read_number 通过 CF 表示输入是否有效，调用者在条件判断前又调用 new_line。原实现没有显式保护 FLAGS，不能依赖 DOS 字符输出碰巧保持 CF。new_line 增加 PUSHF/POPF，保护输入结果标志，再检查 JNC。实验六与本目录的 io.inc 同步修正；随后按年份、月份边界及错误后重输进行复核。

## 4. 写了 FAR，最终机器码却不是 9A

第一次单步校验失败，提示没有捕获到 CS 变化。[修正前记录](results/call_debug_before_fix.txt) 显示原位置变为 `PUSH CS`、一个填充前缀和 `CALL rel16`。map 中不同逻辑代码段仍使用相同地址帧。

定位：WLINK 默认会自动组织逻辑段，并可优化同一物理地址段内的 FAR CALL。因此仅观察 OBJ 内的 FAR 声明，不能证明最终 EXE 执行时 CS 一定改变。[Open Watcom 说明](https://open-watcom.github.io/open-watcom-v2-wikidocs/ctools.html) 解释了自动组织地址段与远调用优化的关系。

处理：对调用者、被调用者分别声明显式 GROUP 地址帧，并在实验构建时设置 `OPTION NOFARCALLS`。实验六的两个代码段也采用独立帧。链接后重新用 DEBUG 单步采集，而不是只修改说明中的机器码。

验证：[最终记录](results/call_debug_trace.txt) 中 FAR 调用为 `9A 00 00 51 08`，CS 从 0842 变为 0851，SP 从 1000 变为 0FFC；活动栈的四字节为 `10 00 42 08`。RETF 恢复 CS、IP 和 SP。两个 NEAR 调用均只占用两个返回地址字节。

## 5. 8086 条件跳转距离

为观察 rel8 与 rel16 的差异，在示例代码中保留 160 个 NOP 字节。条件指令只越过一条三字节近跳，机器码是 `75 03`；真正越过填充区的是 `E9 A5 00`。该结构也用于说明代码增大时的处理方法：条件取反后跳过近 JMP，不依赖 386 才提供的较长条件跳转编码。

## 6. 最终验证

月历汇编程序覆盖 1900～2099 的全部 2400 个月，逐行对照 Python 公历输出；对世纪闰年、月天数、首列空位与非法输入重输分别核对。CALL 示例保留原始 DEBUG 文本与 16 个寄存器状态，校验 NEAR 的 SP-2、FAR 的 SP-4 及返回后现场恢复。完整项目运行计数见仓库的 2026-11-27 运行记录。


## 2026-11-28：短跳转真的有距离限制

今天复查时，在单独的小例子里把条件跳转写成 `je short target`，中间放了 160 个 NOP。汇编器直接报了：

```text
jump_bad.asm(9): Error! E043: Jump out of range
```

`je` 本身没拼错，目标名字也对，问题就是隔得太远。8086 的条件短跳只能用一个有符号字节记距离，范围是 -128～127，不能靠加一个 `short` 强行让它跳过去。

处理办法是把条件反过来，先短跳过一条近跳，再用近跳去远一点的位置：

```asm
    cmp ax,0
    jne short not_equal
    jmp near ptr target
not_equal:
    mov ax,4c01h
    int 21h
    ; 中间保留 160 个 NOP
```

改完以后重新汇编，退出码从 1 变成 0。以后代码加长了又碰到这种报错，可以先看跳转距离，别只盯着标签是不是少写了一个字母。

这条是今天在独立副本中做的错误复现。完整报错和改完后的结果放在[短跳转记录](../docs/debugging/2026-11-28-jump-range.txt)。


## 2026-11-28：名字只差一个字母，汇编过了，链接没过

这次把 `read_date` 写成了 `read_data`，EXTRN 和 CALL 两处一起改了。比较容易忽略的一点是：WASM 这一步居然能过，因为它只知道这是个外部过程，名字到底有没有对应的实现，要到链接时才知道。

链接时就报出来了：

```text
file name_bad.obj(name_bad.obj): undefined symbol read_data
Error! E2028: read_data is an undefined reference
```

回头一对，输入模块 PUBLIC 导出的名字还是 `read_date`，根本没有 `read_data`。把声明和调用改回同一个名字后，重新汇编、链接，退出码都变成了 0。

这个问题看着就是一个字母，但报错的位置已经到了链接阶段。以后碰到 `undefined reference`，先把 PUBLIC、EXTRN、CALL 三处名字挨个对一下，再看目标文件有没有漏掉。

同样是在独立副本里复查的，[这里保留了汇编成功、链接失败、改正后链接成功的完整记录](../docs/debugging/2026-11-28-link-name.txt)。
