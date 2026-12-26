// Mapper 85: Konami VRC7. The sound channels are missing.

scope MapperVRC7: {
Init:
  addi sp, 8
  sw ra, -8 (sp)
  jal InitVrcIrq
  nop
  jal InitBanks
  nop
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

// The second register of each group is at $x010 or $x008
Write:
  andi t0, cpu_t1, 0x18
  sltu t0, r0, t0
  srl a1, cpu_t1, 12
  andi a1, 7
  sll a1, 1
  or a1, t0
  jump_table(a1, t0, registers)

registers:
  dw WritePRG, WritePRG, WritePRG, Sound, WriteCHR, WriteCHR, WriteCHR, WriteCHR
  dw WriteCHR, WriteCHR, WriteCHR, WriteCHR, WriteMode, WriteLatch, WriteVrcIrqControl, AcknowledgeVrcIrq

WritePRG:
  addi a0, a1, 1
  j SetPRG8
  andi a1, cpu_t0, 0b11'1111

WriteCHR:
  addi a0, a1, -4
  j SetCHR1
  move a1, cpu_t0

WriteMode:
  j SetMirroring
  andi a0, cpu_t0, 0b11

WriteLatch:
  jr ra
  ls_gp(sb cpu_t0, vrc_irq_latch)

Sound:
  jr ra
  nop

include "lib/banks.asm"
include "lib/vrc_irq.asm"
}
