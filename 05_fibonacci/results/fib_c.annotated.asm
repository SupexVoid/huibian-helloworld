; 本文件的指令来自真实 WDIS 输出；仅在行末添加中文分析。
; -0 指定 8086；WDIS 文件头的 .386p/.387 是格式声明，不代表使用这些指令。
.387
.386p
		PUBLIC	main_
		EXTRN	__STK:BYTE
		EXTRN	___iob:BYTE
		EXTRN	fgets_:BYTE
		EXTRN	strlen_:BYTE
		EXTRN	fgetc_:BYTE
		EXTRN	printf_:BYTE
		EXTRN	_small_code_:BYTE
		EXTRN	_cstart_:BYTE
DGROUP		GROUP	CONST,CONST2,_DATA,_BSS
_TEXT		SEGMENT	BYTE PUBLIC USE16 'CODE'
		ASSUME CS:_TEXT, DS:DGROUP, SS:DGROUP
fib_pair_:
	push		ax
	mov		ax,1cH ; 编译器申请检查 28 字节的递归栈空间。
	call		near ptr __STK ; Watcom 运行库的栈边界检查，属于真实编译输出。
	pop		ax
	push		bx
	push		cx
	push		dx
	push		si
	push		di
	push		bp ; 保存调用者 BP，随后建立当前栈帧。
	mov		bp,sp ; BP 固定定位局部变量；SP 继续向低地址分配空间。
	sub		sp,0eH ; 递归函数为局部量和临时量保留 14 字节。
L$1:
	mov		word ptr -0cH[bp],ax
	cmp		word ptr -0cH[bp],0
	jne		L$2
	jmp		near ptr L$3
L$2:
	jmp		near ptr L$8
L$3:
	mov		word ptr -8[bp],0
L$4:
	cmp		word ptr -8[bp],6
	jb		L$5
	jmp		near ptr L$7
L$5:
	mov		bx,word ptr -8[bp]
	shl		bx,1
	mov		word ptr _fib_a[bx],0
	mov		bx,word ptr -8[bp]
	shl		bx,1
	mov		word ptr _fib_b[bx],0
L$6:
	inc		word ptr -8[bp]
	jmp		L$4
L$7:
	mov		word ptr _fib_b,1
	jmp		near ptr L$18
L$8:
	mov		ax,word ptr -0cH[bp]
	dec		ax
	call		near ptr fib_pair_ ; 真实近调用；参数通过 AX 传递，递归调用处为 n-1；返回 IP 入栈。
	mov		word ptr -6[bp],0
	mov		word ptr -8[bp],0
	jmp		near ptr L$9
L$9:
	cmp		word ptr -8[bp],6
	jb		L$10
	jmp		near ptr L$18
L$10:
	mov		bx,word ptr -8[bp]
	shl		bx,1
	mov		ax,word ptr _fib_b[bx]
	mov		word ptr -2[bp],ax
	mov		bx,word ptr -8[bp]
	shl		bx,1
	mov		ax,word ptr _fib_a[bx]
	add		ax,word ptr -2[bp]
	mov		bx,word ptr -6[bp]
	add		bx,ax
	mov		word ptr -4[bp],bx
	cmp		word ptr -4[bp],2710H ; 2710H=10000，判断这一位是否向高位进位。
	jb		L$11
	jmp		near ptr L$12
L$11:
	jmp		L$13
L$12:
	mov		word ptr -0eH[bp],1
	jmp		L$14
L$13:
	mov		word ptr -0eH[bp],0
L$14:
	mov		ax,word ptr -0eH[bp]
	mov		word ptr -6[bp],ax
	cmp		word ptr -6[bp],0
	jne		L$15
	jmp		near ptr L$16
L$15:
	add		word ptr -4[bp],0d8f0H ; D8F0H 在 16 位模运算中等价于减 10000。
L$16:
	mov		bx,word ptr -8[bp]
	shl		bx,1
	mov		ax,word ptr -2[bp]
	mov		word ptr _fib_a[bx],ax
	mov		bx,word ptr -8[bp]
	shl		bx,1
	mov		ax,word ptr -4[bp]
	mov		word ptr _fib_b[bx],ax
L$17:
	inc		word ptr -8[bp]
	jmp		L$9
L$18:
	mov		sp,bp ; 回收当前函数的局部栈空间。
	pop		bp
	pop		di
	pop		si
	pop		dx
	pop		cx
	pop		bx
	ret ; 从 SS:SP 弹出返回 IP，SP 增加 2。
read_n_:
	push		ax
	mov		ax,6eH
	call		near ptr __STK ; Watcom 运行库的栈边界检查，属于真实编译输出。
	pop		ax
	push		bx
	push		cx
	push		dx
	push		si
	push		di
	push		bp ; 保存调用者 BP，随后建立当前栈帧。
	mov		bp,sp ; BP 固定定位局部变量；SP 继续向低地址分配空间。
	sub		sp,60H
