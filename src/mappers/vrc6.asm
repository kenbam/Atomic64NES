// Mappers 24, 26: Konami VRC6. 26 has the two lowest address lines the other way round.

scope MapperVRC6: {
Init:
  addi sp, 8
  sw ra, -8 (sp)
  jal InitVrcIrq
  nop
  jal InitBanks
  nop
  load_overlay_from_rom(extra_sound, vrc6)
  jal SoundVRC6.InitSound
  nop
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

Write:
  andi a0, cpu_t1, 0b11
  ls_gp(lhu t0, mapper_number)
  addi t0, -26
  bnez t0,+
  srl t1, a0, 1
  andi t2, a0, 1
  sll t2, 1
  or a0, t1, t2
+
  srl a1, cpu_t1, 12
  andi a1, 7
  jump_table(a1, t0, groups)

groups:
  dw WritePRG16, Sound, Sound, WriteMode, WritePRG8, WriteCHRLow, WriteCHRHigh, WriteIrq

WriteMode:
  addi t0, a0, -3
  bnez t0, Sound
  nop
  srl a0, cpu_t0, 2
  j SetMirroring
  andi a0, 0b11

// $9000-$B002
Sound:
  srl t0, cpu_t1, 12
  andi t0, 7
  addi t0, -1
  sll t0, 2
  addu a0, t0
  j SoundVRC6.LogSound
  move a1, cpu_t0

Nothing:
  jr ra
  nop

WritePRG16:
  andi a1, cpu_t0, 0b1111
  j SetPRG16
  lli a0, 1

WritePRG8:
  andi a1, cpu_t0, 0b1'1111
  j SetPRG8
  lli a0, 3

WriteCHRHigh:
  addi a0, 4
WriteCHRLow:
  j SetCHR1
  move a1, cpu_t0

WriteIrq:
  jump_table(a0, t0, irq_registers)
irq_registers:
  dw WriteLatch, WriteVrcIrqControl, AcknowledgeVrcIrq, Nothing

WriteLatch:
  jr ra
  ls_gp(sb cpu_t0, vrc_irq_latch)

include "lib/banks.asm"
include "lib/vrc_irq.asm"
}
