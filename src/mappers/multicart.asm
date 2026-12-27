// Cartridges with many games: mappers 58, 225 to 228 and 255
//
// All but 226 take the bank numbers from the address of a write.

scope MapperMulticart: {
constant regs(board_regs)

Init:
  addi sp, 8
  sw ra, -8 (sp)
  jal InitBanks
  nop
  lli cpu_t0, 0
  jal Write
  lli cpu_t1, 0x8000
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

// {to} = {bits} bits of cpu_t1 from {first} on
macro field(evaluate to, evaluate first, evaluate bits) {
  srl {to}, cpu_t1, {first}
  andi {to}, (1 << {bits}) - 1
}

Write:
  addi sp, 8
  sw ra, -8 (sp)
  ls_gp(lhu t0, mapper_number)
  addi t1, t0, -58
  beqz t1, Write58
  addi t1, t0, -226
  beqz t1, Write226
  addi t1, t0, -227
  beqz t1, Write227
  addi t1, t0, -228
  beqz t1, Write228
  nop

// 225 and 255
  field(t4, 6, 6)
  field(a1, 0, 6)
  field(t0, 14, 1)
  sll t0, 6
  or t4, t0
  jal SetCHR8
  or a1, t0
  field(a3, 12, 1)
  field(a0, 13, 1)
  j ModeAndMirroring
  nop

Write58:
  field(a1, 3, 3)
  jal SetCHR8
  field(t4, 0, 3)
  field(a3, 6, 1)
  field(a0, 7, 1)
  j ModeAndMirroring
  nop

Write226:
  andi t0, cpu_t1, 1
  la_gp(t1, regs)
  addu t1, t0
  sb cpu_t0, 0 (t1)
  ls_gp(lbu t0, regs + 0)
  ls_gp(lbu t1, regs + 1)
  andi t4, t0, 0b1'1111
  andi t2, t0, 0x80
  srl t2, 2
  or t4, t2
  andi t2, t1, 1
  sll t2, 6
  or t4, t2
  srl a3, t0, 5
  andi a3, 1
  srl a0, t0, 6
  andi a0, 1
  j ModeAndMirroring
  xori a0, 1

Write228:
  field(a1, 0, 4)
  sll a1, 2
  andi t0, cpu_t0, 0b11
  jal SetCHR8
  or a1, t0
  field(t4, 6, 7)
// The third of the four chips is not there, and the fourth follows the second
  addi t0, t4, -0x60
  bltz t0,+
  nop
  addi t4, -0x20
+
  field(a3, 5, 1)
  field(a0, 13, 1)

// a0: mirroring, a3: 1 for the 16K bank t4 twice, 0 for the 32K around it
ModeAndMirroring:
  jal SetMirroring
  nop
  move a1, t4
  bnez a3,+
  move t0, a1
  srl a1, 1
  lw ra, -8 (sp)
  j SetPRG32
  addi sp, -8
+
  j set_both
  move a3, t4

Write227:
  field(a0, 1, 1)
  jal SetMirroring
  nop
  field(t4, 2, 5)
  field(t0, 8, 1)
  sll t0, 5
  or t4, t0                 // bank at $8000
  field(t1, 7, 1)
  field(t2, 0, 1)
  field(t3, 9, 1)
  beqz t1,+
  nop
  beqz t2, set_both
  move a3, t4
  srl t4, 1
  sll t4, 1
  j set_both
  addi a3, t4, 1
+
// Inside of a game the bank at $C000 stays: the first or the last one of 128K
  andi a3, t4, 0b11'1000
  beqz t3,+
  nop
  ori a3, 0b111
+
  beqz t2, set_both
  nop
  andi t4, 0b11'1110

// t4: 16K bank at $8000, a3: at $C000
set_both:
  move a1, t4
  jal SetPRG16
  lli a0, 1
  move a1, a3
  lw ra, -8 (sp)
  addi sp, -8
  j SetPRG16
  lli a0, 3

include "lib/banks.asm"
}
