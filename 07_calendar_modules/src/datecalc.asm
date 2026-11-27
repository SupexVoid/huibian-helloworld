include externs.inc
public compute_calendar
CALCCODE segment para public 'CODE'
assume cs:CALCCODE,ds:DATASEG
include calc.inc
CALCCODE ends
CALCFRAME group CALCCODE
end
