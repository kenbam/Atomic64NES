// Interrupt lines of the 6502 and the moment at which it looks at them.
//
// The CPU decides at the start of the last cycle of an instruction. An interrupt that was raised
// earlier than that is taken, one that was raised later waits for the next instruction. Every
// source therefore records when it raised its line.

// Sources of IRQ
constant intAPUFrame(0x01)
constant intMapper(0x02)
constant intDMC(0x04)

begin_low_page()
align(8)
irq_time:;        dd 0  // when the IRQ line went active
nmi_time:;        dd 0  // when NMI was raised
stolen_until:;    dd 0  // the instruction that ends here was stopped by OAM DMA...
stolen_cycles:;   dd 0  // ...for so long
dmc_stopped_until:; dd 0  // end of the last DMA for the sample channel
dmc_stop_start:;    dd 0  // and the end of its first cycle

// Sets {out} to 0 when the access of this moment is the one at which a DMA for the sample channel
// stopped the CPU. {now} gets the time.
macro stopped_here(out, now, tmp) {
  ld {now}, target_cycle (r0)
  ld {out}, dmc_stopped_until (r0)
  dadd {now}, cycle_balance
  bne {out}, {now}, stopped_here_done{#}
  ld {tmp}, dmc_stop_start (r0)
  daddi {tmp}, 3 * cpu_div
  dsub {out}, {now}, {tmp}
stopped_here_done{#}:
}

// The CPU loop reads these two together as a dh
interrupt_pending:
irq_active:;      db 0  // irq_pending while the I flag is clear, otherwise 0
nmi_pending:;     db 0

irq_pending:;     db 0  // sources that hold the IRQ line now
align(4)
end_low_page()

// These have no branches, so they can stand between a branch and its anonymous label.
macro irq_raise(evaluate source, evaluate tmp1, evaluate tmp2) {
  ld {tmp2}, target_cycle (r0)
  lbu {tmp1}, irq_pending (r0)
  dadd {tmp2}, cycle_balance
  ori {tmp1}, {source}
  sd {tmp2}, irq_time (r0)
  sb {tmp1}, irq_pending (r0)
  lbu {tmp2}, cpu_flags (r0)
  irq_mask({tmp1}, {tmp2})
}

macro irq_clear(evaluate source, evaluate tmp1, evaluate tmp2) {
  lbu {tmp1}, irq_pending (r0)
  lbu {tmp2}, irq_active (r0)
  andi {tmp1}, {source}^0xff
  and {tmp2}, {tmp1}
  sb {tmp1}, irq_pending (r0)
  sb {tmp2}, irq_active (r0)
}

// Call after the I flag changed. {flags} holds the new flags and is kept.
macro irq_mask_changed(evaluate flags, evaluate tmp1, evaluate tmp2) {
  lbu {tmp1}, irq_pending (r0)
  move {tmp2}, {flags}
  irq_mask({tmp1}, {tmp2})
}

// irq_active = I flag set ? 0 : {pending}
macro irq_mask(evaluate pending, evaluate flags) {
  andi {flags}, flagI
  sltiu {flags}, 1
  subu {flags}, r0, {flags}
  and {pending}, {flags}
  sb {pending}, irq_active (r0)
}
