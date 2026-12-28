// Writes to $2001. Turning the background off during a line hides it at once, also the last two tiles,
// which are fetched but not shown yet.
constant off_delay(0)
constant step_delay(0)
WriteMask:
// In: cpu_t0
  jal EndLine
  lli t3, 3 * ppu_div                // the picture goes on and off a few dots late
  andi t0, cpu_t0, 0b0001'1000
  bnez t3,+                         // this line's end has used it already
  sb t0, ppu_rendering (r0)
  sb t0, line_rendering (r0)
+
  jal StepOfTile
  nop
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
// Where the picture is on this line
  ld t0, target_cycle (r0)
  ls_gp(ld t1, ppu_catchup_current_cycle)
  dadd t0, cycle_balance
  dsub t0, t1
  daddi t1, t0, -3 * tile_pixels * ppu_div
  bgez t1, background_kept          // no line is being drawn
  lli t1, ppu_div
  div t0, t1
  lli t2, bg_fetch_tiles - 2
  subu t2, ppu_t2                   // tiles of this line so far
  sll t3, t2, 3
  addi t1, t3, off_delay - bg_prefetch_pixels
  mflo t0
  add t0, t1
  slti t1, t0, 256
  beqz t1, background_kept
  lbu t1, chosen_fine_x_scroll (r0)
  add t0, t1
  sub t0, t3, t0                    // so many pixels are fetched and not shown yet
  blez t0, background_kept
  slt t1, t3, t0
  beqz t1,+
  nop
  move t0, t3
+
// Ones for the pixels that stay, four tiles with the last one in the low bits
  addi t1, t0, -8
  bgtz t1,+
  daddi t4, r0, -1
  jal KeptPixels
  nop
  dsll t4, 16
  j mask_done
  or t4, t1
+
  addi t0, t1, -8
  bgtz t0,+
  nop
  jal KeptPixels
  move t0, t1
  dsll t4, 16
  or t4, t1
  j mask_done
  dsll t4, 16
+
  jal KeptPixels
  nop
  dsll t4, 16
  or t4, t1
  dsll32 t4, t4, 0
mask_done:

// The last tiles of an unfinished group are in ppu_t0, the others in memory
  andi t2, 0b11
  sll t2, 4
  ls_gp(lw t1, bg_pat_pos)
  dsrav t3, t4, t2
  ld t0, -8 (t1)
  and t0, t3
  sd t0, -8 (t1)
  daddi t0, r0, -1
  dsllv t0, t2
  or t4, t0
  and ppu_t0, t4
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

// The PPU steps to the next tile in the last dot of a tile, if it renders then. The core has counted the
// step when the tile began.
// clobbers t0-t2
StepOfTile:
  lw t1, ppu_catchup_cb (r0)
  lbu t0, ppu_mask (r0)
  beqz t1, step_right
  andi t0, 0b0001'1000
  sltu t0, r0, t0                   // 1: was on
  andi t1, cpu_t0, 0b0001'1000
  sltu t1, r0, t1
  sub t2, t1, t0                    // 1: goes on, -1: goes off
  beqz t2, step_right
  ld t0, target_cycle (r0)
  ls_gp(ld t1, ppu_catchup_current_cycle)
  dadd t0, cycle_balance
  dsub t0, t1, t0
  daddi t0, -step_delay * ppu_div - 1
  sltiu t0, tile_pixels * ppu_div
  beqz t0, step_right
  andi t0, ppu_vaddr, 0b1'1111
  add t0, t2
  andi t1, t0, 0b10'0000
  sll t1, 10 - 5
  andi t0, 0b1'1111
  andi t2, ppu_vaddr, 0b111'1111'1110'0000
  or ppu_vaddr, t0, t2
  xor ppu_vaddr, t1
step_right:
  jr ra
  nop

// Returns the bits of a tile in t1 that stay when its last t0 pixels, 1 to 8, go. Uses t0
KeptPixels:
  lli t1, 0xff
  sllv t1, t0
  andi t1, 0xff
  sll t0, t1, 8
  jr ra
  or t1, t0
