// Mapper 75: Konami VRC1

scope MapperVRC1: {
constant chr_low(board_regs)
constant mode(board_regs + 2)

Init:
  j InitBanks
  nop

Write:
  srl a1, cpu_t1, 12
  andi a1, 7
  jump_table(a1, t0, groups)

groups:
  dw WritePRG0, WriteMode, WritePRG1, Nothing, WritePRG2, Nothing, WriteCHR0, WriteCHR1

Nothing:
  jr ra
  nop

WritePRG0:
  andi a1, cpu_t0, 0b1111
  j SetPRG8
  lli a0, 1
WritePRG1:
  andi a1, cpu_t0, 0b1111
  j SetPRG8
  lli a0, 2
WritePRG2:
  andi a1, cpu_t0, 0b1111
  j SetPRG8
  lli a0, 3

WriteCHR0:
  j MapCHR0
  ls_gp(sb cpu_t0, chr_low + 0)
WriteCHR1:
  j MapCHR1
  ls_gp(sb cpu_t0, chr_low + 1)

WriteMode:
  addi sp, 8
  sw ra, -8 (sp)
  jal MapCHR0
  ls_gp(sb cpu_t0, mode)
  jal MapCHR1
  nop
  lw ra, -8 (sp)
  addi sp, -8
  j SetMirroring
  andi a0, cpu_t0, 1

MapCHR1:
  ls_gp(lbu a1, chr_low + 1)
  ls_gp(lbu t0, mode)
  andi a1, 0b1111
  andi t0, 0b100
  sll t0, 2
  or a1, t0
  j SetCHR4
  lli a0, 4
MapCHR0:
  ls_gp(lbu a1, chr_low + 0)
  ls_gp(lbu t0, mode)
  andi a1, 0b1111
  andi t0, 0b010
  sll t0, 3
  or a1, t0
  j SetCHR4
  lli a0, 0

include "lib/banks.asm"
}
