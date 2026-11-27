.8086
EXTRN print_u32:NEAR
TABLE SEGMENT PARA PUBLIC 'TABLE'
EXTRN table_records:BYTE
TABLE ENDS
TABLEFRAME GROUP TABLE
PRINTDATA SEGMENT PARA PUBLIC 'DATA'
heading DB 'Year   Revenue   Staff  Per capita',13,10
heading_len EQU $-heading
PRINTDATA ENDS
_TEXT SEGMENT WORD PUBLIC 'CODE'
ASSUME CS:_TEXT, DS:TABLEFRAME
PUBLIC display_table
; No arguments. Reads the binary TABLE without converting its fields in place.
display_table PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH BP
    PUSH DS
    MOV AX,SEG heading
    MOV DS,AX
    MOV DX,OFFSET heading
    MOV CX,heading_len
    MOV BX,1
    MOV AH,40H
    INT 21H
    MOV AX,SEG table_records
    MOV DS,AX
    MOV SI,OFFSET table_records
    MOV BP,21
next_line:
    MOV DX,SI
    MOV CX,4
    MOV BX,1
    MOV AH,40H
    INT 21H
    MOV AX,WORD PTR [SI+5]
    MOV DX,WORD PTR [SI+7]
    MOV CX,10
    CALL print_u32
    MOV AX,WORD PTR [SI+0AH]
    XOR DX,DX
    MOV CX,8
    CALL print_u32
    MOV AX,WORD PTR [SI+0DH]
    XOR DX,DX
    MOV CX,12
    CALL print_u32
    MOV DL,13
    MOV AH,02H
    INT 21H
    MOV DL,10
    MOV AH,02H
    INT 21H
    ADD SI,16
    DEC BP
    JNZ next_line
    POP DS
    POP BP
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
display_table ENDP
_TEXT ENDS
END
