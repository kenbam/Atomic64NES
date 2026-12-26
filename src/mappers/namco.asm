// Mappers 76, 88, 95, 154, 206 (Namco 108, an ancestor of the MMC3 without modes and interrupts)
// and 210 (Namco 175 and 340)

scope MapperNamco: {
constant select(board_regs)
constant name_bits(board_regs + 2)

Init:
  addi sp, 8
  sw ra, -8 (sp)
  jal InitBanks
  nop
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

Write:
  ls_gp(lhu a3, mapper_number)
  addi t0, a3, -210
  beqz t0, Write210
  addi t0, a3, -154
  bnez t0,+
  srl a0, cpu_t0, 6
  andi a0, 1
  addi sp, 8
  sw ra, -8 (sp)
  jal SetMirroring
  addi a0, 2
  lw ra, -8 (sp)
  addi sp, -8
+
  andi t0, cpu_t1, 0x6000
  bnez t0, Nothing
  andi t0, cpu_t1, 1
  bnez t0, WriteBank
  andi t0, cpu_t0, 0b111
  jr ra
  ls_gp(sb t0, select)

Nothing:
  jr ra
  nop

WriteBank:
  ls_gp(lbu a0, select)
  andi a1, cpu_t0, 0b11'1111
  addi t0, a0, -6
  bgez t0, SetPRG8
  addi a0, t0, 1

  addi t1, a3, -76
  beqz t1, Write76
  addi a0, t0, 6
  addi t0, a0, -2
  bgez t0,+
  addi t1, a3, -95
  beqz t1, Write95
  srl a1, 1
WriteTwo:
  j SetCHR2
  sll a0, 1
+
// 88 and 154 have the second 64K at $1000
  addi t1, a3, -88
  beqz t1, upper_half
  addi t1, a3, -154
  beqz t1, upper_half
  nop
  j SetCHR1
  addi a0, 2
upper_half:
  ori a1, 0x40
  j SetCHR1
  addi a0, 2

// 76: four banks of 2K
Write76:
  addi a0, -2
  bltz a0, Nothing
  nop
  j SetCHR2
  sll a0, 1

// 95: a bit of the two banks at $0000 selects the nametable
Write95:
  la_gp(t0, name_bits)
  addu t0, a0
  srl t1, cpu_t0, 5
  andi t1, 1
  sb t1, 0 (t0)
  addi sp, 8
  sw ra, -8 (sp)
  jal WriteTwo
  nop
  ls_gp(lbu t0, name_bits + 0)
  ls_gp(lbu t1, name_bits + 1)
  sll t0, 10
  sll t1, 10
  la_gp(a0, ppu_ram)
  addu a2, a0, t1
  addu a0, t0
  move a1, a0
  move a3, a2
  lw ra, -8 (sp)
  j FourScreenMirroring
  addi sp, -8

// Registers every $800
Write210:
  srl a0, cpu_t1, 11
  andi a0, 0b1111
  addi t0, a0, -8
  bltz t0, SetCHR1
  move a1, cpu_t0
  addi t0, -4
  bltz t0, Nothing
  addi a0, t0, 1
  addi t0, a0, -4
  beqz t0, Nothing
  addi t0, a0, -1
  bnez t0, SetPRG8
  andi a1, cpu_t0, 0b11'1111

// Submapper 1, the Namco 175, has fixed mirroring
  ls_gp(lbu t0, flags7)
  andi t0, 0b1100
  xori t0, 0b1000
  ls_gp(lbu t1, nes_header + 8)
  srl t1, 4
  xori t1, 1
  or t0, t1
  beqz t0, SetPRG8
  nop
  addi sp, 8
  sw ra, -8 (sp)
  srl t0, cpu_t0, 6
  la_gp(t1, mirroring_340)
  addu t1, t0
  jal SetMirroring
  lbu a0, 0 (t1)
  lw ra, -8 (sp)
  addi sp, -8
  andi a1, cpu_t0, 0b11'1111
  j SetPRG8
  lli a0, 1
mirroring_340:
  db 2, 0, 1, 3

include "lib/banks.asm"
}
