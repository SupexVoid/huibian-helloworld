.8086
EXTRN build_table:NEAR, display_table:NEAR
STACKSEG SEGMENT PARA STACK 'STACK'
    DW 128 DUP (?)
STACKSEG ENDS
_TEXT SEGMENT WORD PUBLIC 'CODE'
ASSUME CS:_TEXT, SS:STACKSEG
PUBLIC start
start:
    ; DOS initializes SS:SP from the EXE header.
    CALL build_table
    CALL display_table
    MOV AX,4C00H
    INT 21H
_TEXT ENDS
END start
