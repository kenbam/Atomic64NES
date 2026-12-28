// Boards with an MMC3 and a second register that selects a part of the ROM: mappers 37, 45, 47, 115, 189 and 224
//
// PRG bank = bank & outer_prg_and | outer_prg_or | window & outer_prg_slot, in 8K
// CHR bank = bank & outer_chr_and | outer_chr_or, in 1K

constant outer_prg_and(board_regs)
constant outer_prg_or(board_regs + 1)
constant outer_prg_slot(board_regs + 2)
constant outer_chr_and(board_regs + 3)
constant outer_chr_or(board_regs + 4) // 16 bits
constant outer_ram_control(board_regs + 6)
constant outer_regs(board_regs + 8)   // four bytes for 45
constant outer_index(board_regs + 12)

// The register is behind cartridge RAM, which has to be on
WriteOuter:
  ls_gp(lhu t0, mapper_number)
  addi t1, t0, -37
  beqz t1,+
  addi t1, t0, -47
  bnez t1, SetOuter
  nop
+
  ls_gp(lbu t0, outer_ram_control)
  srl t0, 6
  addi t0, -2
  bnez t0, outer_nothing
  nop

SetOuter:
  addi sp, 8
  sw ra, -8 (sp)
  catch_up_tiles()
  ls_gp(lhu t0, mapper_number)
  addi t1, t0, -37
  beqz t1, Outer37
  addi t1, t0, -45
  beqz t1, Outer45
  addi t1, t0, -47
  beqz t1, Outer47
  addi t1, t0, -115
  beqz t1, Outer115
  addi t1, t0, -224
  beqz t1, Outer224
  nop

// 189: 32K banks, either half of the value
  srl t0, cpu_t0, 4
  or t0, cpu_t0
  andi t0, 0b111
  sll t0, 2
  ls_gp(sb t0, outer_prg_or)
  ls_gp(sb r0, outer_prg_and)
  lli t0, 0b11
  j UpdateOuter
  ls_gp(sb t0, outer_prg_slot)

// Three games: 64K, 64K and 128K
Outer37:
  andi t0, cpu_t0, 0b111
OuterTable:
  move t4, t0
  la_gp(t1, outer37_banks)
  sll t0, 1
  addu t1, t0
  lbu t2, 0 (t1)
  lbu t3, 1 (t1)
  ls_gp(sb t2, outer_prg_and)
  ls_gp(sb t3, outer_prg_or)
  andi t0, t4, 0b100
  sll t0, 7 - 2
  ls_gp(sh t0, outer_chr_or)
  lli t0, 0x7f
  j UpdateOuter
  ls_gp(sb t0, outer_chr_and)
outer37_banks:
  db 7, 0,  7, 0,  7, 0,  7, 8,  0xf, 0x10,  0xf, 0x10,  0xf, 0x10,  7, 0x18
  db 0xf, 0                 // the first game of 47
align(4)

Outer47:
  andi t0, cpu_t0, 1
  beqz t0, OuterTable
  lli t0, 8
  j OuterTable
  lli t0, 4

// $5000: the upper bit for PRG
Outer224:
  andi t0, cpu_t0, 0b100
  sll t0, 6 - 2
  ls_gp(sb t0, outer_prg_or)
  lli t0, 0x3f
  j UpdateOuter
  ls_gp(sb t0, outer_prg_and)

// Four registers one after the other at the same place. The last one can lock them.
Outer45:
  ls_gp(lbu t0, outer_regs + 3)
  andi t0, 0b100'0000
  bnez t0, outer_done
  ls_gp(lbu t0, outer_index)
  la_gp(t1, outer_regs)
  addu t1, t0
  addi t0, 1
  sb cpu_t0, 0 (t1)
  andi t0, 0b11
  ls_gp(sb t0, outer_index)
  ls_gp(lbu t0, outer_regs + 2)
  andi t1, t0, 0b1111
  lli t2, 0xf
  subu t2, t1
  lli t3, 0xff
  srlv t3, t3, t2
  ls_gp(sb t3, outer_chr_and)
  andi t0, 0b1111'0000
  sll t0, 4
  ls_gp(lbu t1, outer_regs + 0)
  or t0, t1
  ls_gp(sh t0, outer_chr_or)
  ls_gp(lbu t0, outer_regs + 3)
  andi t0, 0b11'1111
  xori t0, 0b11'1111
  ls_gp(sb t0, outer_prg_and)
  ls_gp(lbu t0, outer_regs + 1)
  j UpdateOuter
  ls_gp(sb t0, outer_prg_or)

// $6000 can take the PRG ROM away from the MMC3, $6001 is the upper bit for CHR
Outer115:
  andi t0, cpu_t1, 1
  beqz t0,+
  andi t0, cpu_t0, 1
  sll t0, 8
  j UpdateOuter
  ls_gp(sh t0, outer_chr_or)
+
  andi t0, cpu_t0, 0x80
  bnez t0,+
  daddi t0, r0, -1
  ls_gp(sb t0, outer_prg_and)
  ls_gp(sb r0, outer_prg_or)
  j UpdateOuter
  ls_gp(sb r0, outer_prg_slot)
+
  ls_gp(sb r0, outer_prg_and)
  andi t0, cpu_t0, 0b1111
  sll t0, 1
  andi t1, cpu_t0, 0b10'0000
  beqz t1,+
  lli t2, 0b01              // 16K twice
  lli t2, 0b11              // 32K
  andi t0, 0b1'1100
+
  ls_gp(sb t0, outer_prg_or)
  ls_gp(sb t2, outer_prg_slot)

UpdateOuter:
evaluate rep_i(0)
while {rep_i} < 6 {
  ls_gp(lw t0, mmc3_bank_vectors + {rep_i} * 4)
  jalr t0
  ls_gp(lbu cpu_t0, mmc3_bank_data + {rep_i})
evaluate rep_i({rep_i} + 1)
}
  ls_gp(lw t0, mmc3_bank_vectors + 6 * 4)
  jalr t0
  ls_gp(lbu cpu_t0, mmc3_bank_data + 6)
  jal MMC3Bank7
  ls_gp(lbu cpu_t0, mmc3_bank_data + 7)

// The two fixed ones
  ls_gp(lbu t0, mmc3_bank_select)
  andi t0, 0b0100'0000
  bnez t0,+
  lli a0, 0
  lli a0, 2
+
  jal MMC3SetPRGBank
  lli cpu_t0, 0xfe
  lli a0, 3
  jal MMC3SetPRGBank
  lli cpu_t0, 0xff
outer_done:
  lw ra, -8 (sp)
  jr ra
  addi sp, -8
outer_nothing:
  jr ra
  nop
