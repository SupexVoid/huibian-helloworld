; WDIS 实际生成清单的加注版本；下面原有指令、常量和标签保持不变。
.387
.386p
		PUBLIC	main_
		EXTRN	__STK:BYTE
		EXTRN	__get_errno_ptr_:BYTE
		EXTRN	strtol_:BYTE
		EXTRN	_ov_saved_flags:BYTE
		EXTRN	_ov_saved_cs:BYTE
		EXTRN	_ov_saved_ip:BYTE
		EXTRN	_ov_frame_ss:BYTE
		EXTRN	_ov_saved_ax:BYTE
		EXTRN	_ov_frame_sp:BYTE
		EXTRN	_ov_entry_flags:BYTE
		EXTRN	_ov_count:BYTE
		EXTRN	strcmp_:BYTE
		EXTRN	printf_:BYTE
		EXTRN	puts_:BYTE
		EXTRN	_dos_getvect_:BYTE
		EXTRN	overflow_isr_:BYTE
		EXTRN	_dos_setvect_:BYTE
		EXTRN	__argc:BYTE
		EXTRN	_small_code_:BYTE
		EXTRN	_cstart_:BYTE
DGROUP		GROUP	CONST,CONST2,_DATA,_BSS
_TEXT		SEGMENT	BYTE PUBLIC USE16 'CODE'
		ASSUME CS:_TEXT, DS:DGROUP, SS:DGROUP
; C 内联加法：先符号扩展，低字 ADD 后用 INTO 检查 OF，高字 ADC 接续 CF。
add_words_:
	mov		ax,10H
	call		near ptr __STK
	push		bx
	push		cx
	push		dx
	push		si
	push		di
	push		bp
	mov		bp,sp
	sub		sp,2
L$1:
	mov		ax,word ptr _operand_a
; AX 的符号扩展到 DX，高字只能为 0000h 或 FFFFh。
	cwd
	mov		si,dx
	mov		ax,word ptr _operand_b
; AX 的符号扩展到 DX，高字只能为 0000h 或 FFFFh。
	cwd
	mov		di,dx
	mov		bx,ax
	mov		ax,word ptr _operand_a
	mov		dx,si
	add		ax,bx
	pushf
	pop		word ptr _flags_before
	mov		word ptr _sp_before,sp
; OF=1 时 CPU 压入 FLAGS、CS、下一条 IP 并进入向量 4；OF=0 顺序继续。
	into
	mov		word ptr _sp_after,sp
	pushf
	pop		word ptr _flags_after
	mov		word ptr _result_low,ax
; IRET 已恢复低字的 CF；此处完成高字，得到精确 32 位结果。
	adc		dx,di
	mov		word ptr _result_high,dx
L$2:
	mov		sp,bp
	pop		bp
	pop		di
	pop		si
	pop		dx
	pop		cx
	pop		bx
	ret
; C 内联减法：低字 SUB 后用 INTO 检查 OF，高字 SBB 接续借位。
subtract_words_:
	mov		ax,10H
	call		near ptr __STK
	push		bx
	push		cx
	push		dx
	push		si
	push		di
	push		bp
	mov		bp,sp
	sub		sp,2
L$3:
	mov		ax,word ptr _operand_a
; AX 的符号扩展到 DX，高字只能为 0000h 或 FFFFh。
	cwd
	mov		si,dx
	mov		ax,word ptr _operand_b
; AX 的符号扩展到 DX，高字只能为 0000h 或 FFFFh。
	cwd
	mov		di,dx
	mov		bx,ax
	mov		ax,word ptr _operand_a
	mov		dx,si
	sub		ax,bx
	pushf
	pop		word ptr _flags_before
	mov		word ptr _sp_before,sp
; OF=1 时 CPU 压入 FLAGS、CS、下一条 IP 并进入向量 4；OF=0 顺序继续。
	into
	mov		word ptr _sp_after,sp
	pushf
	pop		word ptr _flags_after
	mov		word ptr _result_low,ax
; IRET 已恢复低字的 CF；此处完成高字，得到精确 32 位结果。
	sbb		dx,di
	mov		word ptr _result_high,dx
