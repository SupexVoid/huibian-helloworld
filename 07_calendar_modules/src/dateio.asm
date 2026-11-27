include externs.inc
include macros.inc
public read_date,show_month
CALIO segment para public 'CODE'
assume cs:CALIO,ds:DATASEG
read_date proc far
    SAVE_SCRATCH
    call read_year_month
    RESTORE_SCRATCH
    retf
read_date endp
show_month proc far
    SAVE_SCRATCH
    call render_calendar
    RESTORE_SCRATCH
    retf
show_month endp
include io.inc
CALIO ends
IOFRAME group CALIO
end
