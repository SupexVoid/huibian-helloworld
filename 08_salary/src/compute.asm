.8086
DATA SEGMENT PARA PUBLIC 'DATA'
EXTRN years:BYTE, revenues:DWORD, staff:WORD
DATA ENDS
TABLE SEGMENT PARA PUBLIC 'TABLE'
EXTRN table_records:BYTE
TABLE ENDS
TABLEFRAME GROUP TABLE
_TEXT SEGMENT WORD PUBLIC 'CODE'
ASSUME CS:_TEXT, DS:DATA, ES:TABLEFRAME
PUBLIC build_table
; No arguments. Copy all 21 records and calculate the WORD floor quotient.
; Preserves every general register and both data segment registers.
build_table PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI
    PUSH BP
    PUSH DS
    PUSH ES
    MOV AX,SEG years
    MOV DS,AX
    MOV AX,SEG table_records
    MOV ES,AX
    XOR SI,SI                       ; source DWORD index: 0,4,...,80
    XOR BX,BX                       ; source WORD index: 0,2,...,40
    MOV DI,OFFSET table_records      ; destination: 0,10h,...,140h
    MOV CX,21
next_record:
    MOV AX,WORD PTR years[SI]
    MOV ES:[DI],AX
    MOV AX,WORD PTR years[SI+2]
    MOV ES:[DI+2],AX
    MOV AX,WORD PTR revenues[SI]
    MOV DX,WORD PTR revenues[SI+2]
    MOV ES:[DI+5],AX
    MOV ES:[DI+7],DX
    MOV BP,staff[BX]
    MOV ES:[DI+0AH],BP
    ; Every source divisor is positive, and DX < BP for every source row.
    ; Thus DX:AX / BP fits AX; unsigned DIV yields the required floor.
    DIV BP
    MOV ES:[DI+0DH],AX
    ADD SI,4
    ADD BX,2
    ADD DI,16
    LOOP next_record
    POP ES
    POP DS
    POP BP
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
build_table ENDP
_TEXT ENDS
END
