; AX decimal output; preserves AX/BX/CX/DX.
print_uint proc near
    push ax
    push bx
    push cx
    push dx
    xor cx, cx
    mov bx, 10
pu_divide:
    xor dx, dx
    div bx
    push dx
    inc cx
    or ax, ax
    jnz short pu_divide
pu_digit:
    pop dx
    add dl, '0'
    call put_char
    loop pu_digit
    pop dx
    pop cx
    pop bx
    pop ax
    ret
print_uint endp

put_char proc near
    push ax
    push dx
    mov ah, 02h
    int 21h
    pop dx
    pop ax
    ret
put_char endp

print_string proc near
    push ax
    mov ah, 09h
    int 21h
    pop ax
    ret
print_string endp

new_line proc near
    pushf
    push dx
    mov dl, 13
    call put_char
    mov dl, 10
    call put_char
    pop dx
    popf
    ret
new_line endp

; Strict 1..4 decimal digits, no signs/spaces. Drains invalid lines.
; Handles CRLF and LF; stdin EOF exits successfully without reprompt loops.
; Result AX and CF=0; CF=1 for malformed line. BX/CX/DX/SI/DI saved.
read_number proc near
    push bx
    push cx
    push dx
    push si
    push di
    xor si, si
    xor di, di
    xor cx, cx
rn_next:
    push cx
    xor bx, bx
    mov dx, offset input_byte
    mov cx, 1
    mov ah, 3fh
    int 21h
    pop cx
    jc short rn_eof
    or ax, ax
    jnz short rn_have_byte
rn_eof:
    mov ax, 4c00h
    int 21h
rn_have_byte:
    mov al, input_byte
    cmp skip_lf, 0
    je short rn_classify
    mov skip_lf, 0
    cmp al, 10
    je short rn_next
rn_classify:
    cmp al, 13
    jne short rn_not_cr
    mov skip_lf, 1
    jmp short rn_end
rn_not_cr:
    cmp al, 10
    je short rn_end
    inc cx
    cmp cx, 4
    ja short rn_invalid_char
    cmp al, '0'
    jb short rn_invalid_char
    cmp al, '9'
    ja short rn_invalid_char
    sub al, '0'
    xor ah, ah
    mov bx, ax
    mov ax, si
    mov dx, 10
    mul dx
    add ax, bx
    mov si, ax
    jmp short rn_next
rn_invalid_char:
    mov di, 1
    ; Saturate length so arbitrarily long lines cannot wrap the count.
    mov cx, 5
    jmp short rn_next
rn_end:
    or cx, cx
    jz short rn_bad
    or di, di
    jnz short rn_bad
    mov ax, si
    clc
    jmp short rn_return
rn_bad:
    stc
rn_return:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    ret
read_number endp

read_year_month proc near
ry_retry:
    mov dx, offset prompt_year
    call print_string
    call read_number
    call new_line
    ; 8086 Jcc has rel8 only. Invert the condition over a NEAR JMP.
    jnc short ry_range
    jmp near ptr ry_invalid
ry_range:
    cmp ax, 1900
    jb short ry_invalid
    cmp ax, 2099
    ja short ry_invalid
    mov input_year, ax
    jmp short rm_retry
ry_invalid:
    mov dx, offset error_year
    call print_string
    jmp near ptr ry_retry
rm_retry:
    mov dx, offset prompt_month
    call print_string
    call read_number
    call new_line
    jnc short rm_range
    jmp near ptr rm_invalid
rm_range:
    cmp ax, 1
    jb short rm_invalid
    cmp ax, 12
    ja short rm_invalid
    mov input_month, ax
    ret
rm_invalid:
    mov dx, offset error_month
    call print_string
    jmp near ptr rm_retry
read_year_month endp

; Stack parameter: PUSH day; CALL print_day; callee removes 2 bytes.
print_day proc near
    push bp
    mov bp, sp
    push ax
    push dx
    mov ax, [bp+4]
    cmp ax, 10
    jae short pd_digits
    mov dl, ' '
    call put_char
pd_digits:
    call print_uint
    pop dx
    pop ax
    pop bp
    ret 2
print_day endp

render_calendar proc near
    mov ax, input_year
    call print_uint
    mov dl, ' '
    call put_char
    mov bx, input_month
    dec bx
    shl bx, 1
    mov dx, month_names[bx]
    call print_string
    call new_line
    mov dx, offset week_header
    call print_string
    mov cx, first_weekday
    mov render_column, cx
    jcxz short rc_begin_days
rc_padding:
    mov dl, ' '
    call put_char
    call put_char
    call put_char
    loop rc_padding
rc_begin_days:
    mov render_day, 1
rc_day:
    push render_day
    call print_day
    inc render_column
    mov ax, render_day
    cmp ax, month_days
    je short rc_final_newline
    cmp render_column, 7
    jne short rc_space
    call new_line
    mov render_column, 0
    jmp short rc_next
rc_space:
    mov dl, ' '
    call put_char
rc_next:
    inc render_day
    jmp short rc_day
rc_final_newline:
    call new_line
    ret
render_calendar endp
