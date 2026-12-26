// Mapper 73: Konami VRC3, with a 16-bit counter that goes up

scope MapperVRC3: {
constant control(board_regs)
constant latch(board_regs + 2)

Init:
  addi sp, 8
  sw ra, -8 (sp)
  jal InitCycleIrq
  nop
  jal InitBanks
  nop
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

Write:
  srl a1, cpu_t1, 12
  andi a1, 7
  jump_table(a1, t0, groups)

groups:
  dw WriteLatch, WriteLatch, WriteLatch, WriteLatch, WriteControl, Acknowledge, Nothing, WritePRG

Nothing:
  jr ra
  nop

WritePRG:
  andi a1, cpu_t0, 0b1111
  j SetPRG16
  lli a0, 1

// a1: which 4 bits
WriteLatch:
  sll t1, a1, 2
  lli t2, 0xf
  sllv t2, t1
  nor t2, r0
  ls_gp(lhu t0, latch)
  and t0, t2
  andi t3, cpu_t0, 0xf
  sllv t3, t1
  or t0, t3
  jr ra
  ls_gp(sh t0, latch)

WriteControl:
  irq_clear(intMapper, t0, t1)
  ls_gp(sb cpu_t0, control)
  andi t0, cpu_t0, 0b010
  beqz t0, StopCycleIrq
  nop
Start:
  ls_gp(lhu t0, latch)
  ls_gp(lbu t1, control)
  andi t1, 0b100      // only the low 8 bits count
  beqz t1,+
  lui a0, 1
  andi t0, 0xff
  lli a0, 0x100
+
  j StartCycleIrq
  subu a0, t0

Acknowledge:
  irq_clear(intMapper, t0, t1)
  ls_gp(lbu t0, control)
  andi t0, 1
  bnez t0, Start
  nop
  j StopCycleIrq
  nop

include "lib/banks.asm"
include "lib/cycle_irq.asm"
}
