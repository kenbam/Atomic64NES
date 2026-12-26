// Mappers 67 (Sunsoft-3) and 68 (Sunsoft-4)

scope MapperSunsoft: {
constant count(board_regs)        // 16 bits, high byte first
constant count_low(board_regs + 2)
constant name_banks(board_regs + 4)
constant mode(board_regs + 6)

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
  addi t0, a1, -4
  bltz t0, WriteCHR
  addi t0, -3
  beqz t0, WritePRG
  ls_gp(lhu t1, mapper_number)
  addi t1, -68
  beqz t1, Write68
  addi t0, 1
  beqz t0, WriteMode
  addi t0, 1
  beqz t0, WriteIrqControl
  nop

// The high byte of the counter comes first
  ls_gp(lbu t0, count_low)
  xori t1, t0, 1
  ls_gp(sb t1, count_low)
  la_gp(t1, count)
  addu t1, t0
  jr ra
  sb cpu_t0, 0 (t1)

WriteIrqControl:
  irq_clear(intMapper, t0, t1)
  ls_gp(sb r0, count_low)
// It keeps its value while it is off
  addi sp, 8
  sw ra, -8 (sp)
  jal CycleIrqLeft
  nop
  lw ra, -8 (sp)
  addi sp, -8
  beqz v1,+
  addi v1, -1
  ls_gp(sh v1, count)
+
  andi t0, cpu_t0, 0x10
  beqz t0, StopCycleIrq
  ls_gp(lhu a0, count)
  j StartCycleIrq
  addi a0, 1

WriteMode:
  j SetMirroring
  andi a0, cpu_t0, 0b11

WritePRG:
  andi a1, cpu_t0, 0b1111
  j SetPRG16
  lli a0, 1

WriteCHR:
  sll a0, a1, 1
  j SetCHR2
  move a1, cpu_t0

// 68 can take its nametables from the CHR ROM
Write68:
  beqz t0,+
  la_gp(t1, name_banks - 4)
  addu t1, a1
  ori t0, cpu_t0, 0x80
  j MapNames
  sb t0, 0 (t1)
+
  ls_gp(sb cpu_t0, mode)
MapNames:
  ls_gp(lbu t0, mode)
  andi t1, t0, 0x10
  beqz t1, SetMirroring
  andi a0, t0, 0b11

  ls_gp(lbu t1, name_banks + 0)
  ls_gp(lbu t2, name_banks + 1)
  ls_gp(lw t3, chrrom_mask)
  ls_gp(lw t4, chrrom_start)
  sll t1, 10
  sll t2, 10
  and t1, t3
  and t2, t3
  addu t1, t4
  addu t2, t4
  move t0, a0
  move a0, t1
  beqz t0, VerticalMirroring
  move a1, t2
  addi t0, -1
  beqz t0, HorizontalMirroring
  addi t0, -1
  beqz t0, SingleScreenMirroring
  nop
  j SingleScreenMirroring
  move a0, t2

include "lib/banks.asm"
include "lib/cycle_irq.asm"
}
