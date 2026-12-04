; Independent DEBUG harness. Links the SAME isr.obj as the C demonstration.
; INTO is the only overflow-dependent control transfer: no JO/JNO substitute.
.8086
EXTRN overflow_isr_:FAR
EXTRN _ov_count:WORD
EXTRN _ov_saved_ip:WORD, _ov_saved_cs:WORD, _ov_saved_flags:WORD
EXTRN _ov_entry_flags:WORD, _ov_frame_sp:WORD, _ov_frame_ss:WORD

_DATA SEGMENT WORD PUBLIC 'DATA'
PUBLIC trace_data
trace_data LABEL WORD
old_vector      DD 0
new_vector      DD 0
restored_vector DD 0
case0_before_flags DW 0
case0_after_flags  DW 0
case0_before_sp    DW 0
case0_after_sp     DW 0
case0_count        DW 0
case1_before_flags DW 0
case1_after_flags  DW 0
case1_before_sp    DW 0
case1_after_sp     DW 0
case1_count        DW 0
message DB 'Overflow DEBUG harness complete; vector restored.',13,10,'$'
_DATA ENDS
DGROUP GROUP _DATA

_STACK SEGMENT PARA STACK 'STACK'
    DB 1024 DUP (?)
_STACK ENDS

HAR_CODE SEGMENT PARA PUBLIC 'CODE'
HARNESS GROUP HAR_CODE
ASSUME CS:HARNESS, DS:DGROUP
PUBLIC trace_start, before_install, installed, of0_into, of0_after
PUBLIC of1_into, of1_after, restored, trace_done
trace_start:
    MOV AX,DGROUP
    MOV DS,AX
    MOV AX,3504H
    INT 21H
    MOV WORD PTR old_vector,BX
    MOV WORD PTR old_vector+2,ES
before_install:
    PUSH DS
    MOV DX,OFFSET overflow_isr_
    MOV AX,SEG overflow_isr_
    MOV DS,AX
    MOV AX,2504H
    INT 21H
    POP DS
    MOV AX,3504H
    INT 21H
    MOV WORD PTR new_vector,BX
    MOV WORD PTR new_vector+2,ES
    MOV _ov_count,0
installed:
    MOV AX,0202H
    PUSH AX
    POPF
    MOV AX,0FFFFH
    ADD AX,1
    PUSHF
    POP case0_before_flags
    MOV case0_before_sp,SP
of0_into:
    INTO
of0_after:
    PUSHF
    POP case0_after_flags
    MOV case0_after_sp,SP
    MOV AX,_ov_count
    MOV case0_count,AX
    MOV AX,0202H
    PUSH AX
    POPF
    MOV AX,7FFFH
    ADD AX,1
    PUSHF
    POP case1_before_flags
    MOV case1_before_sp,SP
of1_into:
    INTO
of1_after:
    PUSHF
    POP case1_after_flags
    MOV case1_after_sp,SP
    MOV AX,_ov_count
    MOV case1_count,AX
    ; Restore INT 4 before printing or terminating (also under DEBUG G).
    PUSH DS
    MOV DX,WORD PTR old_vector
    MOV AX,WORD PTR old_vector+2
    MOV DS,AX
    MOV AX,2504H
    INT 21H
    POP DS
    MOV AX,3504H
    INT 21H
    MOV WORD PTR restored_vector,BX
    MOV WORD PTR restored_vector+2,ES
restored:
    MOV DX,OFFSET message
    MOV AH,9
    INT 21H
trace_done:
    MOV AX,4C00H
    INT 21H
HAR_CODE ENDS
END trace_start