L$4:
	mov		sp,bp
	pop		bp
	pop		di
	pop		si
	pop		dx
	pop		cx
	pop		bx
	ret
; 由无符号高低字构造可表示的 32 位 long。
signed_result_:
	mov		ax,14H
	call		near ptr __STK
	push		bx
	push		cx
	push		si
	push		di
	push		bp
	mov		bp,sp
	sub		sp,8
L$5:
	mov		dx,word ptr _result_high
	xor		ax,ax
	mov		word ptr -4[bp],dx
	mov		word ptr -2[bp],ax
	cmp		word ptr -2[bp],0
	jle		L$6
	jmp		near ptr L$7
L$6:
	cmp		word ptr -2[bp],0
	jne		L$8
	cmp		word ptr -4[bp],8000H
	jb		L$8
L$7:
	add		word ptr -4[bp],0
	adc		word ptr -2[bp],0ffffH
L$8:
	mov		dx,word ptr -4[bp]
	mov		ax,word ptr -2[bp]
	mov		ax,dx
	xor		dx,dx
	mov		si,dx
	mov		cx,ax
	mov		bx,word ptr _result_low
	xor		ax,ax
	mov		dx,bx
	add		si,dx
	mov		word ptr -8[bp],si
	adc		cx,ax
	mov		word ptr -6[bp],cx
	mov		ax,word ptr -8[bp]
	mov		dx,word ptr -6[bp]
L$9:
	mov		sp,bp
	pop		bp
	pop		di
	pop		si
	pop		cx
	pop		bx
	ret
; strtol 输入转换：检查空串、错误、尾随字符及 16 位范围。
parse_operand_:
	push		ax
	mov		ax,18H
	call		near ptr __STK
	pop		ax
	push		bx
	push		cx
	push		si
	push		di
	push		bp
	mov		bp,sp
	sub		sp,0cH
L$10:
	mov		word ptr -6[bp],ax
	mov		word ptr -8[bp],dx
	mov		bx,word ptr -6[bp]
	cmp		byte ptr [bx],0
	jne		L$11
	jmp		near ptr L$12
L$11:
	jmp		L$13
L$12:
	mov		word ptr -2[bp],0
	jmp		near ptr L$21
L$13:
	call		near ptr __get_errno_ptr_
	mov		bx,ax
	mov		word ptr [bx],0
	mov		bx,0aH
	lea		dx,-4[bp]
	mov		ax,word ptr -6[bp]
	call		near ptr strtol_
	mov		bx,ax
	mov		ax,dx
	mov		word ptr -0cH[bp],bx
	mov		word ptr -0aH[bp],ax
	call		near ptr __get_errno_ptr_
	mov		bx,ax
	cmp		word ptr [bx],0
	je		L$14
	jmp		near ptr L$15
L$14:
	mov		bx,word ptr -4[bp]
	cmp		byte ptr [bx],0
	je		L$16
L$15:
	jmp		near ptr L$17
L$16:
	cmp		word ptr -0aH[bp],0ffffH
	jl		L$17
	cmp		word ptr -0aH[bp],0ffffH
	jne		L$18
	cmp		word ptr -0cH[bp],8000H
	jae		L$18
L$17:
	jmp		near ptr L$19
L$18:
	cmp		word ptr -0aH[bp],0
	jg		L$19
	cmp		word ptr -0aH[bp],0
	jne		L$20
	cmp		word ptr -0cH[bp],7fffH
	jbe		L$20
L$19:
	mov		word ptr -2[bp],0
	jmp		near ptr L$21
L$20:
	mov		ax,word ptr -0cH[bp]
	mov		bx,word ptr -8[bp]
	mov		word ptr [bx],ax
	mov		word ptr -2[bp],1
L$21:
	mov		ax,word ptr -2[bp]
L$22:
	mov		sp,bp
	pop		bp
	pop		di
	pop		si
	pop		cx
	pop		bx
	ret
; 运行完成后的参考值和现场核对；这里的条件判断不负责触发 ISR。
run_case_:
	push		ax
	mov		ax,62H
	call		near ptr __STK
	pop		ax
	push		cx
	push		si
	push		di
	push		bp
	mov		bp,sp
	sub		sp,30H
