// Fine horizontal scroll that changes inside a line
//
// The RSP shifts each line by one amount. When a game changes the fine scroll while the line is on
// the screen, the part with the most pixels gives the amount, and the CPU moves the patterns of the
// other parts by the difference. Colors of tiles still change at whole tiles there.

align(4)
scope FineScroll: {
// Out of reach of gp, because the room there is short
constant tiles(0x8007'f240)       // patterns of the line, 33 times 16 bits
constant moved(0x8007'f2a0)       // the same after the moves
constant starts(0x8007'f300)      // first pixel of each part and the end of the line, 16 bits
constant amounts(0x8007'f320)     // fine scroll of each part
constant max_changes(8)
constant write_delay(9)           // pixels, measured against MesenCE

// The CPU writes the fine scroll t1. If a line gets fetched, that is done up to this time.
// clobbers t0-t4
Write:
  lw t0, ppu_catchup_cb (r0)
  lbu t2, ppu_fine_x_scroll (r0)
  beqz t0, write_done
  sb t1, ppu_fine_x_scroll (r0)
  bne t1, t2, change
  nop
write_done:
  jr ra
  nop
change:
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

// At the end of a line with new colors or a new fine scroll
LineChanged:
  lbu t0, fine_x_changes (r0)
  beqz t0, colors
  addi sp, 8
  sw ra, -8 (sp)
  jal Apply
  nop
  lw ra, -8 (sp)
colors:
  addi sp, -8
  lbu t0, palette_changed (r0)
  beqz t0,+
  nop
  j Palette.CommitLine
  nop
+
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

  ls_gp(lw a0, bg_pat_pos)
  la a1, tiles
  addi a0, -8 * 8
  lli t0, 8
-
  ld t1, 0 (a0)
  addi a0, 8
  sd t1, 0 (a1)
  sd t1, moved - tiles (a1)
  addi t0, -1
  bnez t0,-
  addi a1, 8
  dsll32 t1, ppu_t0, 48 - 32
  sd t1, 0 (a1)
  sd t1, moved - tiles (a1)
  sd r0, 8 (a1)

next_part:
  la s8, starts
  addu t0, s8, a2
  lbu t0, amounts - starts (t0)
  sub t8, t0, t9          // move to the left by this
  beqz t8, part_done
  sll t2, a2, 1
  addu t1, s8, t2
  lhu a3, 0 (t1)
  lhu v1, 2 (t1)
  addu a3, t9             // first pixel and end, counted from the first tile
  addu v1, t9

// Four tiles at a time
  srl t4, a3, 5
  sll t0, t4, 3
  la a1, tiles
  addu a1, t0
  addiu a0, a1, moved - tiles
  addi t1, v1, -1
  srl t1, 5
  subu t4, t1, t4         // 8 bytes to change after the first ones
  bgtz t8,+
  andi a3, 0x1f
// To the right: the same as to the left from the tile before
  addi t8, 8
  addi a1, -2
+
  sll t1, 5
  subu v1, t1             // 1 to 32

// The pixels from a3 on, and those before v1
macro pixels_from(evaluate pixel, evaluate mask) {
  srl t0, {pixel}, 3
  sll t0, 4
  daddi t2, r0, -1
  dsrl t2, 16
  dsrlv t2, t0            // the tiles after it
  andi t1, {pixel}, 0b111
  lli t3, 0xff
  srlv t3, t1
  sll t1, t3, 8
  or t3, t1
  dsll32 t3, t3, 48 - 32
  dsrlv t3, t0
  or {mask}, t2, t3
}
  pixels_from(a3, a3)
  addi t0, v1, -32
  beqz t0,+
  daddi t2, r0, -1
  pixels_from(v1, t2)
  nor t2, r0
+
  move v1, t2

// The bits that come from the next tile
  lli t0, 8
  subu t0, t8
  lli s8, 0xff
  srlv s8, t0
  sll t1, s8, 8
  or s8, t1
  sll t1, s8, 16
  or s8, t1
  dsll32 t1, s8, 0
  dsll32 s8, s8, 0
  dsrl32 s8, s8, 0
  or s8, t1

next_tiles:
  ldl t2, 0 (a1)
  ldr t2, 7 (a1)
  ldl t3, 2 (a1)
  ldr t3, 9 (a1)
  lli t0, 8
  subu t0, t8
  dsllv t2, t8
  dsrlv t3, t0
  and t3, s8
  nor t1, s8, r0
  and t2, t1
  or t2, t3
  bnez t4,+
  ld t1, 0 (a0)
  and a3, v1
+
  xor t2, t1
  and t2, a3
  xor t1, t2
  sd t1, 0 (a0)
  daddi a3, r0, -1
  addi a1, 8
  addi a0, 8
  bnez t4, next_tiles
  addi t4, -1
part_done:
  bnez a2, next_part
  addi a2, -1

  ls_gp(lw a0, bg_pat_pos)
  la a1, moved
  addi a0, -8 * 8
  lli t0, 8
-
  ld t1, 0 (a1)
  addi a1, 8
  sd t1, 0 (a0)
  addi t0, -1
  bnez t0,-
  addi a0, 8
  lhu t1, 0 (a1)
  dsrl ppu_t0, 16
  dsll ppu_t0, 16
  jr ra
  or ppu_t0, t1
}
