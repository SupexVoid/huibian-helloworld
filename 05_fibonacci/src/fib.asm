; 8086 / DOS small model. Base-10000 limbs, least significant first.
; F(0)=0, F(1)=1. FibPair is a real, linear-time recursive procedure.
.8086
.MODEL small
.STACK 1000h
.DATA
    prompt DB 'Enter n (1..100): $'
    invalid DB 13,10,'Invalid input. Enter an integer from 1 to 100.',13,10,'$'
    prefix DB 13,10,'F($'
    equals DB ') = $'
    newline DB 13,10,'$'
    input DB 80,0,81 DUP(0)
    number DW 0
    fib_a DW 6 DUP(0)
    fib_b DW 6 DUP(0)
    digits DB 4 DUP(0)
.CODE
main PROC
    mov ax,@data
    mov ds,ax
read_again:
    mov dx,OFFSET prompt
    mov ah,09h
    int 21h
    mov BYTE PTR input+1,0
    mov dx,OFFSET input
    mov ah,0ah
    int 21h
    xor cx,cx
    mov cl,input+1
    cmp cx,1
    jb bad_input
    cmp cx,3
    ja bad_input
    mov si,OFFSET input+2
    xor bx,bx
parse_digit:
    mov al,[si]
    cmp al,'0'
    jb bad_input
    cmp al,'9'
    ja bad_input
    sub al,'0'
    xor ah,ah
    push ax
    mov ax,bx
    mov dx,10
    mul dx
    mov bx,ax
    pop ax
    add bx,ax
    inc si
    loop parse_digit
    cmp bx,1
    jb bad_input
    cmp bx,100
    ja bad_input
    mov number,bx
    call FibPair
    mov dx,OFFSET prefix
    mov ah,09h
    int 21h
    mov ax,number
    call PrintWord
    mov dx,OFFSET equals
    mov ah,09h
    int 21h
    call PrintBig
    mov dx,OFFSET newline
    mov ah,09h
    int 21h
    mov ax,4c00h
    int 21h
bad_input:
    mov dx,OFFSET invalid
    mov ah,09h
    int 21h
    jmp read_again
main ENDP

; Input: BX=n (0..100), DS=data segment. Output: fib_a=F(n), fib_b=F(n+1).
; Preserves AX,BX,CX,DX,SI,DI; flags unspecified. Near CALL/RET.
; Per invocation: 6 saved words + return IP = 14 bytes, no local arrays.
FibPair PROC NEAR
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    or bx,bx
    jnz pair_recurse
    xor ax,ax
    xor si,si
    mov cx,6
pair_zero:
    mov fib_a[si],ax
    mov fib_b[si],ax
    add si,2
    loop pair_zero
    mov fib_b,1
    jmp pair_done
pair_recurse:
    dec bx
    call FibPair
    ; On unwind (A,B)=(F(k),F(k+1)) -> (B,A+B).
    xor si,si
    xor dx,dx
    mov cx,6
pair_add:
    mov ax,fib_a[si]
    mov di,fib_b[si]
    add ax,di
    add ax,dx
    xor dx,dx
    cmp ax,10000
    jb pair_store
    sub ax,10000
    mov dx,1
pair_store:
    mov fib_a[si],di
    mov fib_b[si],ax
    add si,2
    loop pair_add
pair_done:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
FibPair ENDP

; AX unsigned value, print without leading zeroes; all registers preserved.
PrintWord PROC NEAR
    push ax
    push bx
    push cx
    push dx
    xor cx,cx
    mov bx,10
word_divide:
    xor dx,dx
    div bx
    push dx
    inc cx
    or ax,ax
    jnz word_divide
word_emit:
    pop dx
    add dl,'0'
    mov ah,02h
    int 21h
    loop word_emit
    pop dx
    pop cx
    pop bx
    pop ax
    ret
PrintWord ENDP

; AX limb 0..9999, print exactly four digits; all registers preserved.
PrintFour PROC NEAR
    push ax
    push bx
    push cx
    push dx
    push si
    mov bx,10
    mov cx,4
    mov si,OFFSET digits+3
four_divide:
    xor dx,dx
    div bx
    add dl,'0'
    mov [si],dl
    dec si
    loop four_divide
    mov si,OFFSET digits
    mov cx,4
four_emit:
    mov dl,[si]
    mov ah,02h
    int 21h
    inc si
    loop four_emit
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
PrintFour ENDP

PrintBig PROC NEAR
    push ax
    push si
    mov si,10
big_find:
    cmp WORD PTR fib_a[si],0
    jne big_first
    or si,si
    jz big_first
    sub si,2
    jmp big_find
big_first:
    mov ax,fib_a[si]
    call PrintWord
big_rest:
    sub si,2
    js big_done
    mov ax,fib_a[si]
    call PrintFour
    jmp big_rest
big_done:
    pop si
    pop ax
    ret
PrintBig ENDP
END main
