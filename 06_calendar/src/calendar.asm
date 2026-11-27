; 8086 DOS MZ EXE; explicitly separate I/O and calculation code segments.
.8086
STACKSEG segment para stack 'STACK'
    dw 256 dup (?)
STACKSEG ends
DATASEG segment para public 'DATA'
include caldata.inc
DATASEG ends
MAINCODE segment para public 'CODE'
assume cs:MAINCODE, ds:DATASEG, ss:STACKSEG
start:
    jmp far ptr initialize
main_entry:
    call read_year_month
    mov ax, input_year
    call far ptr compute_calendar
    call render_calendar
    mov ax, 4c00h
    int 21h
include io.inc
MAINCODE ends
CALCCODE segment para public 'CODE'
assume cs:CALCCODE, ds:DATASEG, ss:STACKSEG
initialize:
    mov ax, DATASEG
    mov ds, ax
    jmp far ptr main_entry
include calc.inc
CALCCODE ends
MAINFRAME group MAINCODE
CALCFRAME group CALCCODE
end start