L$23:
	mov		word ptr -0cH[bp],ax
	mov		word ptr -0aH[bp],dx
	mov		word ptr -8[bp],bx
	mov		ax,word ptr -0aH[bp]
	mov		word ptr _operand_a,ax
	mov		ax,word ptr -8[bp]
	mov		word ptr _operand_b,ax
	mov		word ptr _ov_saved_flags,0
	mov		ax,word ptr _ov_saved_flags
	mov		word ptr _ov_saved_cs,ax
	mov		ax,word ptr _ov_saved_cs
	mov		word ptr _ov_saved_ip,ax
	mov		word ptr _ov_frame_ss,0
	mov		ax,word ptr _ov_frame_ss
	mov		word ptr _ov_saved_ax,ax
	mov		ax,word ptr _ov_saved_ax
	mov		word ptr _ov_frame_sp,ax
	mov		ax,word ptr _ov_frame_sp
	mov		word ptr _ov_entry_flags,ax
	mov		ax,word ptr _ov_count
	mov		word ptr -16H[bp],ax
	mov		dx,offset DGROUP:L$124
	mov		ax,word ptr -0cH[bp]
	call		near ptr strcmp_
	test		ax,ax
	jne		L$24
	jmp		near ptr L$25
L$24:
	jmp		L$26
L$25:
	call		near ptr add_words_
	jmp		L$27
L$26:
	call		near ptr subtract_words_
L$27:
	mov		ax,word ptr _ov_count
	sub		ax,word ptr -16H[bp]
	mov		word ptr -14H[bp],ax
	mov		ax,word ptr _flags_before
	and		ax,1
	mov		word ptr -12H[bp],ax
	mov		cl,0bH
	mov		ax,word ptr _flags_before
	shr		ax,cl
	and		ax,1
	mov		word ptr -10H[bp],ax
	call		near ptr signed_result_
	mov		bx,ax
	mov		ax,dx
	mov		word ptr -1aH[bp],bx
	mov		word ptr -18H[bp],ax
	mov		bx,word ptr -0aH[bp]
	xor		ax,ax
	mov		word ptr -26H[bp],bx
	mov		word ptr -24H[bp],ax
	mov		bx,word ptr -8[bp]
	xor		ax,ax
	mov		word ptr -22H[bp],bx
	mov		word ptr -20H[bp],ax
	mov		dx,offset DGROUP:L$124
	mov		ax,word ptr -0cH[bp]
	call		near ptr strcmp_
	test		ax,ax
	jne		L$28
	jmp		near ptr L$29
L$28:
	jmp		near ptr L$35
L$29:
	mov		ax,word ptr -0aH[bp]
; AX 的符号扩展到 DX，高字只能为 0000h 或 FFFFh。
	cwd
	mov		si,ax
	mov		cx,dx
	mov		ax,word ptr -8[bp]
; AX 的符号扩展到 DX，高字只能为 0000h 或 FFFFh。
	cwd
	mov		bx,ax
	mov		ax,dx
	add		si,bx
	mov		word ptr -1eH[bp],si
	adc		cx,ax
	mov		word ptr -1cH[bp],cx
	mov		bx,word ptr -26H[bp]
	add		bx,word ptr -22H[bp]
	mov		ax,word ptr -24H[bp]
	adc		ax,word ptr -20H[bp]
	test		ax,ax
	je		L$30
	jmp		near ptr L$31
L$30:
	jmp		L$32
L$31:
	mov		word ptr -28H[bp],1
	jmp		L$33
L$32:
	mov		word ptr -28H[bp],0
L$33:
	mov		ax,word ptr -28H[bp]
	mov		word ptr -0eH[bp],ax
L$34:
	jmp		near ptr L$40
L$35:
	mov		ax,word ptr -0aH[bp]
; AX 的符号扩展到 DX，高字只能为 0000h 或 FFFFh。
	cwd
	mov		si,ax
	mov		cx,dx
	mov		ax,word ptr -8[bp]
; AX 的符号扩展到 DX，高字只能为 0000h 或 FFFFh。
	cwd
	mov		bx,ax
	mov		ax,dx
	sub		si,bx
	mov		word ptr -1eH[bp],si
	sbb		cx,ax
	mov		word ptr -1cH[bp],cx
	mov		ax,word ptr -24H[bp]
	cmp		ax,word ptr -20H[bp]
	jae		L$36
	jmp		near ptr L$37
