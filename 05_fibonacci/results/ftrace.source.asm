; Auto-extracted FibPair, n=3, no input/output calls during recursion.
.8086
.MODEL small
.STACK 1000h
.DATA
fib_a DW 6 DUP(0)
fib_b DW 6 DUP(0)
.CODE
start:
    mov ax,@data
    mov ds,ax
    mov bx,3
    call FibPair
    mov ax,4c00h
    int 21h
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
END start
