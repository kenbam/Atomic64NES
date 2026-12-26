// Sprite 0 hit
//
// When a line with sprite 0 is set up, ppu_sp0_cycle gets the time at which its first pixel could
// hit. The background is compared when the CPU reads the status after that time, or at the end of
// the line.

begin_low_page()
align(8)
sp0_line_cycle:;    dd 0  // time at which pixel 0 of sprite 0 would hit on this line
sp0_bg_line_pos:;   dw 0  // where the background patterns of this line start
sp0_pattern:;       db 0  // solid pixels on this line, bit 7 is the left one
align(4)
end_low_page()

scope Sprite0 {
// Shifts the solid pixels of a background tile into the low byte of {out}.
// {tile}: number of the tile on this line
// t2: tiles fetched so far, t3: sp0_bg_line_pos
// The last incomplete group of 4 tiles is still in ppu_t0.
macro append_bg_tile(evaluate tile, evaluate out) {
scope {#} {
  subu t0, t2, {tile}
  blez t0, done
  lli t1, 0
  xor t1, t2, {tile}
  srl t1, 2
  beqz t1, in_register
  sll t1, {tile}, 1
  add t1, t3
  j done
  lhu t1, 0 (t1)
in_register:
  addi t0, -1
  sll t0, 4
  dsrlv t1, ppu_t0, t0
done:
  srl t0, t1, 8
  or t0, t1
  andi t0, 0xff
  sll {out}, 8
  or {out}, t0
}
}

// Sets the flag if sprite 0 has hit the background by time a0.
// The background must be fetched up to there.
// clobbers t0-t4, a1-a3
Check:
  lbu t0, ppu_mask (r0)
  daddi t1, r0, -1
  andi t0, 0b1'1000   // needs background and sprites
  xori t0, 0b1'1000
  bnez t0, no_hit
  ls_gp(lbu a1, oam + 3)  // sprite X

  lw t0, ppu_catchup_cb (r0)
  lli t1, bg_fetch_tiles-2
  bnez t0,+
  subu t2, t1, ppu_t2
  lli t2, bg_fetch_tiles-1
+
  lbu t0, chosen_fine_x_scroll (r0)
  lw t3, sp0_bg_line_pos (r0)
  add a2, a1, t0
  srl a3, a2, 3       // first tile below the sprite
  andi a2, 0b111      // pixels to skip in it
  append_bg_tile(a3, t4)
  addi a3, 1
  append_bg_tile(a3, t4)
  andi t4, 0xffff
  sllv t4, a2
  srl t4, 8
  lbu t0, sp0_pattern (r0)
  and t4, t0

// The left 8 pixels may be clipped
  lbu t0, ppu_mask (r0)
  subi t2, a1, 8
  andi t0, 0b110
  xori t0, 0b110
  beqz t0,+
  lli t0, 0xff
  bgez t2,+
  neg t2
  srlv t1, t0, t2
  and t4, t1
+
// No hit at X = 255
  subi t2, a1, 255 - 8
  blez t2,+
  andi t4, 0xff
  sllv t1, t0, t2
  and t4, t1
+
// Time of the first hit in t1
  ld t1, sp0_line_cycle (r0)
  bnez t4,+
  nop
// Look again later if part of the background was still missing
  daddi t0, t1, 16 * ppu_div
  dsub t0, a0
  bgtz t0, no_hit
  nop
  j no_hit
  daddi t1, r0, -1
+
-
  andi t0, t4, 0x80
  bnez t0,+
  sll t4, 1
  j -
  daddi t1, ppu_div
+
  dsub t0, a0, t1
  bltz t0, no_hit     // still to come
  lbu t0, ppu_status (r0)
  daddi t1, r0, -1
  ori t0, 0b0100'0000
  sb t0, ppu_status (r0)
no_hit:
  jr ra
  sd t1, ppu_sp0_cycle (r0)
}
