// The reset button of the NES. Memory, pictures and the board keep their state.

scope Reset: {
// From the menu
Request:
  lli t0, 1
  jr ra
  ls_gp(sb t0, reset_requested)

// Every frame, until the CPU has noticed
Frame:
  ls_gp(lbu t0, reset_requested)
  beqz t0,+
  nop
  sd r0, nmi_time (r0)      // long ago
  sb t0, nmi_pending (r0)
+
  jr ra
  nop

macro write_register(evaluate address) {
  lw t0, cpu_write_map + {address} / 256 * 4 (r0)
  lli cpu_t1, {address}
  jalr t0
  nop
}

// The CPU comes here instead of taking an NMI
Take:
  sb r0, nmi_pending (r0)
  ls_gp(sb r0, reset_requested)
  lbu t0, cpu_stack (r0)
  addi t0, -3
  sb t0, cpu_stack (r0)
  lbu t0, cpu_flags (r0)
  ori t0, flagI
  sb t0, cpu_flags (r0)
  sb r0, irq_active (r0)

  lli cpu_t0, 0
  write_register(0x4015)
  ls_gp(lbu t0, apu_irqs)
  andi t0, 0b1011'1111
  ls_gp(sb t0, apu_irqs)
  irq_clear(intAPUFrame, t0, t1)
  daddi cycle_balance, 3 * cpu_div
  ls_gp(lbu cpu_t0, apu_frame_mode)
  write_register(0x4017)
  lli cpu_t0, 0
  write_register(0x2001)
  lli cpu_t0, 0
  write_register(0x2000)
  sh r0, ppu_scroll (r0)
  sb r0, ppu_fine_x_scroll (r0)
  sb r0, ppu_scroll_latch (r0)
  sb r0, ppu_read_buffer (r0)

  daddi cycle_balance, 11 * cpu_div  // 9 to 12 cycles after the write to $4017
  jal ResetCPU
  nop
  j FetchOpcode
  nop
}