L$36:
	mov		ax,word ptr -24H[bp]
	cmp		ax,word ptr -20H[bp]
	jne		L$38
	mov		ax,word ptr -26H[bp]
	cmp		ax,word ptr -22H[bp]
	jae		L$38
L$37:
	mov		word ptr -2aH[bp],1
	jmp		near ptr L$39
L$38:
	mov		word ptr -2aH[bp],0
L$39:
	mov		ax,word ptr -2aH[bp]
	mov		word ptr -0eH[bp],ax
L$40:
	cmp		word ptr -1cH[bp],0ffffH
	jge		L$41
	jmp		near ptr L$43
L$41:
	cmp		word ptr -1cH[bp],0ffffH
	jne		L$42
	cmp		word ptr -1eH[bp],8000H
	jae		L$42
	jmp		near ptr L$43
L$42:
	cmp		word ptr -1cH[bp],0
	jg		L$43
	cmp		word ptr -1cH[bp],0
	jne		L$44
	cmp		word ptr -1eH[bp],7fffH
	jbe		L$44
L$43:
	mov		word ptr -2eH[bp],1
	jmp		near ptr L$45
L$44:
	mov		word ptr -2eH[bp],0
L$45:
	mov		ax,word ptr -2eH[bp]
	mov		word ptr -4[bp],ax
	mov		ax,word ptr -18H[bp]
	cmp		ax,word ptr -1cH[bp]
	je		L$46
	jmp		near ptr L$47
L$46:
	mov		ax,word ptr -1aH[bp]
	cmp		ax,word ptr -1eH[bp]
	jne		L$47
	mov		ax,word ptr -12H[bp]
	cmp		ax,word ptr -0eH[bp]
	je		L$48
L$47:
	jmp		near ptr L$49
L$48:
	mov		ax,word ptr -10H[bp]
	cmp		ax,word ptr -4[bp]
	je		L$50
L$49:
	jmp		near ptr L$51
L$50:
	mov		ax,word ptr -14H[bp]
	cmp		ax,word ptr -4[bp]
	je		L$52
L$51:
	jmp		near ptr L$53
L$52:
	mov		ax,word ptr _flags_before
	cmp		ax,word ptr _flags_after
	je		L$54
L$53:
	jmp		near ptr L$55
L$54:
	mov		ax,word ptr _sp_before
	cmp		ax,word ptr _sp_after
	je		L$56
L$55:
	jmp		L$57
L$56:
	mov		word ptr -2cH[bp],1
	jmp		L$58
L$57:
	mov		word ptr -2cH[bp],0
L$58:
	mov		ax,word ptr -2cH[bp]
	mov		word ptr -2[bp],ax
	cmp		word ptr -14H[bp],0
	jne		L$59
	jmp		near ptr L$70
L$59:
	cmp		word ptr -2[bp],0
	je		L$60
	mov		ax,word ptr _ov_saved_flags
	cmp		ax,word ptr _flags_before
	jne		L$60
	jmp		near ptr L$61
L$60:
	jmp		L$62
L$61:
	test		word ptr _ov_entry_flags,300H
	je		L$63
L$62:
	jmp		near ptr L$64
L$63:
	mov		ax,word ptr _sp_before
	sub		ax,6
	cmp		ax,word ptr _ov_frame_sp
	je		L$65
L$64:
	jmp		near ptr L$66
L$65:
	mov		ax,word ptr _ov_saved_ax
	cmp		ax,word ptr _result_low
	je		L$67
L$66:
	jmp		L$68
L$67:
	mov		word ptr -30H[bp],1
	jmp		L$69
L$68:
	mov		word ptr -30H[bp],0
L$69:
	mov		ax,word ptr -30H[bp]
	mov		word ptr -2[bp],ax
