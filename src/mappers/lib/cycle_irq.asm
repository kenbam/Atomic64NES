// A 16-bit counter that goes down by one per CPU cycle and raises an interrupt at its end.

InitCycleIrq:
  ls_gp(sh r0, cycle_irq_latch)
  jr ra
  ls_gp(sh r0, cycle_irq_count)

// a0: cycles until the interrupt
StartCycleIrq:
  cpu_mul(a0, t0)
  la_gp(a1, CycleIrqRaise)
  j Scheduler.ScheduleTaskFromNow // tail call
  lli a2, mapper_irq_task

StopCycleIrq:
  daddi t0, r0, -1 // never
  jr ra
  sd t0, task_times + mapper_irq_task * 8 (r0)

// Cycles left in v1, 0 if it does not run. clobbers t0, t1
CycleIrqLeft:
  ld t0, task_times + mapper_irq_task * 8 (r0)
  bltz t0, cycle_irq_stopped
  lli v1, 0
  ld t1, target_cycle (r0)
  daddu t1, cycle_balance
  dsubu t0, t1
  lli t1, cpu_div
  ddivu t0, t1
  mflo v1
cycle_irq_stopped:
  jr ra
  nop

CycleIrqRaise:
  irq_raise(intMapper, t0, t1)
  j Scheduler.FinishTask
  nop
