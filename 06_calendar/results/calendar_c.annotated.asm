; 实际Open Watcom WDIS输出的注释副本，代码行保持原样。
; 对象文件反汇编含尚待链接的符号重定位；不是最终EXE绝对地址。
; WDIS通用输出头的.386p/.387不代表编译时目标；实际WCC选项-0。
.387
.386p
		PUBLIC	main_
		EXTRN	__STK:BYTE
		EXTRN	___iob:BYTE
		EXTRN	fgetc_:BYTE
		EXTRN	exit_:BYTE
		EXTRN	printf_:BYTE
		EXTRN	_small_code_:BYTE
		EXTRN	_cstart_:BYTE
DGROUP		GROUP	CONST,CONST2,_DATA
_TEXT		SEGMENT	BYTE PUBLIC USE16 'CODE'
		ASSUME CS:_TEXT, DS:DGROUP, SS:DGROUP
; 输入解析函数。Open Watcom 默认寄存器约定：AX 是 unsigned*；BP 建立局部变量栈帧。__STK 是编译器栈检查，非手写伪代码。
read_number_:
	push		ax
	mov		ax,1eH
	call		near ptr __STK
	pop		ax
	push		bx
	push		cx
	push		dx
	push		si
	push		di
	push		bp
	mov		bp,sp
	sub		sp,10H
L$1:
	mov		word ptr -0cH[bp],ax
	mov		word ptr -6[bp],0
	mov		word ptr -4[bp],0
	mov		word ptr -2[bp],0
	jmp		near ptr L$2
L$2:
	cmp		word ptr ___iob+2,0
	jg		L$3
	jmp		near ptr L$4
L$3:
	mov		bx,word ptr ___iob
	mov		al,byte ptr [bx]
	xor		ah,ah
	sub		ax,0dH
	cmp		ax,0dH
	jbe		L$4
	jmp		near ptr L$5
L$4:
	mov		ax,offset ___iob
	call		near ptr fgetc_
	mov		word ptr -0eH[bp],ax
	jmp		near ptr L$6
L$5:
	dec		word ptr ___iob+2
	mov		bx,word ptr ___iob
	inc		word ptr ___iob
	mov		al,byte ptr [bx]
	xor		ah,ah
	mov		word ptr -0eH[bp],ax
L$6:
	mov		ax,word ptr -0eH[bp]
	mov		word ptr -8[bp],ax
	cmp		word ptr -8[bp],0aH
	je		L$7
	jmp		near ptr L$8
L$7:
	jmp		L$9
L$8:
	cmp		word ptr -8[bp],0ffffH
	jne		L$10
L$9:
	jmp		near ptr L$19
L$10:
	cmp		word ptr -8[bp],0dH
	jne		L$11
	jmp		near ptr L$18
L$11:
	inc		word ptr -6[bp]
	cmp		word ptr -6[bp],4
	jg		L$12
	cmp		word ptr -8[bp],30H
	jl		L$12
	jmp		near ptr L$13
L$12:
	jmp		L$14
L$13:
	cmp		word ptr -8[bp],39H
	jg		L$14
	jmp		near ptr L$16
; 非法或超过4字符：invalid=1，count饱和为5，继续读完整行，避免输入残留。
L$14:
	mov		word ptr -4[bp],1
	mov		word ptr -6[bp],5
L$15:
	jmp		near ptr L$18
; 十进制累积：number*10 + (ch-48)，本编译结果使用 MUL DX。
L$16:
	mov		ax,word ptr -2[bp]
	mov		dx,0aH
	mul		dx
	mov		dx,word ptr -8[bp]
	sub		dx,30H
	add		ax,dx
	mov		word ptr -2[bp],ax
L$17:
	jmp		near ptr L$18
L$18:
	jmp		near ptr L$2
L$19:
	cmp		word ptr -8[bp],0ffffH
	jne		L$20
	cmp		word ptr -6[bp],0
	je		L$21
L$20:
	jmp		near ptr L$22
L$21:
	xor		ax,ax
	jmp		near ptr exit_
L$22:
	mov		ax,word ptr -2[bp]
	mov		bx,word ptr -0cH[bp]
	mov		word ptr [bx],ax
	cmp		word ptr -6[bp],0
	jne		L$23
	jmp		near ptr L$24
L$23:
	cmp		word ptr -4[bp],0
	je		L$25
L$24:
	jmp		L$26
L$25:
	mov		word ptr -10H[bp],1
	jmp		L$27
L$26:
	mov		word ptr -10H[bp],0
