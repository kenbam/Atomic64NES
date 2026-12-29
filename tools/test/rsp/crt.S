        .set noreorder
        .section .start, "ax"
        .globl _start
_start: mtc0 $0, $12
        la $29, 0x803ff000
        la $28, _gp
        la $8, _bss
        la $9, _end
1:      sw $0, 0($8)
        addiu $8, $8, 4
        sltu $10, $8, $9
        bnez $10, 1b
        nop
        j main
        nop
