// Mapper 112: Asder

scope MapperAsder: {
constant regs(board_regs)         // 8 bytes
constant index(board_regs + 8)
constant outer(board_regs + 9)

Init:
  j InitBanks
  nop

Write:
  srl t0, cpu_t1, 13
  andi t0, 0b11
  andi t1, cpu_t1, 1
  bnez t1, Nothing
  addi t0, -1
  bltz t0, WriteIndex
  andi t1, cpu_t0, 0b111
  beqz t0, WriteBank
  addi t0, -1
  bnez t0, SetMirroring
  andi a0, cpu_t0, 1
  j UpdateCHR
  ls_gp(sb cpu_t0, outer)
WriteIndex:
  jr ra
  ls_gp(sb t1, index)
Nothing:
  jr ra
  nop

WriteBank:
  ls_gp(lbu t0, index)
  la_gp(t1, regs)
  addu t1, t0
  sb cpu_t0, 0 (t1)
  addi t1, t0, -2
  bgez t1, UpdateCHR
  addi a0, t0, 1
  j SetPRG8
  move a1, cpu_t0

UpdateCHR:
  addi sp, 8
  sw ra, -8 (sp)
  ls_gp(lbu a1, regs + 2)
  srl a1, 1
  jal SetCHR2
  lli a0, 0
  ls_gp(lbu a1, regs + 3)
  srl a1, 1
  jal SetCHR2
  lli a0, 2
  lli t4, 4
-
  la_gp(t1, regs)
  addu t1, t4
  lbu a1, 0 (t1)
  ls_gp(lbu t0, outer)
  srlv t0, t0, t4
  andi t0, 1
  sll t0, 8
  or a1, t0
  jal SetCHR1
  move a0, t4
  addi t4, 1
  addi t0, t4, -8
  bnez t0,-
  nop
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

include "lib/banks.asm"
}
