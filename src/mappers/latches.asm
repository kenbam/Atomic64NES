// Boards with one or two plain registers, made of a few standard chips

scope MapperLatches: {
constant latch(board_regs)
constant previous(board_regs + 1)
constant outer_bank(board_regs + 2)
constant handler(board_regs + 4)

// Where the register is
constant at_8000(0)
constant at_6000(1)
constant at_4100(2)     // each address up to $5FFF with this bit set
constant at_5000(8)     // and at $7000
constant at_4000(16)    // all of $4100-$5FFF
// What is at $8000 and $C000 at first
constant first_last(0)
constant first_32k(4)

// {number}: mapper, {where}: see above, {handler}: gets the value in cpu_t0 and the address in cpu_t1
macro board(evaluate number, evaluate where, handler) {
  dh {number}, {where}
  dw {handler}
}

boards:
  board(13, at_8000 | first_32k, CPROM)
  board(34, at_6000 | first_32k, Nina001)
  board(38, at_6000 | first_32k, Bitcorp38)
  board(70, at_8000, Bandai70)
  board(72, at_8000, Jaleco72)
  board(78, at_8000, Irem78)
  board(79, at_4100 | first_32k, Nina03)
  board(86, at_6000 | first_32k, Jaleco86)
  board(87, at_6000, Chr87)
  board(89, at_8000, Sunsoft89)
  board(92, at_8000, Jaleco92)
  board(93, at_8000, Sunsoft93)
  board(94, at_8000, UN1ROM)
  board(97, at_8000, Irem97)
  board(101, at_6000, Chr101)
  board(107, at_8000 | first_32k, Magic107)
  board(111, at_5000 | first_32k, GTROM)
  board(113, at_4100 | first_32k, Nina06)
  board(133, at_4100 | first_32k, Sachen133)
  board(140, at_6000 | first_32k, Jaleco140)
  board(145, at_4100, Sachen145)
  board(146, at_4100 | first_32k, Nina03)
  board(148, at_8000 | first_32k, Nina03)
  board(149, at_8000, Sachen145)
  board(152, at_8000, Bandai152)
  board(177, at_8000 | first_32k, Hengedianzi177)
  board(180, at_8000, UNROM180)
  board(184, at_6000, Sunsoft184)
  board(185, at_8000, CNROM185)
  board(232, at_8000, Quattro232)
  board(240, at_4000 | first_32k, Game240)
  board(241, at_8000 | first_32k, Bank241)
  board(242, at_8000 | first_32k, Address242)
  dh 0, 0

align(4)
Init:
  addi sp, 8
  sw ra, -8 (sp)

  jal InitBanks
  nop

  ls_gp(lhu t0, mapper_number)
  la_gp(a2, boards - 8)
-
  addi a2, 8
  lhu t1, 0 (a2)
  bne t0, t1,-
  lhu a3, 2 (a2)

  lw t0, 4 (a2)
  ls_gp(sw t0, handler)
  la_gp(t0, WriteLatch)
  lli t1, 0
  andi t3, a3, at_6000
  beqz t3,+
  lli t2, 0x20
-
  sw t0, cpu_write_map + 0x60 * 4 (t1)
  addi t2, -1
  bnez t2,-
  addi t1, 4
  j register_done
  nop
+
  andi t3, a3, at_4100
  beqz t3,+
  lli t2, 0x10
-
  sw t0, cpu_write_map + 0x41 * 4 (t1)
  addi t2, -1
  bnez t2,-
  addi t1, 8
  j register_done
  nop
+
  andi t3, a3, at_4000
  beqz t3,+
  lli t2, 0x1f
-
  sw t0, cpu_write_map + 0x41 * 4 (t1)
  addi t2, -1
  bnez t2,-
  addi t1, 4
  j register_done
  nop
+
  andi t3, a3, at_5000
  beqz t3,+
  lli t2, 0x10
-
  sw t0, cpu_write_map + 0x50 * 4 (t1)
  sw t0, cpu_write_map + 0x70 * 4 (t1)
  addi t2, -1
  bnez t2,-
  addi t1, 4
  j register_done
  nop
+
  lli t2, 0x80
-
  sw t0, cpu_write_map + 0x80 * 4 (t1)
  addi t2, -1
  bnez t2,-
  addi t1, 4
register_done:

// 13 and 111 have more CHR RAM than usual. The others with CHR RAM never switch it.
  ls_gp(lbu t0, chrrom_page_count)
  bnez t0,+
  lli t0, 0x7fff
  ls_gp(sw t0, chrrom_mask)
+

  andi t0, a3, first_32k
  beqz t0,+
  nop
  jal SetPRG32
  lli a1, 0
+
// These two have the bank at $C000 that changes and a fixed one at $8000, 97 the last one
  ls_gp(lhu t0, mapper_number)
  addi t1, t0, -97
  beqz t1, bank_at_c000
  addi t1, t0, -180
  bnez t1,+
  nop
bank_at_c000:
  lli a1, 0
  jal SetPRG16
  lli a0, 3
  ls_gp(lhu t0, mapper_number)
  addi t1, t0, -97
  bnez t1,+
  nop
  ls_gp(lbu a1, prgrom_page_count)
  addi a1, -1
  jal SetPRG16
  lli a0, 1
+
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

Write:
  jr ra
  nop

WriteLatch:
  catch_up()
  ls_gp(lw t0, handler)
  jr t0
  nop

// {to} = {bits} bits of cpu_t0 from {first} on
macro field(evaluate to, evaluate first, evaluate bits) {
if {first} != 0 {
  srl {to}, cpu_t0, {first}
  andi {to}, (1 << {bits}) - 1
} else {
  andi {to}, cpu_t0, (1 << {bits}) - 1
}
}

// The end of a handler: CHR bank in a1, PRG bank in t4
PRG32AndCHR8:
  addi sp, 8
  sw ra, -8 (sp)
  jal SetCHR8
  nop
  lw ra, -8 (sp)
  addi sp, -8
  j SetPRG32
  move a1, t4

PRG16AndCHR8:
  addi sp, 8
  sw ra, -8 (sp)
  jal SetCHR8
  nop
  lw ra, -8 (sp)
  addi sp, -8
  move a1, t4
  j SetPRG16
  lli a0, 1

Nina001:
  addi t0, cpu_t1, -0x7ffd
  beqz t0,+
  addi t0, -1
  beqz t0, SetCHR4
  andi a1, cpu_t0, 0b1111
  addi t0, -1
  beqz t0, SetCHR4
  lli a0, 4
// Cartridge RAM
  la t0, nes_extra_ram - 0x6000
  addu t0, cpu_t1
  jr ra
  sb cpu_t0, 0 (t0)
+
  j SetPRG32
  andi a1, cpu_t0, 1

Bitcorp38:
  field(t4, 0, 2)
  field(a1, 2, 2)
  j PRG32AndCHR8
  nop

Bandai70:
  field(t4, 4, 4)
  field(a1, 0, 4)
  j PRG16AndCHR8
  nop

Bandai152:
  addi sp, 8
  sw ra, -8 (sp)
  srl a0, cpu_t0, 7
  jal SetMirroring
  addi a0, 2
  lw ra, -8 (sp)
  addi sp, -8
  field(t4, 4, 3)
  field(a1, 0, 4)
  j PRG16AndCHR8
  nop

// The upper two bits take over a bank when they go from 0 to 1
Jaleco72:
  lli a0, 1
  j jaleco_latch
  nop
Jaleco92:
  lli a0, 3
jaleco_latch:
  addi sp, 8
  sw ra, -8 (sp)
  ls_gp(lbu t0, previous)
  ls_gp(sb cpu_t0, previous)
  nor t0, r0
  and t4, t0, cpu_t0
  andi t0, t4, 0x80
  beqz t0,+
  nop
  jal SetPRG16
  andi a1, cpu_t0, 0b1111
+
  lw ra, -8 (sp)
  addi sp, -8
  andi t0, t4, 0x40
  bnez t0, SetCHR8
  andi a1, cpu_t0, 0b1111
  jr ra
  nop

// One of the two games has the other kind of mirroring. Its header says four screens or submapper 3.
Irem78:
  addi sp, 8
  sw ra, -8 (sp)
  ls_gp(lbu t0, flags6)
  field(a0, 3, 1)
  andi t0, 0b1000
  bnez t0,+
  xori a0, 1
  xori a0, 0b11
+
  jal SetMirroring
  nop
  lw ra, -8 (sp)
  addi sp, -8
  field(t4, 0, 3)
  field(a1, 4, 4)
  j PRG16AndCHR8
  nop

Nina03:
  field(t4, 3, 1)
  field(a1, 0, 3)
  j PRG32AndCHR8
  nop

Nina06:
  addi sp, 8
  sw ra, -8 (sp)
  srl a0, cpu_t0, 7
  jal SetMirroring
  xori a0, 1
  lw ra, -8 (sp)
  addi sp, -8
  field(a1, 0, 3)
  andi t0, cpu_t0, 0x40
  srl t0, 3
  or a1, t0
  field(t4, 3, 3)
  j PRG32AndCHR8
  nop

Jaleco86:
  addi t0, cpu_t1, -0x7000
  bgez t0, Write        // the speech chip
  field(a1, 0, 2)
  andi t0, cpu_t0, 0x40
  srl t0, 4
  or a1, t0
  field(t4, 4, 2)
  j PRG32AndCHR8
  nop

Chr87:
  field(a1, 1, 1)
  andi t0, cpu_t0, 1
  sll t0, 1
  j SetCHR8
  or a1, t0

Chr101:
  j SetCHR8
  andi a1, cpu_t0, 0b11

Sunsoft89:
  addi sp, 8
  sw ra, -8 (sp)
  field(a0, 3, 1)
  jal SetMirroring
  addi a0, 2
  lw ra, -8 (sp)
  addi sp, -8
  field(a1, 0, 3)
  srl t0, cpu_t0, 7
  sll t0, 3
  or a1, t0
  field(t4, 4, 3)
  j PRG16AndCHR8
  nop

Sunsoft93:
  field(a1, 4, 3)
  j SetPRG16
  lli a0, 1

UN1ROM:
  field(a1, 2, 3)
  j SetPRG16
  lli a0, 1

Irem97:
  addi sp, 8
  sw ra, -8 (sp)
  srl t0, cpu_t0, 6
  la_gp(t1, irem97_mirroring)
  addu t1, t0
  jal SetMirroring
  lbu a0, 0 (t1)
  lw ra, -8 (sp)
  addi sp, -8
  andi a1, cpu_t0, 0b1111
  j SetPRG16
  lli a0, 3
irem97_mirroring:
  db 2, 1, 0, 3

Magic107:
  srl t4, cpu_t0, 1
  j PRG32AndCHR8
  move a1, cpu_t0

Sachen133:
  field(t4, 2, 1)
  field(a1, 0, 2)
  j PRG32AndCHR8
  nop

Jaleco140:
  field(t4, 4, 2)
  field(a1, 0, 4)
  j PRG32AndCHR8
  nop

Sachen145:
  j SetCHR8
  srl a1, cpu_t0, 7

Hengedianzi177:
  addi sp, 8
  sw ra, -8 (sp)
  field(a0, 5, 1)
  jal SetMirroring
  nop
  lw ra, -8 (sp)
  addi sp, -8
  j SetPRG32
  andi a1, cpu_t0, 0b1'1111

UNROM180:
  move a1, cpu_t0
  j SetPRG16
  lli a0, 3

Sunsoft184:
  addi sp, 8
  sw ra, -8 (sp)
  andi a1, cpu_t0, 0b111
  jal SetCHR4
  lli a0, 0
  lw ra, -8 (sp)
  addi sp, -8
  field(a1, 4, 3)
  ori a1, 0b100
  j SetCHR4
  lli a0, 4

// The game writes wrong values first and expects to read nothing sensible from the pattern ROM.
CNROM185:
  andi t0, cpu_t0, 0b1111
  beqz t0, chr_off
  addi t0, cpu_t0, -0x13
  bnez t0, SetCHR8
  lli a1, 0
chr_off:
  la t0, nes_mmc5_ram1
  lli t1, 0x2000
  daddi t2, r0, -1
-
  sd t2, 0 (t0)
  addi t1, -8
  bnez t1,-
  addi t0, 8
  la t0, nes_mmc5_ram1
  lli t1, 0
  lli t2, 8 * 4
-
  sw t0, ppu_map (t1)
  addi t1, 4
  bne t1, t2,-
  nop
  jr ra
  nop

Quattro232:
  srl t0, cpu_t1, 14
  andi t0, 1
  bnez t0,+
  field(t1, 3, 2)
  sll t1, 2
  j quattro_map
  ls_gp(sb t1, outer_bank)
+
  andi t0, cpu_t0, 0b11
  ls_gp(sb t0, latch)
quattro_map:
  addi sp, 8
  sw ra, -8 (sp)
  ls_gp(lbu t0, outer_bank)
  ls_gp(lbu a1, latch)
  or a1, t0
  jal SetPRG16
  lli a0, 1
  lw ra, -8 (sp)
  addi sp, -8
  ls_gp(lbu a1, outer_bank)
  ori a1, 0b11
  j SetPRG16
  lli a0, 3

Game240:
  field(t4, 4, 4)
  field(a1, 0, 4)
  j PRG32AndCHR8
  nop

// 16K of CHR RAM, the first 4K stay
CPROM:
  andi a1, cpu_t0, 0b11
  j SetCHR4
  lli a0, 4

// 32K of RAM: two banks of 8K for tiles, then two for nametables. Writing to the flash of the
// board is not possible.
GTROM:
  addi sp, 8
  sw ra, -8 (sp)
  sw cpu_t0, -4 (sp)
  jal SetPRG32
  andi a1, cpu_t0, 0b1111
  lw t0, -4 (sp)
  srl a1, t0, 4
  jal SetCHR8
  andi a1, 1
  lw t0, -4 (sp)
  andi t0, 0b10'0000
  sll t0, 13 - 5
  la a0, chrram + 0x4000
  addu a0, t0
  addi a1, a0, 0x400
  addi a2, a0, 0x800
  addi a3, a0, 0xc00
  lw ra, -8 (sp)
  j FourScreenMirroring
  addi sp, -8

Bank241:
  j SetPRG32
  move a1, cpu_t0

Address242:
  addi sp, 8
  sw ra, -8 (sp)
  srl a0, cpu_t1, 1
  jal SetMirroring
  andi a0, 1
  lw ra, -8 (sp)
  addi sp, -8
  srl a1, cpu_t1, 3
  j SetPRG32
  andi a1, 0b1111

include "lib/banks.asm"
}
