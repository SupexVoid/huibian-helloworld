; 宏在汇编时展开，不产生CALL返回地址。
INIT_DATA MACRO symbol
    mov ax,seg symbol
    mov ds,ax
ENDM

SAVE_SCRATCH MACRO
    push ax
    push bx
    push cx
    push dx
    push si
    push di
ENDM

RESTORE_SCRATCH MACRO
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
ENDM
