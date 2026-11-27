; 同段NEAR、跨文件同段NEAR、跨段FAR以及短/近/远JMP的独立观察程序。
.8086
extrn linked_near:near,remote_far:far,remote_jump:far
public trace_start,main_exit

TRACESTACK segment para stack 'STACK'
    db 256 dup(0)
TRACESTACK ends
TRACEDATA segment para public 'DATA'
    message db 'Call and jump trace complete.',13,10,'$'
TRACEDATA ends

TRACECODE segment para public 'CODE'
assume cs:TRACECODE,ds:TRACEDATA,ss:TRACESTACK
trace_start:
    mov ax,TRACEDATA
    mov ds,ax
    call local_near
    call linked_near
    call remote_far
    jmp short short_target
    nop
short_target:
    cmp ax,ax
    ; 8086条件跳转只有rel8，反向短跳+近JMP越过大于127字节的距离。
    jne short condition_false
    jmp near ptr long_target
condition_false:
    mov ax,4c01h
    int 21h
    db 160 dup(90h)
long_target:
    jmp far ptr remote_jump
main_exit:
    mov dx,offset message
    mov ah,09h
    int 21h
    mov ax,4c00h
    int 21h
local_near proc near
    nop
    ret
local_near endp
TRACECODE ends
TRACELOCAL group TRACECODE
end trace_start
