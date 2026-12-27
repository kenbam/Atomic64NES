// After each read or write of $2007. While the PPU draws, the address moves one tile to the right and
// one line down, whatever the step in $2000 is. Some games move a split by a line that way.
// t1: old address, ppu_vaddr: the one after an ordinary step
DataAccessed:
  lbu t2, ppu_mask (r0)
  ld t0, target_cycle (r0)
  andi t2, 0b0001'1000
  beqz t2, data_not_drawing
  ld t2, ppu_vblank_cycle (r0)
  dadd t0, cycle_balance
  dsub t0, t2                       // since vertical blank began
  la t2, vblank_lines * (scanline_pixels * ppu_div)
  dsub t0, t2
  bltz t0, data_not_drawing
  lui t2, (241 * scanline_pixels * ppu_div) >> 16
  ori t2, (241 * scanline_pixels * ppu_div) & 0xffff
  dsub t0, t2
  bltz t0, data_drawing
  nop
data_not_drawing:
  j PPU.AddressChanged
  nop

data_drawing:
  andi ppu_vaddr, t1, 0x7fff
// The part of the line before still has the old address
  lw t0, ppu_catchup_cb (r0)
  addi sp, 16
  beqz t0,+
  sw ra, -16 (sp)
  sw a3, -12 (sp)
  jalr t0
  sw cpu_t1, -8 (sp)
  lw a3, -12 (sp)
  lw cpu_t1, -8 (sp)
+
  jal EndLine
  lli t3, 0
  lw ra, -16 (sp)
  addi sp, -16

  andi t0, ppu_vaddr, 0b1'1111
  addi t0, -31
  bnez t0,+
  addi t1, ppu_vaddr, 1
  xori t1, ppu_vaddr, 0b100'0001'1111
+
  addi t0, t1, 0b0001'0000'0000'0000
  andi t2, t0, 0b1000'0000'0000'0000
  beqz t2, data_moved
  andi t1, 0b1111'1111'1111
  addi t0, t1, 0b10'0000
  andi t0, 0b11'1110'0000
  andi t1, 0b1100'0001'1111
  lli t2, 0b11'1100'0000
  bne t0, t2, data_moved
  or t0, t1
  xori t0, t1, 0b1000'0000'0000
data_moved:
  jr ra
  move ppu_vaddr, t0
