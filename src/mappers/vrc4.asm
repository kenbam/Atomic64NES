// Mappers 21, 22, 23, 25: Konami VRC2 and VRC4
//
// The boards connect different address lines to the two register select inputs. Each mapper number
// stands for two ways of doing it, both are accepted.

scope MapperVRC4: {
constant select_0(board_regs + 16)
constant select_1(board_regs + 17)
constant swap_mode(board_regs + 18)
constant prg_bank(board_regs + 19)
constant half_chr(board_regs + 20)

Init:
  addi sp, 8
  sw ra, -8 (sp)

  ls_gp(lhu t0, mapper_number)
  lli t2, 0x42
  lli t3, 0x84
  addi t1, t0, -21
  beqz t1, selected
  addi t1, t0, -22
  lli t2, 0x02
  beqz t1, selected
  lli t3, 0x01
  addi t1, t0, -23
  lli t2, 0x05
  beqz t1, selected
  lli t3, 0x0a
  lli t2, 0x0a
  lli t3, 0x05
selected:
  ls_gp(sb t2, select_0)
  ls_gp(sb t3, select_1)
  addi t0, -22
  sltiu t0, 1
  ls_gp(sb t0, half_chr)

  jal InitVrcIrq
  nop
  jal InitBanks
  nop
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

Write:
  andi t0, cpu_t1, 0xff
  ls_gp(lbu t1, select_0)
  ls_gp(lbu t2, select_1)
  and t1, t0
  and t2, t0
  sltu t1, r0, t1
  sltu t2, r0, t2
  sll t2, 1
  or a0, t1, t2       // register, 0-3
  srl a1, cpu_t1, 12
  andi a1, 7          // group, 0 for $8000
  jump_table(a1, t0, groups)

groups:
  dw WritePRG0, WriteMode, WritePRG1, WriteCHR, WriteCHR, WriteCHR, WriteCHR, WriteIrq

WritePRG0:
  ls_gp(sb cpu_t0, prg_bank)
MapPRG0:
  ls_gp(lbu a1, prg_bank)
  andi a1, 0b1'1111
  ls_gp(lbu t0, swap_mode)
  lli a0, 1
  beqz t0, SetPRG8
  nop
  j SetPRG8
  lli a0, 3

WritePRG1:
  andi a1, cpu_t0, 0b1'1111
  j SetPRG8
  lli a0, 2

WriteMode:
  andi t0, a0, 0b10
  bnez t0, WriteSwap
  lli t0, 0xff
// A VRC2 has only one bit here, and a game for it writes this value
  beq cpu_t0, t0,+
  andi a0, cpu_t0, 0b11
  j SetMirroring
  nop
+
  jr ra
  nop

WriteSwap:
// A VRC2 has the mirroring here too
  ls_gp(lbu t0, half_chr)
  bnez t0, swap_done
  srl t0, cpu_t0, 1
  andi t0, 1
  ls_gp(lbu t1, swap_mode)
  beq t0, t1, swap_done
  ls_gp(sb t0, swap_mode)
// The last bank but one takes the other place
  addi sp, 8
  sw ra, -8 (sp)
  ls_gp(lbu a1, prgrom_page_count)
  sll a1, 1
  addi a1, -2
  bnez t0,+
  lli a0, 1
  lli a0, 3
+
  jal SetPRG8
  nop
  lw ra, -8 (sp)
  j MapPRG0
  addi sp, -8
swap_done:
  jr ra
  nop

WriteCHR:
// a1: 3-6, each group has two banks with two halves each
  addi a1, -3
  sll a1, 1
  srl t0, a0, 1
  addu a1, t0         // page of the PPU
  sll t0, a1, 1
  la_gp(t1, board_regs)
  addu t1, t0
  lhu t2, 0 (t1)
  andi t3, a0, 1
  beqz t3,+
  nop
  andi t2, 0x0f
  andi t0, cpu_t0, 0x1f
  sll t0, 4
  j chr_changed
  or t2, t0
+
  andi t2, 0x1f0
  andi t0, cpu_t0, 0x0f
  or t2, t0
chr_changed:
  sh t2, 0 (t1)
  move a0, a1
  ls_gp(lbu t0, half_chr)
  j SetCHR1
  srlv a1, t2, t0

WriteIrq:
  jump_table(a0, t0, irq_registers)

irq_registers:
  dw WriteLatchLow, WriteLatchHigh, WriteVrcIrqControl, AcknowledgeVrcIrq

WriteLatchLow:
  ls_gp(lbu t0, vrc_irq_latch)
  andi t0, 0xf0
  andi t1, cpu_t0, 0x0f
  or t0, t1
  jr ra
  ls_gp(sb t0, vrc_irq_latch)

WriteLatchHigh:
  ls_gp(lbu t0, vrc_irq_latch)
  andi t0, 0x0f
  sll t1, cpu_t0, 4
  or t0, t1
  jr ra
  ls_gp(sb t0, vrc_irq_latch)

include "lib/banks.asm"
include "lib/vrc_irq.asm"
}
