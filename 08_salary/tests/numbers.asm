; Test-only entry for decimal conversion boundary values.
.8086
EXTRN print_u32:NEAR
STACKSEG SEGMENT PARA STACK 'STACK'
    DW 128 DUP (?)
STACKSEG ENDS
_TEXT SEGMENT WORD PUBLIC 'CODE'
ASSUME CS:_TEXT
numbers_start:
    XOR DX,DX
    XOR AX,AX
    CALL line
    XOR DX,DX
    MOV AX,0FFFFH
    CALL line
    MOV DX,1
    XOR AX,AX
    CALL line
    MOV DX,005AH
    MOV AX,9768H                     ; 005A:9768 = 5937000
    CALL line
    MOV DX,0FFFFH
    MOV AX,0FFFFH
    CALL line
    MOV AX,4C00H
    INT 21H
line PROC NEAR
    MOV CX,12
    CALL print_u32
    MOV DL,13
    MOV AH,02H
    INT 21H
    MOV DL,10
    MOV AH,02H
    INT 21H
    RET
line ENDP
_TEXT ENDS
END numbers_start
