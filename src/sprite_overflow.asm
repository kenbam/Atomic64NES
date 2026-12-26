// Sprite overflow flag, with the mistake of the hardware: once 8 sprites are found on a line,
// the search for a ninth one also moves through the bytes of the entries.

begin_low_page()
align(8)
ppu_overflow_cycle:; dd 0  // the flag gets set at this time, -1 for never
end_low_page()

// Called when line cur_scanline is set up, which is during the line before it.
// Looks at the line after it, whose sprites are searched during cur_scanline.
// t9: sprite height, kept
// clobbers t0-t4, a0-a3
scope SpriteOverflow: {
  lbu a3, cur_scanline (r0)
  addi t0, a3, -240
  bgez t0, none
  la_gp(t0, num_sprites_line + 1)
  add t0, a3
  lbu t0, 0 (t0)
  lbu t1, ppu_status (r0)
  addi t0, -8
  bltz t0, none
  andi t1, 0b0010'0000
  bnez t1, none
  ld t1, ppu_overflow_cycle (r0)
  bgez t1, none       // an earlier line of this frame has set it

// Go on after the eighth sprite
  sll t0, a3, 3
  la_gp(t1, sprites_line + 8 + 7)
  add t0, t1
  lbu a0, 0 (t0)
  la_gp(a1, oam)
  lli a2, 0           // byte in the entry
  addi a0, 1
-
  addi t0, a0, -64
  beqz t0, none
  sll t1, a0, 2
  add t1, a2
  add t1, a1
  lbu t1, 0 (t1)
  addi a0, 1
  addi a2, 1
  subu t1, a3, t1     // cur_scanline - Y
  sltu t1, t1, t9
  beqz t1,-
  andi a2, 0b11

// The search starts at pixel 65 and takes 8 pixels for each of the first 8 sprites, 2 for each
// other one. The line starts bg_prefetch_pixels + bg_dummy_nt_pixels - idle_pixels from here.
  sll t0, a0, 1
  addi t0, bg_prefetch_pixels + bg_dummy_nt_pixels - idle_pixels + 65 + (8 - 2) * 8
  ppu_mul(t0, t1)
  ld t1, target_cycle (r0)
  dadd t1, cycle_balance
  dadd t1, t0
  jr ra
  sd t1, ppu_overflow_cycle (r0)
none:
  jr ra
  nop
}
