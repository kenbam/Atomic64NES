// The line counter of the MMC3. An overlay that uses it has to start with this, because the PPU
// calls it at a fixed address.

  ls_gp(lbu t0, mmc3_scanline_counter)
  bnez t0,+
  addi t0, -1
  ls_gp(lbu t0, mmc3_scanline_latch)
+
  bnez t0,+
  ls_gp(sb t0, mmc3_scanline_counter)
// Zero after counting or reloading, trigger IRQ
  ls_gp(lbu t1, mmc3_irq_enabled)
  beqz t1,+
  nop
  irq_raise(intMapper, t0, t1)
+
  jr ra
  nop
