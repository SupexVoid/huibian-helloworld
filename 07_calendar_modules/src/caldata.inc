; Declarations only: all runtime data belong to DATASEG / DS.
input_year       dw 0
input_month      dw 0
first_weekday    dw 0
month_days       dw 0
leap_year        dw 0
render_day       dw 0
render_column    dw 0
input_byte       db 0
skip_lf          db 0
prompt_year      db 'Year (1900-2099): $'
prompt_month     db 'Month (1-12): $'
error_year       db 'Invalid input: enter year 1900..2099.',13,10,'$'
error_month      db 'Invalid input: enter month 1..12.',13,10,'$'
week_header      db 'Su Mo Tu We Th Fr Sa',13,10,'$'
month_lengths    db 31,28,31,30,31,30,31,31,30,31,30,31
weekday_offsets  db 0,3,2,5,0,3,5,1,4,6,2,4
month_names      dw offset name_jan,offset name_feb,offset name_mar
                 dw offset name_apr,offset name_may,offset name_jun
                 dw offset name_jul,offset name_aug,offset name_sep
                 dw offset name_oct,offset name_nov,offset name_dec
name_jan db 'January$'
name_feb db 'February$'
name_mar db 'March$'
name_apr db 'April$'
name_may db 'May$'
name_jun db 'June$'
name_jul db 'July$'
name_aug db 'August$'
name_sep db 'September$'
name_oct db 'October$'
name_nov db 'November$'
name_dec db 'December$'
