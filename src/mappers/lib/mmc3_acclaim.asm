// Acclaim's version of the MMC3 (submapper 3 in the header). It counts when address line 12 falls, and
// only every eighth time. The eight sprites of a line are eight times, so it also counts lines, but the
// moment depends on how often the line fell since the game wrote to $C001.
//
// PatchAcclaim puts a jump to AcclaimCounter in front of the ordinary counter.

begin_bss()
acclaim_edges:;          db 0  // since the write to $C001, modulo 8
acclaim_counter_before:; db 0  // the counter before this line
acclaim_raised:;         db 0  // this line raised the interrupt
align(4)
end_bss()

constant acclaim_line(1)       // FrameLoop: a line's sprites begin. The other two are in ppu.asm and bg_off.asm
constant acclaim_edge(2)       // $2006 raised the line
constant acclaim_mask(3)       // $2001 is about to change
constant acclaim_flag(0x8000)  // in ppu_a12_mask

// Both instructions have to be in the cache line that is written back and invalidated
if (MMC3ScanlineCounter & (DCACHE_LINE-1)) > DCACHE_LINE - 8 {
  error "MMC3ScanlineCounter is cut by the end of a cache line"
}
PatchAcclaim:
  ls_gp(lbu t0, flags7)
  ls_gp(lbu t1, nes_header + 8)
  andi t0, 0b1100
  addi t0, -0b1000                 // NES 2.0
  bnez t0, acclaim_no
  srl t1, 4
  addi t1, -3
  bnez t1, acclaim_no
  la_gp(t1, MMC3ScanlineCounter)
  la_gp(t0, AcclaimCounter)
  sll t0, 4
  srl t0, 6
  lui t2, 0x0800                   // j
  or t0, t2
  sw t0, 0 (t1)
  sw r0, 4 (t1)
  cache data_hit_write_back, 0 (t1)
  cache inst_hit_invalidate, 0 (t1)
  la_gp(t0, AcclaimReload)
  ls_gp(sw t0, mmc3_jump_table + 5 * 4)
  lli t0, 0x1000 | acclaim_flag
  sh t0, ppu_a12_mask (r0)
  ls_gp(sb r0, acclaim_edges)
acclaim_no:
  jr ra
  nop

// t0: who calls. Clobbers t0-t3.
AcclaimCounter:
  addi t0, -acclaim_line
  bnez t0, acclaim_not_line
  ls_gp(lbu t3, acclaim_edges)
// The first of the eight falls comes 4 dots later
  ls_gp(lbu t1, mmc3_scanline_counter)
  ls_gp(sb r0, acclaim_raised)
  ls_gp(sb t1, acclaim_counter_before)
  subu t0, r0, t3
  andi t0, 0b111
  sll t0, 3
  addi t0, 4
  lli t1, ppu_div
  multu t0, t1
  j acclaim_clock
  mflo t2

acclaim_not_line:
  addi t0, acclaim_line - acclaim_edge
  bnez t0, AcclaimMask
  nop
AcclaimEdge:
  ls_gp(lbu t3, acclaim_edges)
  addi t1, t3, 1
  andi t1, 0b111
  ls_gp(sb t1, acclaim_edges)
  bnez t3, acclaim_counted
  lli t2, 0

// t2: cycles from now
acclaim_clock:
  ls_gp(lbu t0, mmc3_scanline_counter)
  bnez t0,+
  addi t0, -1
  ls_gp(lbu t0, mmc3_scanline_latch)
+
  bnez t0, acclaim_counted
  ls_gp(sb t0, mmc3_scanline_counter)
  ls_gp(lbu t1, mmc3_irq_enabled)
  beqz t1, acclaim_counted
  nop
  dadd cycle_balance, t2
  irq_raise(intMapper, t0, t1)
  dsub cycle_balance, t2
  lli t0, 1
  ls_gp(sb t0, acclaim_raised)
acclaim_counted:
  jr ra
  nop

// The game writes to $C001
AcclaimReload:
  ls_gp(sb r0, mmc3_scanline_counter)
  ls_gp(sb r0, acclaim_edges)
  andi t0, ppu_vaddr, 0x1000
  beqz t0, acclaim_counted
  nop
  addi sp, 8
  sw ra, -8 (sp)
  jal AcclaimDrawing
  nop
  lw ra, -8 (sp)
