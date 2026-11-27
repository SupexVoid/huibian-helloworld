; 实验七：四个独立目标模块链接，跨段过程均声明为FAR。
.8086
include macros.inc
include externs.inc
extrn read_date:far,compute_calendar:far,show_month:far

CALSTACK segment para stack 'STACK'
    db 2048 dup(0)
CALSTACK ends

CALMAIN segment para public 'CODE'
assume cs:CALMAIN,ds:DATASEG,ss:CALSTACK
start:
    INIT_DATA input_year
    call read_date
    mov ax,input_year
    call compute_calendar
    call show_month
    mov ax,4c00h
    int 21h
CALMAIN ends
MAINFRAME group CALMAIN
end start
