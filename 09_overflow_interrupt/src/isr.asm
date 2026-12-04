; INT 4 service routine shared by the C program and the DEBUG harness.
; CPU entry frame: SS:SP = IP, CS, FLAGS. Never call DOS from this handler.
.8086
_DATA segment word public 'DATA'
public _ov_count,_ov_saved_ip,_ov_saved_cs,_ov_saved_flags
public _ov_entry_flags,_ov_frame_sp,_ov_saved_ax,_ov_frame_ss
_ov_count       dw 0
_ov_saved_ip    dw 0
_ov_saved_cs    dw 0
_ov_saved_flags dw 0
_ov_entry_flags dw 0
_ov_frame_sp    dw 0
_ov_saved_ax    dw 0
_ov_frame_ss    dw 0
_DATA ends
DGROUP group _DATA

_TEXT segment word public 'CODE'
assume cs:_TEXT,ds:DGROUP
public overflow_isr_
overflow_isr_ proc far
    push bp
    mov bp,sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push ds
    push es
    mov ax,seg _ov_count
    mov ds,ax
    ; PUSH/MOV have not changed arithmetic flags: record entry IF/TF first.
    pushf
    pop ax
    mov _ov_entry_flags,ax
    mov ax,ss:[bp+2]
    mov _ov_saved_ip,ax
    mov ax,ss:[bp+4]
    mov _ov_saved_cs,ax
    mov ax,ss:[bp+6]
    mov _ov_saved_flags,ax
    lea ax,[bp+2]
    mov _ov_frame_sp,ax
    mov ax,ss
    mov _ov_frame_ss,ax
    mov ax,ss:[bp-2]
    mov _ov_saved_ax,ax
    inc _ov_count
    pop es
    pop ds
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    iret
overflow_isr_ endp
_TEXT ends
end
