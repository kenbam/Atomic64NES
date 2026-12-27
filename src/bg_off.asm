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
  lhu t1, ppu_a12_mask (r0)         // cartridges that watch address line 12
  andi t2, t1, 0x8000
  beqz t2,+
  nop
  jal MMC3ScanlineCounter           // lib/mmc3_acclaim.asm
  lli t0, 3
  j sprites_not_seen
  nop
+
  andi t0, cpu_t0, 0b0001'1000
  beqz t0, sprites_not_seen
  nop
  beqz t1, sprites_not_seen
  lbu t0, ppu_mask (r0)
  andi t0, 0b0001'1000
  bnez t0, sprites_not_seen
  and t1, ppu_vaddr                 // the line has to be low before
  bnez t1, sprites_not_seen
  nop
  jal SeeSprites
  nop
sprites_not_seen:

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

// Turning the picture on while the sprites of the next line are fetched. FrameLoop looked before that
// and didn't count this line for the MMC3.
SeeSprites:
  addi sp, 8
  sw ra, -8 (sp)
  jal SpritePhase
  nop
  lw ra, -8 (sp)
  daddi t0, -(bg_dummy_nt_pixels + 1) * ppu_div  // the last pattern of the last sprite
  bltz t0, sprites_seen
  addi sp, -8
  lbu t1, ppu_ctrl (r0)
  srl t1, 3
  andi t1, 0b111
  lli t0, mmc3_sprites_high
  srlv t0, t1
  andi t0, 1
  beqz t0, sprites_seen
  nop
  j MMC3ScanlineCounter
  nop
sprites_seen:
  jr ra
  nop

// Returns how many cycles the fetches of the sprites still last, or a negative number at other times.
// clobbers t0-t2
SpritePhase:
// All variants of FrameLoop with this counter wait here while the sprites are fetched
  lw t0, task_ras + ppu_task * 4 (r0)
  la t1, sprites_instructions
  ld t1, 0 (t1)
  lw t2, 0 (t0)
  lwu t0, 4 (t0)
  dsll32 t2, t2, 0
  or t0, t2
  bne t0, t1,+
  ld t0, task_times + ppu_task * 8 (r0)
  ld t1, target_cycle (r0)
  dadd t1, cycle_balance
  jr ra
  dsub t0, t1
+
  jr ra
  addi t0, r0, -1

align(8)
sprites_instructions:
  lbu t0, ppu_mask (r0)
  lbu t1, ppu_ctrl (r0)