L$27:
	mov		ax,word ptr -10H[bp]
	mov		word ptr -0aH[bp],ax
	mov		ax,word ptr -0aH[bp]
L$28:
	mov		sp,bp
	pop		bp
	pop		di
	pop		si
	pop		dx
	pop		cx
	pop		bx
	ret
; AX传入year，AX返回int布尔值。实际常数0190H=400、0064H=100、位掩码0003H检查4整除。
is_leap_:
	push		ax
	mov		ax,14H
	call		near ptr __STK
	pop		ax
	push		bx
	push		cx
	push		dx
	push		si
	push		di
	push		bp
	mov		bp,sp
	sub		sp,6
L$29:
	mov		word ptr -6[bp],ax
	mov		cx,190H
	mov		bx,word ptr -6[bp]
	xor		dx,dx
	mov		ax,bx
	div		cx
	test		dx,dx
	jne		L$30
	jmp		near ptr L$33
; C短路逻辑：year%400!=0时，才继续检查4与100；不是仅按4年判断。
L$30:
	test		word ptr -6[bp],3
	je		L$31
	jmp		near ptr L$32
L$31:
	mov		cx,64H
	mov		bx,word ptr -6[bp]
	xor		dx,dx
	mov		ax,bx
	div		cx
	test		dx,dx
	jne		L$33
L$32:
	jmp		near ptr L$34
L$33:
	mov		word ptr -2[bp],1
	jmp		L$35
L$34:
	mov		word ptr -2[bp],0
L$35:
	mov		ax,word ptr -2[bp]
	mov		word ptr -4[bp],ax
	mov		ax,word ptr -4[bp]
L$36:
	mov		sp,bp
	pop		bp
	pop		di
	pop		si
	pop		dx
	pop		cx
	pop		bx
	ret
; 实际寄存器调用约定：AX=year，DX=month，BX=unsigned* days；返回AX=Sunday0。这里是C小模型NEAR调用。
compute_calendar_:
	push		ax
	mov		ax,12H
	call		near ptr __STK
	pop		ax
	push		cx
	push		si
	push		di
	push		bp
	mov		bp,sp
	sub		sp,8
; 保存三个寄存器参数到BP相对局部存储，再经BX写回*days。
L$37:
	mov		word ptr -8[bp],ax
	mov		word ptr -6[bp],dx
	mov		word ptr -4[bp],bx
	mov		bx,word ptr -6[bp]
	shl		bx,1
	mov		ax,word ptr DGROUP:L$100-2[bx]
	mov		bx,word ptr -4[bp]
	mov		word ptr [bx],ax
	cmp		word ptr -6[bp],2
	jne		L$38
	jmp		near ptr L$39
L$38:
	jmp		L$40
L$39:
	mov		ax,word ptr -8[bp]
	call		near ptr is_leap_
	test		ax,ax
	jne		L$41
L$40:
	jmp		near ptr L$42
L$41:
	mov		bx,word ptr -4[bp]
	inc		word ptr [bx]
L$42:
	cmp		word ptr -6[bp],3
	jae		L$43
	add		word ptr -8[bp],0ffffH
; 调整后的年：先算year/4（两次SHR），再减year/100、加year/400；无符号DIV前清DX。
L$43:
	mov		ax,word ptr -8[bp]
	shr		ax,1
	shr		ax,1
	mov		cx,word ptr -8[bp]
	add		cx,ax
	mov		si,64H
	mov		bx,word ptr -8[bp]
	xor		dx,dx
	mov		ax,bx
	div		si
	sub		cx,ax
	mov		si,190H
	mov		bx,word ptr -8[bp]
	xor		dx,dx
	mov		ax,bx
	div		si
	add		ax,cx
	mov		bx,word ptr -6[bp]
	shl		bx,1
	add		ax,word ptr DGROUP:L$101[bx]
	inc		ax
	mov		bx,ax
	mov		cx,7
	xor		dx,dx
	mov		ax,bx
	div		cx
	mov		word ptr -2[bp],dx
	mov		ax,word ptr -2[bp]
; 返回值在AX，恢复SP/BP/DI/SI/CX后近返回。C源级形参不等于全部压栈。
L$44:
	mov		sp,bp
	pop		bp
	pop		di
	pop		si
	pop		cx
	ret
; 主函数局部变量位于SS:BP负偏移。stdio的printf为可变参数接口，实际使用栈传参并由调用者ADD SP清栈。
main_:
	mov		ax,22H
	call		near ptr __STK
	push		bx
	push		cx
	push		dx
	push		si
	push		di
	push		bp
	mov		bp,sp
	sub		sp,0eH
