// Bank switching for boards with 8K banks of PRG ROM and 1K banks of CHR ROM or less.
// Include it inside the scope of the mapper, which has to have a handler Write for $8000-$FFFF.

constant prg8_shift(13)
constant chr1_shift(10)

WriteCaughtUp:
  catch_up_tiles()
  j Write
  nop

// Cartridge RAM at $6000, the first two and the last two 8K banks, the first 8K of CHR
InitBanks:
  addi sp, 16
  sw ra, -8 (sp)

// Five windows next to each other from $6000, with entries of the TLB next to each other
  jal TLB.AllocateVaddr
  lli a0, 0x2000
  ls_gp(sw a0, banks_vaddr)
  ls_gp(sb a1, banks_tlb_index)
  lli t0, 4
-
  sw t0, -16 (sp)
  jal TLB.AllocateVaddr
  lli a0, 0x2000
  lw t0, -16 (sp)
  addi t0, -1
  bnez t0,-
  nop

  ls_gp(lw t0, banks_vaddr)
  la_gp(t1, WriteCaughtUp)
  addi t0, -0x6000
  lli t2, 0
  lli t3, 0x80
-
  sw t0, cpu_read_map + 0x80 * 4 (t2)
  sw t1, cpu_write_map + 0x80 * 4 (t2)
  addi t3, -1
  bnez t3,-
  addi t2, 4
  lli t2, 0
  lli t3, 0x20
-
  sw t0, cpu_read_map + 0x60 * 4 (t2)
  sw t0, cpu_write_map + 0x60 * 4 (t2)
  addi t3, -1
  bnez t3,-
  addi t2, 4

  ls_gp(lbu t3, banks_tlb_index)
  ls_gp(lw a0, banks_vaddr)
  la a1, nes_extra_ram & 0x1fff'ffff
  jal TLB.Map8K
  mtc0 t3, Index

  lli a1, 0
  jal SetPRG16
  lli a0, 1
  ls_gp(lbu a1, prgrom_page_count)
  addi a1, -1
  jal SetPRG16
  lli a0, 3

  lli a1, 0
  jal SetCHR8
  nop

  lw ra, -8 (sp)
  jr ra
  addi sp, -16

// a1: 32K bank
// clobbers t0-t4, t8, t9, a0-a3, v1
SetPRG32:
  sll a1, 1
  move t4, a1
  move a3, ra
  jal SetPRG16
  lli a0, 1
  addi a1, t4, 1
  move ra, a3
  lli a0, 3

// a0: window, 1 for $8000 or 3 for $C000
// a1: 16K bank
// clobbers t0-t3, t8, t9, a0-a2, v1
SetPRG16:
  sll a1, 1
  move t8, a1
  move t9, ra
  jal SetPRG8
  addi v1, a0, 1
  addi a1, t8, 1
  move ra, t9
  move a0, v1

// a0: window, 0 for $6000 to 4 for $E000
// a1: 8K bank
// clobbers t0-t3, a0-a2
SetPRG8:
  ls_gp(lbu t3, banks_tlb_index)
  ls_gp(lwu t1, prgrom_mask)
  addu t3, a0
  sll t2, a1, prg8_shift
  ls_gp(lw a1, prgrom_start_phys)
  and t2, t1
  addu a1, t2
  ls_gp(lw t0, banks_vaddr)
  sll a0, prg8_shift
  addu a0, t0
// Tail call
  j TLB.Map8K
  mtc0 t3, Index

// a1: 8K bank
SetCHR8:
  lli a0, 0
  sll a1, 3
  j SetCHR
  lli a2, 8

// a0: 1K page of the PPU
// a1: 4K bank
SetCHR4:
  sll a1, 2
  j SetCHR
  lli a2, 4

// a1: 2K bank
SetCHR2:
  sll a1, 1
  j SetCHR
  lli a2, 2

// a1: 1K bank
SetCHR1:
  lli a2, 1

// a0: first 1K page of the PPU
// a1: first 1K bank
// a2: how many
// clobbers t0-t3, a0-a2
SetCHR:
  ls_gp(lw t0, chrrom_mask)
  ls_gp(lw t1, chrrom_start)
-
  sll t2, a1, chr1_shift
  and t2, t0
  addu t2, t1
  sll t3, a0, chr1_shift
  subu t2, t3
  sll t3, a0, 2
  sw t2, ppu_map (t3)
  addi a2, -1
  addi a0, 1
  bnez a2,-
  addi a1, 1
  jr ra
  nop

// a0: 0 vertical, 1 horizontal, 2 the first nametable, 3 the second one
SetMirroring:
  sltiu t0, a0, 2
  beqz t0,+
  move t0, a0
  la_gp(a0, ppu_ram + 0)
  beqz t0, VerticalMirroring
  la_gp(a1, ppu_ram + 0x400)
  j HorizontalMirroring
  nop
+
  la_gp(a0, ppu_ram + 0)
  andi t0, 1
  beqz t0, SingleScreenMirroring
  nop
  j SingleScreenMirroring
  addi a0, 0x400
