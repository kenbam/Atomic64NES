// Boards of Sachen, Joy Van and TXC with their own chips: mappers 36, 132, 136 to 139, 141, 147,
// 150, 172, 173 and 243
//
// The registers are between $4100 and $7FFF, which leaves no room for cartridge RAM.

scope MapperSachen: {
constant regs(board_regs)         // 8 bytes, for the boards with an index register
constant index(board_regs + 8)
constant accumulator(board_regs + 9)
constant inverter(board_regs + 10)
constant staging(board_regs + 11)
constant output(board_regs + 12)
constant increase(board_regs + 13)
constant invert(board_regs + 14)
constant low_mask(board_regs + 15)
constant chr_bank(board_regs + 16)
constant update(board_regs + 20)
constant shift(board_regs + 24)
constant low_bits(board_regs + 25) // three bytes

Init:
  addi sp, 8
  sw ra, -8 (sp)
  jal InitBanks
  nop
  jal SetPRG32
  lli a1, 0

  ls_gp(lhu t0, mapper_number)
  la_gp(t1, boards - 12)
-
  addi t1, 12
  lbu t2, 0 (t1)
  bne t2, t0,-
  lw t3, 4 (t1)
  ls_gp(sw t3, update)
  lw t4, 0 (t1)
  andi t2, t4, 0xffff
  srl t2, 8
  ls_gp(sb t2, low_mask)
  ls_gp(sb t4, shift)
  lbu t2, 8 (t1)
  ls_gp(sb t2, low_bits + 0)
  lbu t2, 9 (t1)
  ls_gp(sb t2, low_bits + 1)
  lbu t2, 10 (t1)
  ls_gp(sb t2, low_bits + 2)

  lbu t2, 1 (t1)
  la_gp(t0, WriteIndexed)
  la_gp(t1, ReadIndexed)
  beqz t2,+
  nop
  la_gp(t0, WriteChip)
  la_gp(t1, ReadChip)
+
  lli t2, 0
  lli t3, 0x3f
-
  sw t0, cpu_write_map + 0x41 * 4 (t2)
  sw t1, cpu_read_map + 0x41 * 4 (t2)
  addi t3, -1
  bnez t3,-
  addi t2, 4

// The later chip starts with its output inverted
  ls_gp(lbu t0, low_mask)
  addi t0, -0xf
  bnez t0,+
  lli t1, 1
  ls_gp(sb t1, invert)
+
// The 8259 decides about the nametables from the start. The header can be wrong there.
  ls_gp(lbu t0, low_mask)
  bnez t0,+
  ls_gp(lw t0, update)
  jalr t0
  nop
+
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

// Mapper, 1 for the protection chip, its mask of the bits that count, shift of the CHR banks
macro board(evaluate number, evaluate chip, evaluate mask, evaluate shift, update, evaluate low1, evaluate low2, evaluate low3) {
  db {number}, {chip}, {mask}, {shift}
  dw {update}
  db {low1}, {low2}, {low3}, 0
}
align(4)
boards:
  board(36, 1, 7, 0, Update36, 0, 0, 0)
  board(132, 1, 7, 0, Update132, 0, 0, 0)
  board(136, 1, 0xf, 0, Update136, 0, 0, 0)
  board(137, 0, 0, 0, Update137, 0, 0, 0)
  board(138, 0, 0, 0, Update8259, 0, 0, 0)
  board(139, 0, 0, 2, Update8259, 1, 2, 3)
  board(141, 0, 0, 1, Update8259, 1, 0, 1)
  board(147, 1, 0xf, 0, Update147, 0, 0, 0)
  board(150, 0, 0, 0, Update150, 0, 0, 0)
  board(172, 1, 0xf, 0, Update172, 0, 0, 0)
  board(173, 1, 7, 0, Update173, 0, 0, 0)
  board(243, 0, 0, 0, Update150, 0, 0, 0)

// Two registers: the number of a register, and its value

WriteIndexed:
  andi t0, cpu_t1, 0x4100
  xori t0, 0x4100
  bnez t0, Nothing
  andi t0, cpu_t1, 1
  bnez t0,+
  andi t1, cpu_t0, 0b111
  jr ra
  ls_gp(sb t1, index)
+
  addi sp, 8
  sw ra, -8 (sp)
  catch_up_tiles()
  ls_gp(lbu t0, index)
  la_gp(t1, regs)
  addu t0, t1
  sb cpu_t0, 0 (t0)
  ls_gp(lw t0, update)
  lw ra, -8 (sp)
  jr t0
  addi sp, -8

Write:
  ls_gp(lbu t0, low_mask)
  bnez t0, WriteROM
  nop
Nothing:
  jr ra
  nop

ReadIndexed:
  andi t0, cpu_t1, 0x4101
  xori t0, 0x4101
  bnez t0,+
  srl cpu_t1, 8
  ls_gp(lbu t0, index)
  la_gp(t1, regs)
  addu t0, t1
  lbu t0, 0 (t0)
  andi t0, 0b111
  andi cpu_t1, 0b1111'1000
  or cpu_t1, t0
+
  jr ra
  nop

// The 8259 has four banks of tiles with 2K, 4K or 8K... each, and a simple mode with one register
Update8259:
  addi sp, 16
  sw ra, -8 (sp)
  lli t4, 0
-
  ls_gp(lbu t0, regs + 7)
  andi t0, 1
  beqz t0,+
  move t0, t4
  lli t0, 0
+
  la_gp(t1, regs)
  addu t1, t0
  lbu a1, 0 (t1)
  andi a1, 0b111
  ls_gp(lbu t0, regs + 4)
  sll t0, 3
  or a1, t0
  ls_gp(lbu t0, shift)
  sllv a1, a1, t0
  beqz t4,+
  la_gp(t1, low_bits - 1)
  addu t1, t4
  lbu t1, 0 (t1)
  or a1, t1
+
  jal SetCHR2
  sll a0, t4, 1
  addi t4, 1
  addi t0, t4, -4
  bnez t0,-
  nop
  jal SetPRG32
  ls_gp(lbu a1, regs + 5)
  lw ra, -8 (sp)
  j Mirroring8259
  addi sp, -16

// The same chip with 1K banks in the first half. The second half stays.
Update137:
  addi sp, 16
  sw ra, -8 (sp)
  lli t4, 0
-
  ls_gp(lbu t0, regs + 7)
  andi t0, 1
  beqz t0,+
  move t0, t4
  lli t0, 0
+
  la_gp(t1, regs)
  addu t1, t0
  lbu a1, 0 (t1)
  andi a1, 0b111
  beqz t4,+
  addi t1, t4, -1
  ls_gp(lbu t0, regs + 4)
  srlv t0, t0, t1
  andi t0, 1
  sll t0, 4
  or a1, t0
  addi t0, t4, -3
  bnez t0,+
  ls_gp(lbu t0, regs + 6)
  andi t0, 1
  sll t0, 3
  or a1, t0
+
  jal SetCHR1
  move a0, t4
  addi t4, 1
  addi t0, t4, -4
  bnez t0,-
  nop
  ls_gp(lbu a1, chrrom_page_count)
  sll a1, 1
  addi a1, -1
  jal SetCHR4
  lli a0, 4
  jal SetPRG32
  ls_gp(lbu a1, regs + 5)
  lw ra, -8 (sp)
  j Mirroring8259
  addi sp, -16

Mirroring8259:
  ls_gp(lbu t0, regs + 7)
  andi t1, t0, 1
  bnez t1, SetMirroring
  lli a0, 0
  srl a0, t0, 1
  andi a0, 0b11
  addi t0, a0, -2
  beqz t0,+
  nop
  bgtz t0, SetMirroring
  lli a0, 2
// The first two are the other way around on 137
  ls_gp(lhu t1, mapper_number)
  addi t0, 2
  addi t1, -137
  bnez t1, SetMirroring
  move a0, t0
  j SetMirroring
  xori a0, 1
+
// Only the upper left one is different
OneAndThree:
  la_gp(a0, ppu_ram + 0)
  la_gp(a1, ppu_ram + 0x400)
  move a2, a1
  j FourScreenMirroring
  move a3, a1

// 74LS374N, wired in two ways
Update150:
  addi sp, 8
  sw ra, -8 (sp)
  ls_gp(lbu a1, regs + 6)
  ls_gp(lbu t0, regs + 4)
  ls_gp(lbu t1, regs + 2)
  andi a1, 0b11
  andi t0, 1
  andi t1, 1
  ls_gp(lhu t2, mapper_number)
  addi t2, -150
  bnez t2,+
  nop
  sll t0, 2
  sll t1, 3
  j low_bits_done
  nop
+
  sll a1, 2
  sll t0, 1
low_bits_done:
  or a1, t0
  jal SetCHR8
  or a1, t1
  ls_gp(lbu a1, regs + 5)
  jal SetPRG32
  andi a1, 0b11
  lw ra, -8 (sp)
  addi sp, -8
  ls_gp(lbu t0, regs + 7)
  srl t0, 1
  andi t0, 0b11
  beqz t0, OneAndThree
  addi t0, -1
  beqz t0, SetMirroring
  lli a0, 1
  addi t0, -1
  beqz t0, SetMirroring
  lli a0, 0
  j SetMirroring
  lli a0, 2

// Six or eight bits in, changed by a few simple operations, and the result selects the banks.
// The games compare what they read at $4100 with what they expect.

macro reverse6(evaluate to, evaluate from) {
  lli {to}, 0
  evaluate rep_i(0)
  while {rep_i} < 6 {
    srl t2, {from}, {rep_i}
    andi t2, 1
    sll t2, 5 - {rep_i}
    or {to}, t2
    evaluate rep_i({rep_i} + 1)
  }
}

// In: value in cpu_t0, address in cpu_t1
WriteChip:
  addi sp, 8
  sw ra, -8 (sp)
  catch_up_tiles()
  lw ra, -8 (sp)
  addi sp, -8

  move a0, cpu_t0
  ls_gp(lhu t0, mapper_number)
  addi t1, t0, -36
  bnez t1,+
  addi t1, t0, -147
  andi t1, cpu_t1, 0x7200
  addi t1, -0x4200
  bnez t1, to_chip
  srl a0, cpu_t0, 4
  ls_gp(sb cpu_t0, chr_bank)
  j to_chip
  nop
+
  bnez t1,+
  addi t1, t0, -172
  srl a0, cpu_t0, 2
  sll t1, cpu_t0, 6
  or a0, t1
  j to_chip
  andi a0, 0xff
+
  bnez t1, to_chip
  nop
  reverse6(a0, cpu_t0)

to_chip:
  ls_gp(lbu t3, low_mask)
  ls_gp(lbu t2, invert)
  subu t2, r0, t2
  andi t2, 0xff             // $FF if inverted
  andi t0, cpu_t1, 0x100
  beqz t0, chip_done
  andi t0, cpu_t1, 0b11
  beqz t0, chip_store
  addi t0, -1
  beqz t0, chip_invert
  addi t0, -1
  beqz t0, chip_input
  andi t0, a0, 1
  j chip_done
  ls_gp(sb t0, increase)
chip_invert:
  andi t0, a0, 1
  j chip_done
  ls_gp(sb t0, invert)
chip_input:
  and t0, a0, t3
  ls_gp(sb t0, staging)
  nor t0, t3, r0
  and t0, a0
  j chip_done
  ls_gp(sb t0, inverter)
chip_store:
  ls_gp(lbu t0, increase)
  beqz t0,+
  ls_gp(lbu t1, accumulator)
  addi t1, 1
  j chip_done
  ls_gp(sb t1, accumulator)
+
  nor t0, t3, r0
  and t1, t0
  ls_gp(lbu t0, staging)
  and t0, t3
  or t1, t0
  xor t1, t2
  ls_gp(sb t1, accumulator)
chip_done:
  ls_gp(lw t1, update)
  jr t1
  nop

// $8000 to $FFFF hands the result to the banks
WriteROM:
  ls_gp(lbu t0, accumulator)
  ls_gp(lbu t1, inverter)
  andi t0, 0xf
  ls_gp(lbu t2, low_mask)
  addi t2, -0xf
  bnez t2,+
  andi t2, t1, 8
  andi t2, t1, 0xf0
  j output_done
  or t0, t2
+
  sll t2, 1
  or t0, t2
output_done:
  ls_gp(sb t0, output)
  ls_gp(lw t1, update)
  jr t1
  nop

ReadChip:
  srl t2, cpu_t1, 8         // the bits that nothing drives
  andi t0, cpu_t1, 0x103
  addi t0, -0x100
  beqz t0,+
  nop
  jr ra
  move cpu_t1, t2
+
  ls_gp(lbu t3, low_mask)
  ls_gp(lbu a0, invert)
  subu a0, r0, a0
  andi a0, 0xff
  ls_gp(lbu t0, accumulator)
  ls_gp(lbu t1, inverter)
  and t0, t3
  xor t1, a0
  nor t3, r0
  and t1, t3
  or t1, t0
  andi t1, 0xff             // the value of the chip

  ls_gp(lhu a0, mapper_number)
  addi t0, a0, -36
  bnez t0,+
  addi t0, a0, -132
  sll t1, 4
  andi t1, 0x30
  andi t2, 0xcf
  jr ra
  or cpu_t1, t1, t2
+
  beqz t0, read_4
  addi t0, a0, -173
  beqz t0, read_4
  addi t0, a0, -147
  bnez t0,+
  addi t0, a0, -172
  sll t0, t1, 2
  srl t1, 6
  or cpu_t1, t0, t1
  jr ra
  andi cpu_t1, 0xff
+
  bnez t0, read_6
  andi t1, 0x3f
  move a0, t1
  move a1, t2
  reverse6(t1, a0)
  move t2, a1
read_6:
  andi t2, 0xc0
  jr ra
  or cpu_t1, t1, t2
read_4:
  andi t1, 0xf
  andi t2, 0xf0
  jr ra
  or cpu_t1, t1, t2

macro chip_banks() {
  addi sp, 8
  sw ra, -8 (sp)
  jal SetCHR8
  nop
  lw ra, -8 (sp)
  addi sp, -8
  j SetPRG32
  move a1, t4
}

Update36:
  ls_gp(lbu t0, output)
  ls_gp(lbu a1, chr_bank)
  andi t4, t0, 0b11
  andi a1, 0b1111
  chip_banks()

Update132:
  ls_gp(lbu t0, output)
  srl t4, t0, 2
  andi t4, 1
  andi a1, t0, 0b11
  chip_banks()

Update136:
  j SetCHR8
  ls_gp(lbu a1, output)

Update147:
  ls_gp(lbu t0, output)
  srl t4, t0, 4
  andi t4, 0b10
  andi t1, t0, 1
  or t4, t1
  srl a1, t0, 1
  andi a1, 0b1111
  chip_banks()

Update172:
  addi sp, 8
  sw ra, -8 (sp)
  jal SetCHR8
  ls_gp(lbu a1, output)
  lw ra, -8 (sp)
  addi sp, -8
  ls_gp(lbu a0, invert)
  j SetMirroring
  xori a0, 1

Update173:
  ls_gp(lbu t0, output)
  andi a1, t0, 1
  andi t1, t0, 0b10
  sll t1, 1
  or a1, t1
  ls_gp(lbu t1, invert)
  bnez t1, SetCHR8
  nop
  j SetCHR8
  ori a1, 0b10

include "lib/banks.asm"
}