L$19:
	mov		word ptr -0aH[bp],ax
	mov		bx,offset ___iob
	mov		dx,52H
	lea		ax,-5eH[bp]
	call		near ptr fgets_
	test		ax,ax
	jne		L$20
	jmp		near ptr L$21
L$20:
	jmp		L$22
L$21:
	mov		word ptr -0cH[bp],0ffffH
	jmp		near ptr L$54
L$22:
	lea		ax,-5eH[bp]
	call		near ptr strlen_
	mov		word ptr -4[bp],ax
	cmp		word ptr -4[bp],0
	jne		L$23
	jmp		near ptr L$24
L$23:
	mov		si,word ptr -4[bp]
	cmp		byte ptr -5fH[bp+si],0aH
	je		L$25
L$24:
	jmp		near ptr L$26
L$25:
	add		word ptr -4[bp],0ffffH
	mov		si,word ptr -4[bp]
	mov		byte ptr -5eH[bp+si],0
	jmp		near ptr L$37
L$26:
	cmp		word ptr -4[bp],51H
	je		L$27
	jmp		near ptr L$37
L$27:
	cmp		word ptr ___iob+2,0
	jg		L$28
	jmp		near ptr L$29
L$28:
	mov		bx,word ptr ___iob
	mov		al,byte ptr [bx]
	xor		ah,ah
	sub		ax,0dH
	cmp		ax,0dH
	jbe		L$29
	jmp		near ptr L$30
L$29:
	mov		ax,offset ___iob
	call		near ptr fgetc_
	mov		word ptr -60H[bp],ax
	jmp		near ptr L$31
L$30:
	dec		word ptr ___iob+2
	mov		bx,word ptr ___iob
	inc		word ptr ___iob
	mov		al,byte ptr [bx]
	xor		ah,ah
	mov		word ptr -60H[bp],ax
L$31:
	mov		ax,word ptr -60H[bp]
	mov		word ptr -2[bp],ax
	cmp		word ptr -2[bp],0aH
	je		L$32
	jmp		near ptr L$33
L$32:
	jmp		L$34
L$33:
	cmp		word ptr -2[bp],0ffffH
	jne		L$35
L$34:
	jmp		L$36
L$35:
	jmp		L$27
L$36:
	mov		word ptr -0cH[bp],0
	jmp		near ptr L$54
L$37:
	cmp		word ptr -4[bp],0
	jne		L$38
	jmp		near ptr L$39
L$38:
	mov		si,word ptr -4[bp]
	cmp		byte ptr -5fH[bp+si],0dH
	je		L$40
L$39:
	jmp		near ptr L$41
L$40:
	add		word ptr -4[bp],0ffffH
	mov		si,word ptr -4[bp]
	mov		byte ptr -5eH[bp+si],0
L$41:
	cmp		word ptr -4[bp],0
	jne		L$42
	jmp		near ptr L$43
L$42:
	cmp		word ptr -4[bp],3
	jbe		L$44
L$43:
	mov		word ptr -0cH[bp],0
	jmp		near ptr L$54
L$44:
	mov		word ptr -8[bp],0
	mov		word ptr -6[bp],0
L$45:
	mov		ax,word ptr -6[bp]
	cmp		ax,word ptr -4[bp]
	jb		L$46
	jmp		near ptr L$51
L$46:
	mov		si,word ptr -6[bp]
	cmp		byte ptr -5eH[bp+si],30H
	jae		L$47
	jmp		near ptr L$48
L$47:
	mov		si,word ptr -6[bp]
	cmp		byte ptr -5eH[bp+si],39H
	jbe		L$49
L$48:
	mov		word ptr -0cH[bp],0
	jmp		near ptr L$54
L$49:
	mov		si,word ptr -6[bp]
	mov		al,byte ptr -5eH[bp+si]
	xor		ah,ah
	mov		bx,ax
	mov		ax,word ptr -8[bp]
	mov		si,0aH
	mul		si
	lea		si,-30H[bx]
	add		ax,si
	mov		word ptr -8[bp],ax
L$50:
	inc		word ptr -6[bp]
	jmp		L$45
L$51:
	cmp		word ptr -8[bp],1
	jb		L$52
	cmp		word ptr -8[bp],64H
	jbe		L$53
L$52:
	mov		word ptr -0cH[bp],0
	jmp		near ptr L$54
L$53:
	mov		ax,word ptr -8[bp]
	mov		bx,word ptr -0aH[bp]
	mov		word ptr [bx],ax
	mov		word ptr -0cH[bp],1
L$54:
	mov		ax,word ptr -0cH[bp]
L$55:
	mov		sp,bp ; 回收当前函数的局部栈空间。
	pop		bp
	pop		di
	pop		si
	pop		dx
	pop		cx
	pop		bx
	ret ; 从 SS:SP 弹出返回 IP，SP 增加 2。
main_:
	mov		ax,1aH
	call		near ptr __STK ; Watcom 运行库的栈边界检查，属于真实编译输出。
	push		bx
	push		cx
	push		dx
	push		si
	push		di
	push		bp ; 保存调用者 BP，随后建立当前栈帧。
	mov		bp,sp ; BP 固定定位局部变量；SP 继续向低地址分配空间。
	sub		sp,8
