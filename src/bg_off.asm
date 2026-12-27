// Writes to $2001. Turning the background off during a line hides it at once, also the last two tiles,
// which are fetched but not shown yet.
WriteMask:
// In: cpu_t0
  jal EndLine
  lli t3, 3 * ppu_div                // the picture goes on and off a few dots late
  andi t0, cpu_t0, 0b0001'1000
  bnez t3,+                         // this line's end has used it already
  sb t0, ppu_rendering (r0)
  sb t0, line_rendering (r0)
+
  lbu t0, ppu_mask (r0)
  nor t1, cpu_t0, r0
  and t0, t1
  andi t0, 0b1000
  beqz t0, background_kept
  lw t1, ppu_catchup_cb (r0)
  beqz t1, background_kept          // no tiles are being fetched
  lli t0, bg_fetch_tiles - 2
  subu t0, ppu_t2                   // tiles of this line so far
  sltiu t1, t0, 2
  bnez t1, background_kept
  andi t0, 0b11                     // and how many of them are in ppu_t0

  dsrl32 t1, ppu_t0, 0
  dsll32 t1, t1, 0
  bnez t0,+
  addi t0, -1
// Both are in memory
  ls_gp(lw t1, bg_pat_pos)
  sw r0, -4 (t1)
  j ppu_write_handler.reg1
  la_gp(ra, ppu_write_handler.done_restore_ra)
+
  bnez t0,+
  nop
// One is in memory
  ls_gp(lw t0, bg_pat_pos)
  sh r0, -2 (t0)
  dsrl t1, ppu_t0, 16
  dsll t1, 16
+
  move ppu_t0, t1
background_kept:
  j ppu_write_handler.reg1
  la_gp(ra, ppu_write_handler.done_restore_ra)
