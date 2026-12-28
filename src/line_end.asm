// The CPU finishes an instruction before the PPU gets its turn. A write can come after the end of the line
// while that end hasn't been handled yet. The address has to move to the next line before such a write.

// Returns 1 in t3 if the end of the line has passed. The tiles must be fetched up to now.
// t3: how much later than its cycle the write takes effect
// clobbers t0-t2
EndLine:
// All variants of FrameLoop go on with this instruction when the line is over
  lw t0, task_ras + ppu_task * 4 (r0)
  la t1, end_instruction
  lw t0, 0 (t0)
  lw t1, 0 (t1)
  bne t0, t1, line_goes_on
  ld t0, target_cycle (r0)
  ld t1, task_times + ppu_task * 8 (r0)
  dadd t0, cycle_balance
  dsub t0, t1
  dadd t0, t3
  bltz t0, line_goes_on
  lbu t0, line_rendering (r0)
  beqz t0, line_ended
  sb r0, line_rendering (r0)        // done, FrameLoop leaves it out

// The same steps as in FrameLoop
  addi t0, ppu_vaddr, 0b0001'0000'0000'0000
  andi t1, t0, 0b1000'0000'0000'0000
  beqz t1,+
  andi t1, ppu_vaddr, 0b11'1110'0000
  andi t2, ppu_vaddr, 0b1100'0001'1111
  lli t0, 29 << 5
  beq t0, t1,+
  xori t0, t2, 0b1000'0000'0000
  addi t1, 0b10'0000
  andi t1, 0b11'1110'0000
  or t0, t1, t2
+
  lhu t1, ppu_scroll (r0)
  andi t0, 0b111'1011'1110'0000
  andi t1, 0b000'0100'0001'1111
  or ppu_vaddr, t0, t1
line_ended:
  jr ra
  lli t3, 1
line_goes_on:
  jr ra
  lli t3, 0
end_instruction:
  lw t0, ppu_catchup_cb (r0)

macro after_line(name, target, evaluate delay) {
{name}:
  jal EndLine
  addi t3, r0, {delay} * ppu_div
  j {target}
  la_gp(ra, ppu_write_handler.done_restore_ra)
}
after_line(WriteCtrlAfterLine, PPU.WriteCtrl, -1)
after_line(WriteScrollAfterLine, PPU.WriteScroll, -1)
// The second write to $2006 changes the address a few dots late
constant address_delay(3)
WriteAddrAfterLine:
  jal EndLine
  addi t3, r0, address_delay * ppu_div
  lw t1, ppu_catchup_cb (r0)
  lbu t0, ppu_scroll_latch (r0)
  beqz t1, address_only
  lbu t2, ppu_mask (r0)
  beqz t0, address_only
  andi t2, 0b0001'1000
  beqz t2, address_only
  nop
// Inside a line. The tile that has begun stays, and the PPU steps to the next one from the new address
  jalr t1
  daddi cycle_balance, address_delay * ppu_div
  ld t0, target_cycle (r0)
  ls_gp(ld t1, ppu_catchup_current_cycle)
  dadd t0, cycle_balance
  dsub t0, t1, t0                   // what is left of the tile
  daddi t0, -1
  sltiu t1, t0, tile_pixels * ppu_div
  beqz t1, address_only
  daddi cycle_balance, -address_delay * ppu_div
  addi sp, 8
  jal PPU.WriteAddr
  sd t0, -8 (sp)
  ld t0, -8 (sp)
  addi sp, -8
  slti t0, 5 * ppu_div
  bnez t0,+
// The tile is in its first two dots, so its colors come from the new address
  srl t0, ppu_vaddr, 10
  andi t0, 0b11
  sll t0, 2
  lw t3, ppu_map + 8 * 4 (t0)
  andi t0, ppu_vaddr, 0b1100'0000'0000
  addu t3, t0
  srl t1, ppu_vaddr, 2
  andi t1, 0b111
  srl t2, ppu_vaddr, 4
  andi t2, 0b11'1000
  or t1, t2
  addu t3, t1
  lbu t3, 0x23c0 (t3)
  srl t1, ppu_vaddr, 4
  andi t1, 0b100
  srlv t3, t1
  andi t1, ppu_vaddr, 0b10
  srlv t3, t1
  andi t3, 0b11
  addi t0, r0, -0x100
  beq ppu_t1, t0, colors_written    // these were the last of 8 tiles
  ls_gp(lw t0, bg_atr_pos)
  dsrl ppu_t1, 2
  dsll ppu_t1, 2
  j +
  or ppu_t1, t3
colors_written:
  sb t3, -1 (t0)
+
  andi t0, ppu_vaddr, 0b1'1111
  addi t0, 1
  andi t1, t0, 0b10'0000
  sll t1, 10 - 5
  andi t0, 0b1'1111
  andi t2, ppu_vaddr, 0b111'1111'1110'0000
  or ppu_vaddr, t0, t2
  j ppu_write_handler.done_restore_ra
  xor ppu_vaddr, t1
address_only:
  j PPU.WriteAddr
  la_gp(ra, ppu_write_handler.done_restore_ra)