L$45:
	jmp		near ptr L$46
L$46:
	mov		ax,offset DGROUP:L$91
	push		ax
	call		near ptr printf_
	add		sp,2
	lea		ax,-0cH[bp]
	call		near ptr read_number_
	test		ax,ax
	je		L$47
	jmp		near ptr L$48
L$47:
	jmp		L$49
; 1900十进制=076CH；接着与0833H(2099)比较。无符号比较使用JAE/JBE。
L$48:
	cmp		word ptr -0cH[bp],76cH
	jae		L$50
L$49:
	jmp		L$51
L$50:
	cmp		word ptr -0cH[bp],833H
	jbe		L$52
L$51:
	jmp		L$53
L$52:
	jmp		near ptr L$55
L$53:
	mov		ax,offset DGROUP:L$92
	push		ax
	call		near ptr printf_
	add		sp,2
L$54:
	jmp		L$46
L$55:
	mov		ax,offset DGROUP:L$93
	push		ax
	call		near ptr printf_
	add		sp,2
L$56:
	mov		ax,offset DGROUP:L$94
	push		ax
	call		near ptr printf_
	add		sp,2
	lea		ax,-0aH[bp]
	call		near ptr read_number_
	test		ax,ax
	je		L$57
	jmp		near ptr L$58
L$57:
	jmp		L$59
L$58:
	cmp		word ptr -0aH[bp],1
	jae		L$60
L$59:
	jmp		L$61
L$60:
	cmp		word ptr -0aH[bp],0cH
	jbe		L$62
L$61:
	jmp		L$63
L$62:
	jmp		near ptr L$65
L$63:
	mov		ax,offset DGROUP:L$95
	push		ax
	call		near ptr printf_
	add		sp,2
L$64:
	jmp		L$56
; 先输出换行，再LEA BX取得days局部变量地址；DX=month，AX=year；CALL compute_calendar_。
L$65:
	mov		ax,offset DGROUP:L$93
	push		ax
	call		near ptr printf_
	add		sp,2
	lea		bx,-8[bp]
	mov		dx,word ptr -0aH[bp]
	mov		ax,word ptr -0cH[bp]
	call		near ptr compute_calendar_
	mov		word ptr -6[bp],ax
	mov		bx,word ptr -0aH[bp]
	shl		bx,1
	push		word ptr DGROUP:L$103-2[bx]
	mov		ax,word ptr -0cH[bp]
	push		ax
	mov		ax,offset DGROUP:L$96
	push		ax
	call		near ptr printf_
	add		sp,6
	mov		word ptr -2[bp],0
	jmp		near ptr L$66
; 输出首日之前的空白格：每格3空格，padding<column。
L$66:
	mov		ax,word ptr -2[bp]
	cmp		ax,word ptr -6[bp]
	jb		L$67
	jmp		near ptr L$68
L$67:
	mov		ax,offset DGROUP:L$97
	push		ax
	call		near ptr printf_
	add		sp,2
	inc		word ptr -2[bp]
	jmp		L$66
L$68:
	mov		word ptr -4[bp],1
; 日期循环day<=days，无符号比较JBE。随后printf("%2u",day)，两个WORD栈参数，ADD SP,4回收。
L$69:
	mov		ax,word ptr -4[bp]
	cmp		ax,word ptr -8[bp]
	jbe		L$70
	jmp		near ptr L$76
L$70:
	mov		ax,word ptr -4[bp]
	push		ax
	mov		ax,offset DGROUP:L$98
	push		ax
	call		near ptr printf_
	add		sp,4
	inc		word ptr -6[bp]
	mov		ax,word ptr -4[bp]
	cmp		ax,word ptr -8[bp]
	jne		L$71
	jmp		near ptr L$72
; 短路条件day==days || column==7；每周或最后一日换行并将column清零。
L$71:
	cmp		word ptr -6[bp],7
	je		L$72
	jmp		near ptr L$74
L$72:
	mov		ax,offset DGROUP:L$93
	push		ax
	call		near ptr printf_
	add		sp,2
	mov		word ptr -6[bp],0
L$73:
	jmp		near ptr L$75
L$74:
	mov		ax,offset DGROUP:L$99
	push		ax
	call		near ptr printf_
	add		sp,2
; ++day，短跳转回日期循环；机器码和位移见calendar_c.disasm.txt。
L$75:
	inc		word ptr -4[bp]
	jmp		L$69
; main返回0，AX保存返回值；恢复栈帧和调用者寄存器后RET。
L$76:
	mov		word ptr -0eH[bp],0
	mov		ax,word ptr -0eH[bp]