L$70:
	mov		ax,word ptr _ov_saved_ax
	push		ax
	mov		ax,word ptr _ov_saved_ip
	push		ax
	mov		ax,word ptr _ov_saved_cs
	push		ax
	mov		ax,word ptr _ov_frame_sp
	push		ax
	mov		ax,word ptr _sp_after
	push		ax
	mov		ax,word ptr _sp_before
	push		ax
	mov		ax,word ptr _ov_entry_flags
	push		ax
	mov		ax,word ptr _ov_saved_flags
	push		ax
	mov		ax,word ptr _flags_after
	push		ax
	mov		ax,word ptr _flags_before
	push		ax
	mov		dx,word ptr -1aH[bp]
	mov		ax,word ptr -18H[bp]
	push		ax
	push		dx
	mov		ax,word ptr -14H[bp]
	push		ax
	mov		ax,word ptr -10H[bp]
	push		ax
	mov		ax,word ptr -12H[bp]
	push		ax
	mov		ax,word ptr _result_low
	push		ax
	mov		ax,word ptr -8[bp]
	push		ax
	mov		ax,word ptr -0aH[bp]
	push		ax
	mov		ax,word ptr -0cH[bp]
	push		ax
	mov		ax,offset DGROUP:L$125
	push		ax
	call		near ptr printf_
	add		sp,28H
	mov		ax,word ptr -2[bp]
	mov		word ptr -6[bp],ax
	mov		ax,word ptr -6[bp]
L$71:
	mov		sp,bp
	pop		bp
	pop		di
	pop		si
	pop		cx
	ret
; 检查参数；保存、安装、读回向量；运行后恢复旧向量再返回。
main_:
	push		ax
	mov		ax,46H
	call		near ptr __STK
	pop		ax
	push		bx
	push		cx
	push		si
	push		di
	push		bp
	mov		bp,sp
	sub		sp,2eH
L$72:
	mov		word ptr -10H[bp],ax
	mov		word ptr -0eH[bp],dx
	mov		word ptr -0aH[bp],0
	mov		word ptr -8[bp],0
	mov		word ptr -6[bp],1
	cmp		word ptr -10H[bp],1
	je		L$73
	jmp		near ptr L$74
L$73:
	jmp		near ptr L$83
L$74:
	cmp		word ptr -10H[bp],4
	je		L$75
	jmp		near ptr L$78
L$75:
	mov		dx,offset DGROUP:L$124
	mov		bx,word ptr -0eH[bp]
	mov		ax,word ptr 2[bx]
	call		near ptr strcmp_
	test		ax,ax
	jne		L$76
	jmp		near ptr L$77
L$76:
	mov		dx,offset DGROUP:L$126
	mov		bx,word ptr -0eH[bp]
	mov		ax,word ptr 2[bx]
	call		near ptr strcmp_
	test		ax,ax
	jne		L$78
L$77:
	jmp		near ptr L$79
L$78:
	jmp		L$80
L$79:
	lea		dx,-0aH[bp]
	mov		bx,word ptr -0eH[bp]
	mov		ax,word ptr 4[bx]
	call		near ptr parse_operand_
	test		ax,ax
	jne		L$81
L$80:
	jmp		near ptr L$82
L$81:
	lea		dx,-8[bp]
	mov		bx,word ptr -0eH[bp]
	mov		ax,word ptr 6[bx]
	call		near ptr parse_operand_
	test		ax,ax
	jne		L$83
L$82:
	jmp		near ptr L$84
L$83:
	jmp		near ptr L$85
L$84:
	mov		ax,offset DGROUP:L$127
	call		near ptr puts_
	mov		word ptr -0cH[bp],2
	jmp		near ptr L$121
L$85:
	jmp		near ptr L$87
L$86:
	mov		ax,offset DGROUP:L$128
	call		near ptr puts_
	mov		word ptr -0cH[bp],2
L$87:
	mov		ax,4
	call		near ptr _dos_getvect_
	mov		cx,ax
	mov		ax,dx
	mov		word ptr -1cH[bp],cx
	mov		word ptr -1aH[bp],ax
	mov		word ptr _ov_count,0
	mov		cx,seg overflow_isr_
	mov		dx,offset overflow_isr_
	mov		ax,dx
	mov		dx,4
	mov		bx,ax
	mov		ax,dx
	call		near ptr _dos_setvect_
	mov		ax,4
	call		near ptr _dos_getvect_
	mov		cx,ax
	mov		ax,dx
	mov		word ptr -18H[bp],cx
	mov		word ptr -16H[bp],ax
	mov		dx,seg overflow_isr_
	mov		si,offset overflow_isr_
	mov		cx,word ptr -18H[bp]
	mov		ax,word ptr -16H[bp]
	mov		bx,si
	cmp		ax,dx
	je		L$88
	jmp		near ptr L$89
