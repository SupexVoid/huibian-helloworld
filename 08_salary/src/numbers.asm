.8086
_TEXT SEGMENT WORD PUBLIC 'CODE'
ASSUME CS:_TEXT
PUBLIC print_u32
; DX:AX = unsigned 32-bit number; CX = minimum output field width.
; All general registers are preserved. Output goes to DOS standard output.
; Each division by ten consists of two safe 32/16 DIV operations:
;   high / 10 -> high quotient, remainder; (remainder:low) / 10 -> low quotient.
print_u32 PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI
    PUSH BP
    MOV BP,CX
    XOR DI,DI
    MOV BX,10
convert_digit:
    MOV SI,AX
    MOV AX,DX
    XOR DX,DX
    DIV BX
    XCHG AX,SI
    DIV BX
    PUSH DX
    INC DI
    MOV DX,SI
    OR SI,AX
    JNZ convert_digit
    MOV CX,BP
    SUB CX,DI
    JBE digits_ready
padding:
    MOV DL,' '
    MOV AH,02H
    INT 21H
    LOOP padding
digits_ready:
    MOV CX,DI
emit_digit:
    POP DX
    ADD DL,'0'
    MOV AH,02H
    INT 21H
    LOOP emit_digit
    POP BP
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
print_u32 ENDP
_TEXT ENDS
END