L$77:
	mov		sp,bp
	pop		bp
	pop		di
	pop		si
	pop		dx
	pop		cx
	pop		bx
	ret
L$78:
_TEXT		ENDS
CONST		SEGMENT	WORD PUBLIC USE16 'DATA'
L$79:
    DB	4aH, 61H, 6eH, 75H, 61H, 72H, 79H, 0
L$80:
    DB	46H, 65H, 62H, 72H, 75H, 61H, 72H, 79H
    DB	0
L$81:
    DB	4dH, 61H, 72H, 63H, 68H, 0
L$82:
    DB	41H, 70H, 72H, 69H, 6cH, 0
L$83:
    DB	4dH, 61H, 79H, 0
L$84:
    DB	4aH, 75H, 6eH, 65H, 0
L$85:
    DB	4aH, 75H, 6cH, 79H, 0
L$86:
    DB	41H, 75H, 67H, 75H, 73H, 74H, 0
L$87:
    DB	53H, 65H, 70H, 74H, 65H, 6dH, 62H, 65H
    DB	72H, 0
L$88:
    DB	4fH, 63H, 74H, 6fH, 62H, 65H, 72H, 0
L$89:
    DB	4eH, 6fH, 76H, 65H, 6dH, 62H, 65H, 72H
    DB	0
L$90:
    DB	44H, 65H, 63H, 65H, 6dH, 62H, 65H, 72H
    DB	0
L$91:
    DB	59H, 65H, 61H, 72H, 20H, 28H, 31H, 39H
    DB	30H, 30H, 2dH, 32H, 30H, 39H, 39H, 29H
    DB	3aH, 20H, 0
L$92:
    DB	0aH, 49H, 6eH, 76H, 61H, 6cH, 69H, 64H
    DB	20H, 69H, 6eH, 70H, 75H, 74H, 3aH, 20H
    DB	65H, 6eH, 74H, 65H, 72H, 20H, 79H, 65H
    DB	61H, 72H, 20H, 31H, 39H, 30H, 30H, 2eH
    DB	2eH, 32H, 30H, 39H, 39H, 2eH, 0aH, 0
L$93:
    DB	0aH, 0
L$94:
    DB	4dH, 6fH, 6eH, 74H, 68H, 20H, 28H, 31H
    DB	2dH, 31H, 32H, 29H, 3aH, 20H, 0
L$95:
    DB	0aH, 49H, 6eH, 76H, 61H, 6cH, 69H, 64H
    DB	20H, 69H, 6eH, 70H, 75H, 74H, 3aH, 20H
    DB	65H, 6eH, 74H, 65H, 72H, 20H, 6dH, 6fH
    DB	6eH, 74H, 68H, 20H, 31H, 2eH, 2eH, 31H
    DB	32H, 2eH, 0aH, 0
L$96:
    DB	25H, 75H, 20H, 25H, 73H, 0aH, 53H, 75H
    DB	20H, 4dH, 6fH, 20H, 54H, 75H, 20H, 57H
    DB	65H, 20H, 54H, 68H, 20H, 46H, 72H, 20H
    DB	53H, 61H, 0aH, 0
L$97:
    DB	20H, 20H, 20H, 0
L$98:
    DB	25H, 32H, 75H, 0
L$99:
    DB	20H, 0

CONST		ENDS
CONST2		SEGMENT	WORD PUBLIC USE16 'DATA'
L$100:
    DB	1fH, 0, 1cH, 0, 1fH, 0, 1eH, 0
    DB	1fH, 0, 1eH, 0, 1fH, 0, 1fH, 0
    DB	1eH, 0, 1fH, 0, 1eH, 0
L$101:
    DB	1fH, 0
L$102:
    DB	0, 0, 3, 0, 2, 0, 5, 0
    DB	0, 0, 3, 0, 5, 0, 1, 0
    DB	4, 0, 6, 0, 2, 0, 4, 0

CONST2		ENDS
_DATA		SEGMENT	WORD PUBLIC USE16 'DATA'
L$103:
    DW	offset DGROUP:L$79
    DW	offset DGROUP:L$80
    DW	offset DGROUP:L$81
    DW	offset DGROUP:L$82
    DW	offset DGROUP:L$83
    DW	offset DGROUP:L$84
    DW	offset DGROUP:L$85
    DW	offset DGROUP:L$86
    DW	offset DGROUP:L$87
    DW	offset DGROUP:L$88
    DW	offset DGROUP:L$89
    DW	offset DGROUP:L$90

_DATA		ENDS
		END