L$56:
	jmp		near ptr L$57
L$57:
	mov		ax,offset DGROUP:L$73
	push		ax
	call		near ptr printf_ ; 可变参数 printf 使用栈传参，后续 ADD SP 由调用者清理。
	add		sp,2
	lea		ax,-6[bp]
	call		near ptr read_n_
	mov		word ptr -4[bp],ax
	cmp		word ptr -4[bp],0
	jge		L$58
	jmp		near ptr L$59
L$58:
	jmp		L$60
L$59:
	mov		word ptr -8[bp],1
	jmp		near ptr L$70
L$60:
	cmp		word ptr -4[bp],0
	jne		L$61
	mov		ax,offset DGROUP:L$74
	push		ax
	call		near ptr printf_ ; 可变参数 printf 使用栈传参，后续 ADD SP 由调用者清理。
	add		sp,2
L$61:
	cmp		word ptr -4[bp],0
	je		L$57
	jmp		near ptr L$62
L$62:
	mov		ax,word ptr -6[bp]
	call		near ptr fib_pair_ ; 真实近调用；参数通过 AX 传递，递归调用处为 n-1；返回 IP 入栈。
	mov		ax,word ptr -6[bp]
	push		ax
	mov		ax,offset DGROUP:L$75
	push		ax
	call		near ptr printf_ ; 可变参数 printf 使用栈传参，后续 ADD SP 由调用者清理。
	add		sp,4
	mov		word ptr -2[bp],5
	jmp		near ptr L$63
L$63:
	cmp		word ptr -2[bp],0
	jle		L$64
	mov		bx,word ptr -2[bp]
	shl		bx,1
	cmp		word ptr _fib_a[bx],0
	je		L$65
L$64:
	jmp		near ptr L$66
L$65:
	add		word ptr -2[bp],0ffffH
	jmp		L$63
L$66:
	mov		bx,word ptr -2[bp]
	shl		bx,1
	push		word ptr _fib_a[bx]
	mov		bx,offset DGROUP:L$76
	push		bx
	call		near ptr printf_ ; 可变参数 printf 使用栈传参，后续 ADD SP 由调用者清理。
	add		sp,4
	jmp		near ptr L$67
L$67:
	add		word ptr -2[bp],0ffffH
	cmp		word ptr -2[bp],0
	jge		L$68
	jmp		near ptr L$69
L$68:
	mov		bx,word ptr -2[bp]
	shl		bx,1
	push		word ptr _fib_a[bx]
	mov		bx,offset DGROUP:L$77
	push		bx
	call		near ptr printf_ ; 可变参数 printf 使用栈传参，后续 ADD SP 由调用者清理。
	add		sp,4
	jmp		L$67
L$69:
	mov		ax,offset DGROUP:L$78
	push		ax
	call		near ptr printf_ ; 可变参数 printf 使用栈传参，后续 ADD SP 由调用者清理。
	add		sp,2
	mov		word ptr -8[bp],0
L$70:
	mov		ax,word ptr -8[bp]
L$71:
	mov		sp,bp ; 回收当前函数的局部栈空间。
	pop		bp
	pop		di
	pop		si
	pop		dx
	pop		cx
	pop		bx
	ret ; 从 SS:SP 弹出返回 IP，SP 增加 2。
L$72:
_TEXT		ENDS
CONST		SEGMENT	WORD PUBLIC USE16 'DATA'
L$73:
    DB	45H, 6eH, 74H, 65H, 72H, 20H, 6eH, 20H
    DB	28H, 31H, 2eH, 2eH, 31H, 30H, 30H, 29H
    DB	3aH, 20H, 0
L$74:
    DB	49H, 6eH, 76H, 61H, 6cH, 69H, 64H, 20H
    DB	69H, 6eH, 70H, 75H, 74H, 2eH, 20H, 45H
    DB	6eH, 74H, 65H, 72H, 20H, 61H, 6eH, 20H
    DB	69H, 6eH, 74H, 65H, 67H, 65H, 72H, 20H
    DB	66H, 72H, 6fH, 6dH, 20H, 31H, 20H, 74H
    DB	6fH, 20H, 31H, 30H, 30H, 2eH, 0aH, 0
L$75:
    DB	46H, 28H, 25H, 75H, 29H, 20H, 3dH, 20H
    DB	0
L$76:
    DB	25H, 75H, 0
L$77:
    DB	25H, 30H, 34H, 75H, 0
L$78:
    DB	0aH, 0

CONST		ENDS
CONST2		SEGMENT	WORD PUBLIC USE16 'DATA'
CONST2		ENDS
_DATA		SEGMENT	WORD PUBLIC USE16 'DATA'
_DATA		ENDS
_BSS		SEGMENT	WORD PUBLIC USE16 'BSS'
    ORG 0
_fib_b    LABEL	BYTE
    ORG 0cH
_fib_a    LABEL	BYTE
    ORG 18H
_BSS		ENDS
		END
