; 不同代码段需要FAR CALL/RETF；跨段JMP也修改CS:IP但不压返回地址。
.8086
extrn main_exit:far
public remote_far,remote_jump
TRACEFAR segment para public 'CODE'
assume cs:TRACEFAR
remote_far proc far
    nop
    retf
remote_far endp
remote_jump label far
    jmp far ptr main_exit
TRACEFAR ends
TRACEOTHER group TRACEFAR
end
