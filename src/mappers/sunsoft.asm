// Mappers 67 (Sunsoft-3) and 68 (Sunsoft-4)

scope MapperSunsoft: {
constant count(board_regs)        // 16 bits, high byte first
constant count_low(board_regs + 2)
constant name_banks(board_regs + 4)
constant mode(board_regs + 6)
constant prg(board_regs + 7)

// Nantettatte!! Baseball: what comes after 128K is a small cartridge in the big one. A write to
// $6000-$7FFF opens it for this many CPU cycles, and the game checks that it closes again.
constant small_open_cycles(107520)

Init:
  addi sp, 8
  sw ra, -8 (sp)
  jal InitCycleIrq
  nop
  jal InitBanks
  nop
  ls_gp(lbu t0, prgrom_page_count)
  sltiu t0, t0, 8 + 1
  bnez t0,+
  lli a0, 3
  jal SetPRG16
  lli a1, 7

  la_gp(t0, OpenSmall)
  lli t2, 0
  lli t3, 0x20
-
  sw t0, cpu_write_map + 0x60 * 4 (t2)
  addi t3, -1
  bnez t3,-
  addi t2, 4
+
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
  ls_gp(sb cpu_t0, prg)
MapPRG:
  ls_gp(lbu t1, prg)
  ls_gp(lbu t0, prgrom_page_count)
  andi a1, t1, 0b1111
  sltiu t0, t0, 8 + 1
  bnez t0,+
  andi t1, 0b1000   // set for the big cartridge
  bnez t1,+
  andi a1, 0b0111
  ld t0, task_times + mapper_irq_task * 8 (r0)
  bltz t0,+
  lli a1, 7
  lli a1, 8
+
  j SetPRG16
  lli a0, 1

OpenSmall:
  addi sp, 8
  sw ra, -8 (sp)
  la a0, small_open_cycles * cpu_div
  la_gp(a1, CloseSmall)
  jal Scheduler.ScheduleTaskFromNow
  lli a2, mapper_irq_task
  lw ra, -8 (sp)
  j MapPRG
  addi sp, -8

CloseSmall:
  daddi t0, r0, -1 // never
  sd t0, task_times + mapper_irq_task * 8 (r0)
  jal MapPRG
  nop
  j Scheduler.FinishTask
  nop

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
