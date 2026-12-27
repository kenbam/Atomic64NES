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
after_line(WriteAddrAfterLine, PPU.WriteAddr, 3)
