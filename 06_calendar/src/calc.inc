; Input: AX=year, DS:input_month=month (validated by caller).
; Output: AX=weekday of day 1 (Sunday=0), CX=days in month.
; DS results: first_weekday, month_days, leap_year. BX/DX/SI/DI/BP saved.
compute_calendar proc far
    push bx
    push dx
    push si
    push di
    push bp
    mov bp, ax
    mov leap_year, 0
    xor dx, dx
    mov bx, 400
    div bx
    or dx, dx
    jz short cc_leap
    mov ax, bp
    xor dx, dx
    mov bx, 100
    div bx
    or dx, dx
    jz short cc_length
    mov ax, bp
    and ax, 3
    jnz short cc_length
cc_leap:
    mov leap_year, 1
cc_length:
    mov si, input_month
    dec si
    xor cx, cx
    mov cl, month_lengths[si]
    cmp si, 1
    jne short cc_store_length
    add cx, leap_year
cc_store_length:
    mov month_days, cx
    ; Sakamoto: Jan/Feb are treated as part of the previous year.
    cmp input_month, 3
    jae short cc_adjusted
    dec bp
cc_adjusted:
    mov di, bp
    mov ax, bp
    xor dx, dx
    mov bx, 4
    div bx
    add di, ax
    mov ax, bp
    xor dx, dx
    mov bx, 100
    div bx
    sub di, ax
    mov ax, bp
    xor dx, dx
    mov bx, 400
    div bx
    add di, ax
    xor ax, ax
    mov al, weekday_offsets[si]
    add ax, di
    inc ax
    xor dx, dx
    mov bx, 7
    div bx
    mov ax, dx
    mov first_weekday, ax
    pop bp
    pop di
    pop si
    pop dx
    pop bx
    retf
compute_calendar endp
