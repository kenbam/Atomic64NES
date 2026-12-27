// Fine horizontal scroll that changes inside a line
//
// The RSP shifts each line by one amount. When a game changes the fine scroll while the line is on
// the screen, the part with the most pixels gives the amount, and the CPU moves the patterns of the
// other parts by the difference. Colors of tiles still change at whole tiles there.

align(4)
scope FineScroll: {
// Out of reach of gp, because the room there is short
constant tiles(0x8007'f240)       // patterns of the line, 34 times 16 bits
constant starts(0x8007'f290)      // first pixel of each part and the end of the line, 16 bits
constant amounts(0x8007'f2b0)     // fine scroll of each part
constant max_changes(8)
constant write_delay(9)           // pixels, measured against MesenCE

// The CPU has written a new fine scroll (t1) while the line gets fetched. The part before is fetched.
// clobbers t0-t4
Change:
  ld t0, target_cycle (r0)
  ls_gp(ld t2, ppu_catchup_current_cycle)
  dadd t0, cycle_balance
  dsub t0, t2             // 0 or less, the fetch may be ahead
  lli t2, ppu_div
  div t0, t2
  lli t3, bg_fetch_tiles-2
  sub t3, ppu_t2
  sll t3, 3
  addi t3, write_delay - bg_prefetch_pixels
  mflo t0
  add t0, t3              // pixel on the line
  bgtz t0,+
  slti t2, t0, 256
  jr ra
  sb t1, chosen_fine_x_scroll (r0)
+
  beqz t2, change_done
  lbu t3, fine_x_changes (r0)
  addi t2, t3, -max_changes
  beqz t2, change_done
  addi t3, 1
  sb t3, fine_x_changes (r0)
  la t2, amounts
  addu t2, t3
  sb t1, 0 (t2)
  la t2, starts
  sll t3, 1
  addu t2, t3
  sh t0, 0 (t2)
change_done:
  jr ra
  nop

// The line is fetched. Its last tile is still in ppu_t0.
// clobbers t0-t4, t8, t9, a0-a3, v1, s8
Apply:
  lbu a2, fine_x_changes (r0)
  sb r0, fine_x_changes (r0)
  la s8, starts
  sh r0, 0 (s8)
  sll t0, a2, 1
  addu t0, s8
  lli t1, 256
  sh t1, 2 (t0)
  lbu t0, chosen_fine_x_scroll (r0)
  sb t0, amounts - starts (s8)

// The longest part
  move t4, a2
  lli t8, 0
-
  sll t0, t4, 1
  addu t0, s8
  lhu t1, 2 (t0)
  lhu t2, 0 (t0)
  subu t1, t2
  slt t2, t8, t1
  beqz t2,+
  addu t0, s8, t4
  move t8, t1
  lbu t9, amounts - starts (t0)
+
  bnez t4,-
  addi t4, -1
  sb t9, chosen_fine_x_scroll (r0)

// A cached copy, because the other one changes
  ls_gp(lw a0, bg_pat_pos)
  la a1, tiles
  addi a0, -8 * 8
  lli t0, 8
-
  ld t1, 0 (a0)
  addi a0, 8
  sd t1, 0 (a1)
  addi t0, -1
  bnez t0,-
  addi a1, 8
  sh ppu_t0, 0 (a1)
  sh r0, 2 (a1)
  addi a0, -8 * 8

next_part:
  la t0, amounts
  addu t0, a2
  lbu t0, 0 (t0)
  la t1, starts
  sub t8, t0, t9          // move to the left by this
  beqz t8, part_done
  sll t2, a2, 1
  addu t1, t2
  lhu a3, 0 (t1)
  lhu v1, 2 (t1)
  addu a3, t9             // first and last pixel, counted from the first tile
  addu v1, t9
  la a1, tiles
  bgtz t8,+
  srl t4, a3, 3
// To the right: the same as to the left from the tile before
  addi t8, 8
  addi a1, -2
+
// Each pixel row has one byte for each of its two bits
  lli t0, 8
  subu t0, t8
  lli s8, 0xff
  srlv s8, t0
  sll t0, s8, 8
  or s8, t0               // the bits that come from the next tile

next_tile:
  sll t0, t4, 1
  addu t1, a1, t0
  lhu t2, 0 (t1)
  lhu t3, 2 (t1)
  sllv t2, t8
  lli t1, 8
  subu t1, t8
  srlv t3, t1
  and t3, s8
  nor t1, s8, r0
  and t2, t1
  or t2, t3
  andi t2, 0xffff         // the moved tile

// Only the pixels of this part
  lli t1, 0xff
  sll t0, t4, 3
  subu t0, a3, t0
  bgtzl t0,+
  srlv t1, t0
+
  sll t0, t4, 3
  addi t0, 8
  subu t0, v1
  blez t0,+
  lli t3, 0xff
  sllv t3, t0
  and t1, t3
+
  sll t0, t1, 8
  or t1, t0
  and t2, t1
  nor t1, r0

  addi t0, t4, -32
  beqz t0, last_tile
  sll t0, t4, 1
  addu t0, a0
  lhu t3, 0 (t0)
  and t3, t1
  or t3, t2
  sh t3, 0 (t0)
  addi t4, 1
  sll t0, t4, 3
  slt t0, v1
  bnez t0, next_tile
  nop
  j part_done
  nop
last_tile:
  and t3, ppu_t0, t1
  andi t3, 0xffff
  or t3, t2
  dsrl ppu_t0, 16
  dsll ppu_t0, 16
  or ppu_t0, t3
part_done:
  bnez a2, next_part
  addi a2, -1
  jr ra
  nop
}
