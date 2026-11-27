; 与trace_main.asm同名PUBLIC段合并；虽跨文件，仍可使用NEAR CALL。
.8086
public linked_near
TRACECODE segment para public 'CODE'
assume cs:TRACECODE
linked_near proc near
    nop
    ret
linked_near endp
TRACECODE ends
end