L$88:
	cmp		cx,bx
	jne		L$89
	mov		word ptr -1eH[bp],1
	jmp		L$90
L$89:
	mov		word ptr -1eH[bp],0
L$90:
	mov		ax,word ptr -1eH[bp]
	mov		word ptr -4[bp],ax
	mov		ax,word ptr -4[bp]
	push		ax
	mov		dx,word ptr -18H[bp]
	mov		ax,word ptr -16H[bp]
	push		dx
	mov		dx,word ptr -18H[bp]
	mov		ax,word ptr -16H[bp]
	mov		dx,ax
	xor		ax,ax
	mov		bx,dx
	mov		dx,ax
	push		bx
	mov		dx,word ptr -1cH[bp]
	mov		ax,word ptr -1aH[bp]
	push		dx
	mov		dx,word ptr -1cH[bp]
	mov		ax,word ptr -1aH[bp]
	mov		dx,ax
	xor		ax,ax
	mov		bx,dx
	mov		dx,ax
	push		bx
	mov		ax,offset DGROUP:L$129
	push		ax
	call		near ptr printf_
	add		sp,0cH
	cmp		word ptr -4[bp],0
	je		L$91
	jmp		near ptr L$92
L$91:
	jmp		near ptr L$106
L$92:
	cmp		word ptr -10H[bp],1
	je		L$93
	jmp		near ptr L$103
L$93:
	mov		word ptr -2[bp],0
L$94:
	cmp		word ptr -2[bp],8
	jl		L$95
	jmp		near ptr L$102
L$95:
	mov		bx,word ptr -2[bp]
	shl		bx,1
	mov		ax,word ptr DGROUP:L$135[bx]
	mov		word ptr -22H[bp],ax
	mov		bx,word ptr -2[bp]
	shl		bx,1
	mov		ax,word ptr DGROUP:L$134[bx]
	mov		word ptr -20H[bp],ax
	cmp		word ptr -2[bp],4
	jge		L$96
	jmp		near ptr L$97
L$96:
	jmp		L$98
L$97:
	mov		word ptr -24H[bp],offset DGROUP:L$124
	jmp		L$99
L$98:
	mov		word ptr -24H[bp],offset DGROUP:L$126
L$99:
	mov		ax,word ptr -24H[bp]
	mov		bx,word ptr -22H[bp]
	mov		dx,word ptr -20H[bp]
	call		near ptr run_case_
	test		ax,ax
	je		L$100
	jmp		near ptr L$101
L$100:
	mov		word ptr -6[bp],0
L$101:
	inc		word ptr -2[bp]
	jmp		L$94
L$102:
	jmp		near ptr L$105
L$103:
	mov		bx,word ptr -8[bp]
	mov		dx,word ptr -0aH[bp]
	mov		si,word ptr -0eH[bp]
	mov		ax,word ptr 2[si]
	call		near ptr run_case_
	test		ax,ax
	je		L$104
	jmp		near ptr L$105
L$104:
	mov		word ptr -6[bp],0
L$105:
	jmp		L$107
L$106:
	mov		word ptr -6[bp],0
L$107:
	mov		ax,word ptr -1cH[bp]
	mov		cx,word ptr -1aH[bp]
	mov		dx,4
	mov		bx,ax
	mov		ax,dx
	call		near ptr _dos_setvect_
	mov		ax,4
	call		near ptr _dos_getvect_
	mov		cx,ax
	mov		ax,dx
	mov		word ptr -14H[bp],cx
	mov		word ptr -12H[bp],ax
	mov		dx,word ptr -14H[bp]
	mov		ax,word ptr -12H[bp]
	mov		word ptr -28H[bp],dx
	push		word ptr -28H[bp]
	mov		dx,word ptr -14H[bp]
	mov		ax,word ptr -12H[bp]
	mov		cx,ax
	xor		ax,ax
	mov		dx,cx
	mov		cx,ax
	mov		word ptr -26H[bp],dx
	push		word ptr -26H[bp]
	mov		cx,word ptr -14H[bp]
	mov		ax,word ptr -12H[bp]
	mov		bx,word ptr -1cH[bp]
	mov		dx,word ptr -1aH[bp]
	cmp		ax,dx
	je		L$108
	jmp		near ptr L$109
