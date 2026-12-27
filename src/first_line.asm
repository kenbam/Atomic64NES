// What the PPU task does only at the end of the line before line 0

begin_bss()
align(4)
first_line_ra:; dw 0
end_bss()

scope FirstLine: {
// The PPU copies the vertical scroll until dot 304 of this line, so a game can set it that late.
// Call with cycle_balance at the end of the sprite fetch.
constant dots_after_y_copy(idle_pixels + visible_pixels + idle_pixels + sprite_fetch_pixels - 304)
CopyY:
  ls_gp(sw ra, first_line_ra)
  daddi cycle_balance, -dots_after_y_copy * ppu_div
  bltz cycle_balance,+
  nop
  jal Scheduler.Yield
  nop
+
  daddi cycle_balance, dots_after_y_copy * ppu_div
  lbu t0, ppu_mask (r0)
  lhu t1, ppu_scroll (r0)
  andi t0, 0b1'1000
  beqz t0,+
  ls_gp(lw ra, first_line_ra)
  andi ppu_vaddr, 0b000'0100'0001'1111
  andi t1, 0b111'1011'1110'0000
  or ppu_vaddr, t1
+
  jr ra
  nop

// The first line of an odd frame starts one pixel earlier if rendering is on.
constant odd_skip_pixels(16)
OddSkip:
  ls_gp(sw ra, first_line_ra)
  lbu t1, odd_frame (r0)
  beqz t1,++
  nop
  daddi cycle_balance, odd_skip_pixels * ppu_div
  bltz cycle_balance,+
  nop
  jal Scheduler.Yield
  nop
+
  lbu t0, ppu_mask (r0)
  daddi cycle_balance, -odd_skip_pixels * ppu_div
  andi t0, 0b1'1000
  beqz t0,+
  nop
  daddi cycle_balance, -ppu_div
+
  ls_gp(lw ra, first_line_ra)
  jr ra
  nop
}
