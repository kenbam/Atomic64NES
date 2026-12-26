// Mapper 18: Jaleco SS88006

scope Mapper18: {
constant reload(board_regs)       // 16 bits
constant count(board_regs + 2)    // while it does not run
constant control(board_regs + 4)
constant banks(board_regs + 8)    // 3 for PRG, one unused, 8 for CHR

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

// Banks are written in two halves of 4 bits, at $x000/$x001 and $x002/$x003
Write:
  andi a0, cpu_t1, 0b11
  srl a1, cpu_t1, 12
  andi a1, 7
  addi t0, a1, -6
  beqz t0, WriteReload
  addi t0, -1
  beqz t0, WriteControls
  sll t1, a1, 1
  srl t0, a0, 1
  addu a2, t0, t1           // which bank
  addi t0, a2, -3
  beqz t0, Nothing          // RAM protection
  la_gp(t0, banks)
  addu t0, a2
  lbu a1, 0 (t0)
  andi t1, a0, 1
  bnez t1,+
  andi t2, cpu_t0, 0b1111
  andi a1, 0xf0
  j changed
  or a1, t2
+
  andi a1, 0x0f
  sll t2, 4
  or a1, t2
changed:
  sb a1, 0 (t0)
  addi a0, a2, -4
  bgez a0, SetCHR1
  nop
  j SetPRG8
  addi a0, a2, 1

Nothing:
  jr ra
  nop

WriteReload:
  sll t1, a0, 2
  lli t2, 0xf
  sllv t2, t1
  nor t2, r0
  ls_gp(lhu t0, reload)
  and t0, t2
  andi t3, cpu_t0, 0xf
  sllv t3, t1
  or t0, t3
  jr ra
  ls_gp(sh t0, reload)

WriteControls:
  jump_table(a0, t0, controls)
controls:
  dw WriteStart, WriteEnable, WriteMode, Nothing

WriteMode:
  la_gp(t1, mirroring)
  andi t0, cpu_t0, 0b11
  addu t0, t1
  j SetMirroring
  lbu a0, 0 (t0)
mirroring:
  db 1, 0, 2, 3

WriteStart:
  irq_clear(intMapper, t0, t1)
  ls_gp(lhu t2, reload)
  j Restart
  ls_gp(sh t2, count)

WriteEnable:
  irq_clear(intMapper, t0, t1)
  addi sp, 8
  sw ra, -8 (sp)
  jal CycleIrqLeft
  nop
  beqz v1,+
  lw ra, -8 (sp)
  ls_gp(sh v1, count)
+
  addi sp, -8
  ls_gp(sb cpu_t0, control)

// Only the low 4, 8 or 12 bits count when the control bit for that is set
Restart:
  ls_gp(lbu t0, control)
  andi t1, t0, 1
  beqz t1, StopCycleIrq
  lli t1, 0xf
  andi t2, t0, 0b1000
  bnez t2,+
  andi t2, t0, 0b0100
  bnez t2,+
  lli t1, 0xff
  andi t2, t0, 0b0010
  bnez t2,+
  lli t1, 0xfff
  lli t1, 0xffff
+
  ls_gp(lhu a0, count)
  and a0, t1
  bnez a0, StartCycleIrq
  nop
  j StartCycleIrq
  addi a0, t1, 1

include "lib/banks.asm"
include "lib/cycle_irq.asm"
}