L$108:
	cmp		cx,bx
	jne		L$109
	mov		word ptr -2aH[bp],1
	jmp		L$110
L$109:
	mov		word ptr -2aH[bp],0
L$110:
	push		word ptr -2aH[bp]
	mov		ax,offset DGROUP:L$130
	push		ax
	call		near ptr printf_
	add		sp,8
	mov		cx,word ptr -14H[bp]
	mov		bx,word ptr -12H[bp]
	mov		dx,word ptr -1cH[bp]
	mov		ax,word ptr -1aH[bp]
	cmp		bx,ax
	je		L$111
	jmp		near ptr L$112
L$111:
	cmp		cx,dx
	je		L$113
L$112:
	mov		word ptr -6[bp],0
L$113:
	cmp		word ptr -6[bp],0
	jne		L$114
	jmp		near ptr L$115
L$114:
	mov		word ptr -2eH[bp],offset DGROUP:L$131
	jmp		L$116
L$115:
	mov		word ptr -2eH[bp],offset DGROUP:L$132
L$116:
	push		word ptr -2eH[bp]
	mov		ax,offset DGROUP:L$133
	push		ax
	call		near ptr printf_
	add		sp,4
	cmp		word ptr -6[bp],0
	je		L$117
	jmp		near ptr L$118
L$117:
	jmp		L$119
L$118:
	mov		word ptr -2cH[bp],0
	jmp		L$120
L$119:
	mov		word ptr -2cH[bp],1
L$120:
	mov		ax,word ptr -2cH[bp]
	mov		word ptr -0cH[bp],ax
L$121:
	mov		ax,word ptr -0cH[bp]
L$122:
	mov		sp,bp
	pop		bp
	pop		di
	pop		si
	pop		cx
	pop		bx
	ret
L$123:
_TEXT		ENDS
CONST		SEGMENT	WORD PUBLIC USE16 'DATA'
L$124:
    DB	61H, 64H, 64H, 0
L$125:
    DB	43H, 41H, 53H, 45H, 20H, 6fH, 70H, 3dH
    DB	25H, 73H, 20H, 61H, 3dH, 25H, 64H, 20H
    DB	62H, 3dH, 25H, 64H, 20H, 72H, 61H, 77H
    DB	3dH, 25H, 30H, 34H, 58H, 20H, 63H, 66H
    DB	3dH, 25H, 75H, 20H, 6fH, 66H, 3dH, 25H
    DB	75H, 20H, 68H, 69H, 74H, 73H, 3dH, 25H
    DB	75H, 20H, 72H, 65H, 73H, 75H, 6cH, 74H
    DB	3dH, 25H, 6cH, 64H, 20H, 62H, 65H, 66H
    DB	6fH, 72H, 65H, 3dH, 25H, 30H, 34H, 58H
    DB	20H, 61H, 66H, 74H, 65H, 72H, 3dH, 25H
    DB	30H, 34H, 58H, 20H, 73H, 61H, 76H, 65H
    DB	64H, 3dH, 25H, 30H, 34H, 58H, 20H, 65H
    DB	6eH, 74H, 72H, 79H, 3dH, 25H, 30H, 34H
    DB	58H, 20H, 73H, 70H, 5fH, 62H, 65H, 66H
    DB	6fH, 72H, 65H, 3dH, 25H, 30H, 34H, 58H
    DB	20H, 73H, 70H, 5fH, 61H, 66H, 74H, 65H
    DB	72H, 3dH, 25H, 30H, 34H, 58H, 20H, 66H
    DB	72H, 61H, 6dH, 65H, 5fH, 73H, 70H, 3dH
    DB	25H, 30H, 34H, 58H, 20H, 63H, 73H, 3dH
    DB	25H, 30H, 34H, 58H, 20H, 69H, 70H, 3dH
    DB	25H, 30H, 34H, 58H, 20H, 69H, 73H, 72H
    DB	5fH, 61H, 78H, 3dH, 25H, 30H, 34H, 58H
    DB	0aH, 0
