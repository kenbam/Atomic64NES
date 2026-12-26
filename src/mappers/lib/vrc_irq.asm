// The interrupt counter of Konami's VRC chips. It counts up from a latch, once per CPU cycle or
// once per 341/3 cycles, which is about a line. Nothing can read it, so only its end is scheduled.

constant vrc_irq_line(cpu_div * 341 / 3)

InitVrcIrq:
  ls_gp(sb r0, vrc_irq_latch)
  jr ra
  ls_gp(sb r0, vrc_irq_control)

// cpu_t0: bit 0: enable after acknowledge, bit 1: enable, bit 2: count cycles
WriteVrcIrqControl:
  irq_clear(intMapper, t0, t1)
  ls_gp(sb cpu_t0, vrc_irq_control)
  andi t0, cpu_t0, 0b010
  beqz t0, StopVrcIrq
  nop

StartVrcIrq:
  addi sp, 8
  sw ra, -8 (sp)
  jal VrcIrqTime
  la_gp(a1, VrcIrqRaise)
  lw ra, -8 (sp)
  addi sp, -8
  j Scheduler.ScheduleTaskFromNow // tail call
  lli a2, mapper_irq_task

StopVrcIrq:
  daddi t0, r0, -1 // never
  jr ra
  sd t0, task_times + mapper_irq_task * 8 (r0)

AcknowledgeVrcIrq:
  irq_clear(intMapper, t0, t1)
  ls_gp(lbu t0, vrc_irq_control)
  andi t1, t0, 0b001
  andi t2, t0, 0b010
  andi t0, 0b101
  sll t3, t1, 1
  or t0, t3
  beqz t1, StopVrcIrq
  ls_gp(sb t0, vrc_irq_control)
// It goes on counting if it was enabled
  beqz t2, StartVrcIrq
  nop
  jr ra
  nop

// Returns the time from the latch to the interrupt in a0. clobbers t0, t1
VrcIrqTime:
  ls_gp(lbu t0, vrc_irq_latch)
  lli a0, 0x100
  subu a0, t0
  ls_gp(lbu t1, vrc_irq_control)
  andi t1, 0b100
  bnez t1,+
  lli t0, cpu_div
  lli t0, vrc_irq_line
+
  mult a0, t0
  mflo a0
  jr ra
  nop

VrcIrqRaise:
  irq_raise(intMapper, t0, t1)
  jal VrcIrqTime
  nop
  jal Scheduler.Yield
  daddu cycle_balance, a0
  j VrcIrqRaise
  nop
