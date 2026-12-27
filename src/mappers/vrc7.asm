// Mapper 85: Konami VRC7

scope MapperVRC7: {
Init:
  addi sp, 8
  sw ra, -8 (sp)
  jal InitVrcIrq
  nop
  jal InitBanks
  nop
  load_overlay_from_rom(extra_sound, vrc7)
  jal SoundVRC7.InitSound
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
  addi sp, 8
  sw ra, -8 (sp)
  andi a1, cpu_t0, 0x40     // stops the sound and clears its registers
  jal SoundVRC7.LogSound
  lli a0, SoundVRC7.reset_register
  lw ra, -8 (sp)
  addi sp, -8
  j SetMirroring
  andi a0, cpu_t0, 0b11

WriteLatch:
  jr ra
  ls_gp(sb cpu_t0, vrc_irq_latch)

// $9010: number of the register, $9030: its value
Sound:
  andi t0, cpu_t1, 0x20
  bnez t0,+
  ls_gp(lbu a0, board_regs + 7)
  andi t0, cpu_t0, 0x3f
  jr ra
  ls_gp(sb t0, board_regs + 7)
+
  j SoundVRC7.LogSound
  move a1, cpu_t0

include "lib/banks.asm"
include "lib/vrc_irq.asm"
}