L$126:
    DB	73H, 75H, 62H, 0
L$127:
    DB	49H, 6eH, 76H, 61H, 6cH, 69H, 64H, 20H
    DB	69H, 6eH, 70H, 75H, 74H, 3aH, 20H, 6fH
    DB	76H, 65H, 72H, 66H, 6cH, 6fH, 77H, 20H
    DB	5bH, 61H, 64H, 64H, 7cH, 73H, 75H, 62H
    DB	20H, 61H, 20H, 62H, 5dH, 2cH, 20H, 6fH
    DB	70H, 65H, 72H, 61H, 6eH, 64H, 73H, 20H
    DB	2dH, 33H, 32H, 37H, 36H, 38H, 2eH, 2eH
    DB	33H, 32H, 37H, 36H, 37H, 2eH, 0
L$128:
    DB	54H, 68H, 69H, 73H, 20H, 65H, 78H, 70H
    DB	65H, 72H, 69H, 6dH, 65H, 6eH, 74H, 20H
    DB	72H, 65H, 71H, 75H, 69H, 72H, 65H, 73H
    DB	20H, 61H, 20H, 31H, 36H, 2dH, 62H, 69H
    DB	74H, 20H, 69H, 6eH, 74H, 20H, 61H, 6eH
    DB	64H, 20H, 33H, 32H, 2dH, 62H, 69H, 74H
    DB	20H, 6cH, 6fH, 6eH, 67H, 20H, 44H, 4fH
    DB	53H, 20H, 74H, 61H, 72H, 67H, 65H, 74H
    DB	2eH, 0
L$129:
    DB	56H, 45H, 43H, 54H, 4fH, 52H, 20H, 6fH
    DB	6cH, 64H, 3dH, 25H, 30H, 34H, 58H, 3aH
    DB	25H, 30H, 34H, 58H, 20H, 6eH, 65H, 77H
    DB	3dH, 25H, 30H, 34H, 58H, 3aH, 25H, 30H
    DB	34H, 58H, 20H, 61H, 63H, 74H, 69H, 76H
    DB	65H, 3dH, 25H, 75H, 0aH, 0
L$130:
    DB	52H, 45H, 53H, 54H, 4fH, 52H, 45H, 20H
    DB	6fH, 6bH, 3dH, 25H, 75H, 20H, 63H, 75H
    DB	72H, 72H, 65H, 6eH, 74H, 3dH, 25H, 30H
    DB	34H, 58H, 3aH, 25H, 30H, 34H, 58H, 0aH
    DB	0
L$131:
    DB	50H, 41H, 53H, 53H, 0
L$132:
    DB	46H, 41H, 49H, 4cH, 0
L$133:
    DB	53H, 54H, 41H, 54H, 55H, 53H, 3dH, 25H
    DB	73H, 0aH, 0

CONST		ENDS
CONST2		SEGMENT	WORD PUBLIC USE16 'DATA'
L$134:
    DB	0ffH, 7fH, 0, 80H, 0ffH, 0ffH, 7bH, 0
    DB	0, 80H, 0ffH, 7fH, 0ffH, 0ffH, 0, 0
L$135:
    DB	1, 0, 0ffH, 0ffH, 1, 0, 0c8H, 1
    DB	1, 0, 0ffH, 0ffH, 1, 0, 1, 0

CONST2		ENDS
_DATA		SEGMENT	WORD PUBLIC USE16 'DATA'
_DATA		ENDS
_BSS		SEGMENT	WORD PUBLIC USE16 'BSS'
    ORG 0
_sp_before    LABEL	BYTE
    ORG 2
_flags_after    LABEL	BYTE
    ORG 4
_sp_after    LABEL	BYTE
    ORG 6
_flags_before    LABEL	BYTE
    ORG 8
_result_high    LABEL	BYTE
    ORG 0aH
_result_low    LABEL	BYTE
    ORG 0cH
_operand_b    LABEL	BYTE
    ORG 0eH
_operand_a    LABEL	BYTE
    ORG 10H
_BSS		ENDS
		END