// The line is high until the PPU draws again
  beqz t0, AcclaimEdge
  addi sp, -8
  jr ra
  nop

// t0: 1 while the PPU reads patterns
AcclaimDrawing:
  lbu t0, ppu_mask (r0)
  andi t0, 0b0001'1000
  beqz t0, acclaim_not_drawing
  ld t0, target_cycle (r0)
  ld t1, ppu_vblank_cycle (r0)
  dadd t0, cycle_balance
  dsub t0, t1
  la t1, vblank_lines * (scanline_pixels * ppu_div)
  dsub t0, t1
  bgez t0,+
  lli t0, 1
acclaim_not_drawing:
  lli t0, 0
+
  jr ra
  nop

// cpu_t0: new value of $2001
AcclaimMask:
  lbu t0, ppu_mask (r0)
  andi t1, cpu_t0, 0b0001'1000
  andi t0, 0b0001'1000
  sltu t0, r0, t0
  sltu t1, r0, t1
  beq t0, t1, acclaim_counted
  nop
  addi sp, 16
  sw ra, -16 (sp)
  jal SpritePhase
  sw t1, -8 (sp)
  lw t1, -8 (sp)
  bltz t0, acclaim_between
  ls_gp(lbu t3, acclaim_edges)
// Only with the sprites in the upper half does the line rise for each of them
  lbu t2, ppu_ctrl (r0)
  srl t2, 3
  andi t2, 0b111
  lli t3, mmc3_sprites_high
  srlv t2, t3, t2
  andi t2, 1
  beqz t2, acclaim_mask_done
  ls_gp(lbu t3, acclaim_edges)
  bnez t1, acclaim_goes_on
  nop

// Off: t2 falls have passed and t1 rises
  addi t1, t0, 6 * ppu_div
  lli t2, 8 * ppu_div
  divu t1, t2
  mflo t1
  nop
  addi t0, 2 * ppu_div
  divu t0, t2
  mflo t0
  sltu t0, t0, t1                  // the line is high now
  lli t2, 8
  subu t2, t1
  andi t1, ppu_vaddr, 0x1000
  sltu t1, r0, t1                  // or it goes high with the address
  or t0, t1
  addu t2, t0
  addu t0, t3, t2
  andi t0, 0b111
  ls_gp(sb t0, acclaim_edges)
  subu t0, r0, t3
  andi t0, 0b111                   // this one was to count
  sltu t0, t0, t2
  bnez t0, acclaim_mask_done
  ls_gp(lbu t0, acclaim_counter_before)
  ls_gp(lbu t1, acclaim_raised)
  ls_gp(sb t0, mmc3_scanline_counter)
  beqz t1, acclaim_mask_done
  nop
  irq_clear(intMapper, t0, t1)
  j acclaim_mask_done
  nop

// On: t1 falls are left
acclaim_goes_on:
  ls_gp(lbu t2, mmc3_scanline_counter)
  ls_gp(sb r0, acclaim_raised)
  ls_gp(sb t2, acclaim_counter_before)
  addi t1, t0, 6 * ppu_div
  lli t2, 8 * ppu_div
  divu t1, t2
  mflo t1
  addu t2, t3, t1
  andi t2, 0b111
  ls_gp(sb t2, acclaim_edges)
  subu t2, r0, t3
  andi t2, 0b111                   // this one counts
  subu t1, t2
  addi t1, -1                      // and so many come after it
  bltz t1, acclaim_mask_done
  lli t2, 8 * ppu_div
  multu t1, t2
  mflo t1
  addi t2, t0, ppu_div
  subu t2, t1
  jal acclaim_clock
  nop
acclaim_mask_done:
  lw ra, -16 (sp)
  jr ra
  addi sp, -16

// Not during sprites. Turning the picture off puts the address on the line.
acclaim_between:
  bnez t1, acclaim_mask_done
  andi t0, ppu_vaddr, 0x1000
  beqz t0, acclaim_mask_done
  nop
  jal AcclaimDrawing
  nop
  beqz t0, acclaim_mask_done
  nop
  jal AcclaimEdge
  nop
  j acclaim_mask_done
  nop
