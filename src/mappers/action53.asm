// Mapper 28 (Action 53): collections of games that fit simpler boards

scope MapperAction53: {
constant selected(board_regs)
constant chr_bank(board_regs + 1)
constant inner_bank(board_regs + 2)
constant mode(board_regs + 3)
constant outer_bank(board_regs + 4)

Init:
  addi sp, 8
  sw ra, -8 (sp)
  jal InitBanks
  nop
// 32K of CHR RAM
  lli t0, 0x7fff
  ls_gp(sw t0, chrrom_mask)

  la_gp(t0, Select)
  lli t1, 0
  lli t2, 0x10
-
  sw t0, cpu_write_map + 0x50 * 4 (t1)
  addi t2, -1
  bnez t2,-
  addi t1, 4

  lli t0, 0xff
  ls_gp(sb t0, outer_bank)
  ls_gp(lbu t0, flags6)
  andi t0, 1
  xori t0, 0b11
  jal Update
  ls_gp(sb t0, mode)
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

Select:
  jr ra
  ls_gp(sb cpu_t0, selected)

Write:
  ls_gp(lbu t0, selected)
  andi t1, t0, 0x80
  bnez t1, outer
  andi t0, 1
// Bit 4 of the two inner registers selects the nametable while there is only one
  ls_gp(lbu t2, mode)
  andi t1, t2, 0b10
  bnez t1,+
  srl t1, cpu_t0, 4
  andi t1, 1
  andi t2, 0b1111'1100
  or t2, t1
  ls_gp(sb t2, mode)
+
  bnez t0,+
  nop
  j Update
  ls_gp(sb cpu_t0, chr_bank)
+
  j Update
  ls_gp(sb cpu_t0, inner_bank)
outer:
  bnez t0,+
  nop
  j Update
  ls_gp(sb cpu_t0, mode)
+
  ls_gp(sb cpu_t0, outer_bank)

Update:
  addi sp, 8
  sw ra, -8 (sp)

  ls_gp(lbu a0, mode)
  andi a0, 0b11
  la_gp(t0, mirroring)
  addu t0, a0
  jal SetMirroring
  lbu a0, 0 (t0)

  ls_gp(lbu a1, chr_bank)
  jal SetCHR8
  andi a1, 0b11

  jal SetWindow
  lli a3, 0
  jal SetWindow
  lli a3, 1

  lw ra, -8 (sp)
  jr ra
  addi sp, -8

// In the order of the mode bits, for SetMirroring
mirroring:
  db 2, 3, 0, 1

// a3: 0 for $8000, 1 for $C000
SetWindow:
  ls_gp(lbu t0, mode)
  ls_gp(lbu a1, outer_bank)
  ls_gp(lbu t1, inner_bank)
  sll a1, 1
  srl t2, t0, 4
  andi t2, 0b11
  lli t3, 0b10
  sllv t3, t2
  addi t3, -1               // bits that come from the inner bank

  andi t2, t0, 0b1000
  bnez t2,+
  srl t2, t0, 2
// 32K
  sll t1, 1
  j combine
  or t1, a3
+
// One half is fixed: $8000 with 0, $C000 with 1
  andi t2, 1
  bne t2, a3, combine
  nop
  j window_done
  or a1, a3
combine:
  and t1, t3
  nor t3, t3, r0
  and a1, t3
  or a1, t1
window_done:
  sll a0, a3, 1
  j SetPRG16
  addi a0, 1

include "lib/banks.asm"
}
