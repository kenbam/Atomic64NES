// Mappers 32 (Irem G-101) and 65 (Irem H3001)

scope MapperIrem: {
constant prg_bank(board_regs)
constant swap_mode(board_regs + 1)
constant reload(board_regs + 2)   // 16 bits, high byte first
constant count(board_regs + 4)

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
  andi a0, cpu_t1, 0b111
  srl a1, cpu_t1, 12
  andi a1, 7
  addi t0, a1, -3
  beqz t0, SetCHR1
  move a1, cpu_t0
  addi t0, 3
  beqz t0, WritePRG0
  addi t0, -1
  beqz t0, WriteMode
  addi t0, -1
  beqz t0, WritePRG
  lli a0, 2
  addi t0, -2
  beqz t0, WritePRG
  lli a0, 3
Nothing:
  jr ra
  nop

WritePRG0:
  ls_gp(sb cpu_t0, prg_bank)
  ls_gp(lbu t0, swap_mode)
  beqz t0, SetPRG8
  lli a0, 1
  lli a0, 3
WritePRG:
  j SetPRG8
  nop

WriteMode:
  ls_gp(lhu t0, mapper_number)
  addi t0, -65
  beqz t0, WriteH3001
  nop

// One game has the second nametable input wired differently: submapper 1 has one screen only
  ls_gp(lbu t0, nes_header + 8)
  ls_gp(lbu t1, flags7)
  andi t1, 0b1100
  xori t1, 0b1000
  srl t0, 4
  xori t0, 1
  or t0, t1
  andi a0, cpu_t0, 1
  bnez t0,+
  addi sp, 8
  lli a0, 2
+
  sw ra, -8 (sp)
  jal SetMirroring
  nop
  srl t0, cpu_t0, 1
  andi t0, 1
  ls_gp(sb t0, swap_mode)

// The last bank but one is at $C000, or at $8000 in the other mode
  ls_gp(lbu a1, prgrom_page_count)
  sll a1, 1
  addi a1, -2
  bnez t0,+
  lli a0, 1
  lli a0, 3
+
  jal SetPRG8
  nop
  ls_gp(lbu a1, prg_bank)
  ls_gp(lbu t0, swap_mode)
  bnez t0,+
  lli a0, 3
  lli a0, 1
+
  lw ra, -8 (sp)
  j SetPRG8
  addi sp, -8

WriteH3001:
  jump_table(a0, t0, registers)
registers:
  dw Nothing, WriteMirroring, Nothing, WriteEnable, WriteReload, WriteHigh, WriteLow, Nothing

WriteMirroring:
  srl a0, cpu_t0, 7
  j SetMirroring
  nop

WriteHigh:
  jr ra
  ls_gp(sb cpu_t0, reload + 0)
WriteLow:
  jr ra
  ls_gp(sb cpu_t0, reload + 1)

WriteReload:
  irq_clear(intMapper, t0, t1)
  ls_gp(lhu t0, reload)
  ls_gp(sh t0, count)
  ld t1, task_times + mapper_irq_task * 8 (r0)
  bgez t1, start
  nop
  jr ra
  nop

WriteEnable:
  irq_clear(intMapper, t0, t1)
  addi sp, 8
  sw ra, -8 (sp)
  jal CycleIrqLeft
  nop
  lw ra, -8 (sp)
  addi sp, -8
  beqz v1,+
  andi t0, cpu_t0, 0x80
  ls_gp(sh v1, count)
+
  beqz t0, StopCycleIrq
  nop
start:
  ls_gp(lhu a0, count)
  ls_gp(sh r0, count)
  bnez a0, StartCycleIrq
  nop
  j StopCycleIrq
  nop

include "lib/banks.asm"
include "lib/cycle_irq.asm"
}
