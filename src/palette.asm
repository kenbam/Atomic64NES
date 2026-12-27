// Colors of the picture
//
// The PPU keeps the 32 colors of the moment as 16-bit pixels in working_rgb_palette. At the end of
// each line that follows a change, CommitLine records them together with the line number. A frame
// with one record is drawn by the prepared display list. A frame with more gets its own list from
// split_dlist.asm.

begin_low_page()
align(4)
palette_count:;   fill palette_buffers  // records of each frame
line_changes:             // these two together
palette_changed:; db 0
fine_x_changes:;  db 0  // number inside this line, see fine_scroll.asm
palette_buffer:;  db 0  // where the PPU records now, 0 to 3
align(4)
end_low_page()

begin_bss()
align(4)
palette_lut:; dw 0      // colors for the present emphasis bits
palette_color_mask:; db 0
palette_draw_buffer:; db 0  // the frame that gets drawn next
align(4)
end_bss()

scope Palette {
Init:
  sb r0, palette_buffer (r0)
  sw r0, palette_count (r0)
  lli t0, 1
  ls_gp(sb t0, palette_draw_buffer)
  lli t0, 0x3f
  ls_gp(sb t0, palette_color_mask)
  la t0, palette_lut_memory
  ls_gp(sw t0, palette_lut)

// Each emphasis bit darkens the other two color channels to 0.816.
// t1: emphasis, a0: color
  lli t1, 0
emphasis_loop:
  lli a0, 0
  la_gp(t2, rgb_palette_lut)
color_loop:
  lhu t3, 0 (t2)
  addi t2, 2
  srl a1, t3, 11          // red
  srl a2, t3, 6           // green
  andi a2, 0x1f
  srl a3, t3, 1           // blue
  andi a3, 0x1f
macro darken(evaluate bit, evaluate channel1, evaluate channel2) {
scope {#} {
  andi t4, t1, {bit}
  beqz t4, off
  lli t4, 209
  mult {channel1}, t4
  mflo {channel1}
  nop
  nop
  mult {channel2}, t4
  mflo {channel2}
  addi {channel1}, 128
  srl {channel1}, 8
  addi {channel2}, 128
  srl {channel2}, 8
off:
}
}
if {defined PAL_NES} {
  darken(1, a1, a3)       // green and red are swapped
  darken(2, a2, a3)
} else {
  darken(1, a2, a3)
  darken(2, a1, a3)
}
  darken(4, a1, a2)
if {defined LAB_CHECKING} {
// The lab compares numbers of colors, see docs/state-map.md
  sll a1, t1, 7
  sll a2, a0, 1
  or a1, a2
} else {
  sll a1, 11
  sll a2, 6
  sll a3, 1
  or a1, a2
  or a1, a3
}
  ori a1, 1
  sh a1, 0 (t0)
  addi t0, 2
  addi a0, 1
  slti t4, a0, 64
  bnez t4, color_loop
  nop
  addi t1, 1
  slti t4, t1, 8
  bnez t4, emphasis_loop
  nop
  jr ra
  nop

// Call before a write to PPUMASK that changes grayscale or emphasis.
// cpu_t0: new value
// clobbers t0-t4
ModeChanged:
  andi t0, cpu_t0, 1
  beqz t0,+
  lli t1, 0x3f
  lli t1, 0x30
+
  ls_gp(sb t1, palette_color_mask)
  andi t0, cpu_t0, 0b1110'0000
  sll t0, 2               // 128 bytes for each combination
  la t2, palette_lut_memory
  add t2, t0
  ls_gp(sw t2, palette_lut)

  la_gp(t3, palette_ram)
  la_gp(t4, working_rgb_palette)
-
  lbu t0, 0 (t3)
  and t0, t1
  sll t0, 1
  add t0, t2
  lhu t0, 0 (t0)
  andi a0, t3, 0b11       // palette_ram is aligned
  bnez a0,+
  addi t3, 1
  andi t0, 0xfffe         // transparent
+
  sh t0, 0 (t4)
  la_gp(a0, palette_ram + 32)
  bne t3, a0,-
  addi t4, 2
  lli t0, 1
  jr ra
  sb t0, palette_changed (r0)

// Before the first line
StartFrame:
  lbu t0, palette_buffer (r0)
  lli t1, 0x100
  sh t1, line_changes (r0) // new colors, no new fine scroll
  addi t0, 1
  andi t0, palette_buffers - 1
  sb t0, palette_buffer (r0)
  jr ra
  sb r0, palette_count (t0)

// Colors changed since the last record. They count from line cur_scanline on.
// clobbers t0-t4, a0
CommitLine:
  lbu t0, palette_buffer (r0)
  lbu t1, palette_count (t0)
  sb r0, palette_changed (r0)
  addi t2, t1, 1
  sb t2, palette_count (t0)

  sll t0, 8
  add t0, t1
  la t2, palette_lines
  add t2, t0
  lbu t3, cur_scanline (r0)
  bnez t1,+
  sb t3, 0 (t2)
  sb r0, 0 (t2)           // the first record is for the whole frame
+
  sll t0, 6
  la t2, palette_records
  add t2, t0
  la_gp(t0, working_rgb_palette)
evaluate rep_i(0)
while {rep_i} < 64 {
  ld t3, {rep_i} (t0)
  sd t3, {rep_i} (t2)
evaluate rep_i({rep_i}+8)
}
  jr ra
  nop
}
