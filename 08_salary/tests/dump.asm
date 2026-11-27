; Test-only EXE entry: executes the production computation and dumps TABLE.
.8086
EXTRN build_table:NEAR
TABLE SEGMENT PARA PUBLIC 'TABLE'
EXTRN table_records:BYTE
TABLE ENDS
TABLEFRAME GROUP TABLE
TESTDATA SEGMENT PARA PUBLIC 'DATA'
filename DB 'TABLE.BIN',0
TESTDATA ENDS
STACKSEG SEGMENT PARA STACK 'STACK'
    DW 128 DUP (?)
STACKSEG ENDS
_TEXT SEGMENT WORD PUBLIC 'CODE'
ASSUME CS:_TEXT
dump_start:
    CALL build_table
    MOV AX,SEG filename
    MOV DS,AX
    MOV DX,OFFSET filename
    XOR CX,CX
    MOV AH,3CH
    INT 21H
    JC failed
    MOV BX,AX
    MOV AX,SEG table_records
    MOV DS,AX
    MOV DX,OFFSET table_records
    MOV CX,336
    MOV AH,40H
    INT 21H
    JC close_failed
    CMP AX,336
    JNE close_failed
    MOV AH,3EH
    INT 21H
    JC failed
    MOV AX,4C00H
    INT 21H
close_failed:
    MOV AH,3EH
    INT 21H
failed:
    MOV AX,4C01H
    INT 21H
_TEXT ENDS
END dump_start
