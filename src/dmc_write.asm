// The DMA for the sample channel can't stop the CPU at a write. It waits, and as it reads only at
// every second cycle, one cycle of waiting shortens the stop by one, and two don't change it.
//
// t0: time up to which the CPU has run. Returns the length of the stop in t3.
// Uses t1, t2, t4.
scope WaitForWrite: {
  ld t1, dmc_stop_start (r0)
  lw t4, task_ras + cpu_inst_task * 4 (r0)
  dsub t1, t0
  daddi t1, -cpu_div              // 0: the CPU stops before its next cycle, < 0: it is ahead
  la t2, next_writes
  beqz t1, search
  daddi t1, cpu_div
  la t2, last_wrote
  beqz t1, search
  daddi t1, 2 * cpu_div
  bnez t1, done
  lli t3, 4 * cpu_div
  la t2, interrupt_pushed

search:
  lw t3, 0 (t2)
  beqz t3, done
  lli t3, 4 * cpu_div
  lw t3, 0 (t2)
  bne t3, t4, search
  addiu t2, 4

  lli t3, 3 * cpu_div
  la t1, end_of_next_writes
  sltu t1, t2, t1
  beqz t1, done
  ld t1, dmc_stop_start (r0)
  daddi t1, -cpu_div              // for stopped_here
  sd t1, dmc_stop_start (r0)
done:
  jr ra
  nop

// Where the CPU goes on when it stopped before a single write or the second of two
next_writes:
  dw before_write_abs, before_write_absx, before_write_absy, before_write_iy, before_write_ix
  dw addr_rw_abs.second_write, addr_rw_abs.second_write_io, before_write_sh, jsr_pushed_high
  dw APU.WriteP1_1
  dw APU.WriteP2_1
  dw APU.WriteP1TimerLow
  dw APU.WriteP2TimerLow
  dw APU.WriteTriTimerLow
  dw APU.WriteNoisePeriod
  dw APU.WriteDMCFlags
  dw APU.WriteDMCLoad
  dw APU.WriteDMCSampleAddr
  dw APU.WriteDMCSampleLength
  dw APU.WriteEnable
  dw APU.WriteFrameCounter
  dw APU.WriteP1Length
  dw APU.WriteP2Length
  dw APU.WriteTriLength
  dw APU.WriteNoiseLength
  dw APU.Write_0
  dw 0
end_of_next_writes:
// and after a write
last_wrote:
  dw wrote_last, jsr_pushed_low
interrupt_pushed:
  dw pushed_for_nmi, pushed_for_irq, pushed_for_brk, 0
}
