// CPU assorted I/O (0x4000-0x4018, has to handle up to 0x6000)

//define LOG_IO_READ()
//define LOG_IO_WRITE()

begin_bss()
align(4)
length_write_handler:; dw 0
length_write_ra:; dw 0
joy:
  dw 0, 0

align(2)
joy_shift:
  dh 0, 0

joy_present:
  db 0,0

joy_strobe:
  db 0

align(4)
end_bss()

io_read_handler:
  sw ra, cpu_rw_handler_ra (r0)
// cpu_t1: address
// return value in cpu_t1

if {defined LOG_IO_READ} {

  jal PrintStr0
  la_gp(a0, io_read_msg)

  move a0, cpu_t1
  jal PrintHex
  lli a1, 4
}

  subi t0, cpu_t1, 0x4015
  bnez t0, not_read_4015
  nop

  //jal Scheduler.YieldFromCPU
  //nop

  jal APU.ReadStatus
  la_gp(ra, io_read_done)

not_read_4015:
  subi t0, cpu_t1, 0x4016
  bnez t0, not_read_4016
  move t2, gp

read_joy:
  ls_gp(lbu t0, joy_strobe)
  lhu t1, joy_shift - gp_base (t2)

  stopped_here(t3, t4, a0)
  bnez t3, joy_read_once
  nop
// A DMA for the sample channel that stops the CPU at this read repeats it, and a bit gets lost
  bnez t0, joy_read_once
  nop
  sll t1, 1
  ori t1, 1
joy_read_once:
  bnez t0,+
  srl cpu_t1, t1, 15
  sll t1, 1
  ori t1, 1
  sh t1, joy_shift - gp_base (t2)
+
// The upper bits are what was last on the bus: the high byte of the address, as in ?? 16 40, or
// the byte of the sample. Required for at least Mad Max.
  bnez t3,+
  lli t0, 0x40
  ls_gp(lbu t0, apu_dmc_last_byte)
  andi t0, 0b1110'0000
+
  j io_read_done
  or cpu_t1, t0

not_read_4016:
  subi t0, cpu_t1, 0x4017
  beqz t0, read_joy
  addi t2, 2

// Nothing here answers. The last byte on the bus was the high address byte.
  srl cpu_t1, 8

io_read_done:

if {defined LOG_IO_READ} {
  jal PrintStr0
  la_gp(a0, val_msg)

  move a0, cpu_t1
  jal PrintHex
  lli a1, 2

  jal PrintStr0
  la_gp(a0, cycle_msg)

  ld a0, target_cycle (r0)
  jal PrintDec
  daddu a0, cycle_balance

  jal NewlineAndFlushDebug
  nop

}

  lw ra, cpu_rw_handler_ra (r0)
  jr ra
  nop

io_write_handler:
// cpu_t0: value
// cpu_t1: address

if {defined LOG_IO_WRITE} {
  sw ra, cpu_rw_handler_ra (r0)

if 1 == 1 {
  lli t0, 0x4015
  beq t0, cpu_t1,+
  andi t0, cpu_t1, 0xfffc
  subi t0, 0x4010
  bnez t0,++
  nop
+
}

  jal PrintStr0
  la_gp(a0, io_write_msg)

  move a0, cpu_t1
  jal PrintHex
  lli a1, 4

  jal PrintStr0
  la_gp(a0, val_msg)

  move a0, cpu_t0
  jal PrintHex
  lli a1, 2

  jal PrintStr0
  la_gp(a0, cycle_msg)

  ld a0, target_cycle (r0)
  jal PrintDec
  daddu a0, cycle_balance

  jal NewlineAndFlushDebug
  nop

+
  lw ra, cpu_rw_handler_ra (r0)
}

  andi t0, cpu_t1, 0xffff^(0x401f)
  bnez t0, io_write_done_no_load_ra
if {defined LAB} {
  andi t0, cpu_t1, 0x1f
  subi t1, t0, 0x18
  bgez t1,+
  add t0, gp
  sb cpu_t0, lab_audio_regs - gp_base (t0)
+
}
  andi t0, cpu_t1, 0x1f
  sll t0, 2
  add t0, gp
  lw t0, io_write_jump_table - gp_base (t0)
  sw ra, cpu_rw_handler_ra (r0)
  jr t0
  la_gp(ra, io_write_done)

macro io_write_label(evaluate addr) {
io_write_{addr}:
}

macro io_write_constant(evaluate addr, v) {
constant io_write_{addr}({v})
}

// TODO Probably not all these yields are needed? The idea
// is to give the APU a chance to catch up before the write,
// but there are likely to be quite a few of these in succession.
io_write_label(0x4000)
io_write_label(0x4004)
io_write_label(0x4008)
io_write_label(0x400c)
  j WriteLengthRegister
  la_gp(t2, APU.Write_0)

io_write_label(0x4001)
  j Scheduler.YieldFromCPU
  la_gp(ra, APU.WriteP1_1)
io_write_label(0x4005)
  j Scheduler.YieldFromCPU
  la_gp(ra, APU.WriteP2_1)
io_write_constant(0x4009, io_write_done)
io_write_constant(0x400d, io_write_done)

io_write_label(0x4002)
  j Scheduler.YieldFromCPU
  la_gp(ra, APU.WriteP1TimerLow)
io_write_label(0x4006)
  j Scheduler.YieldFromCPU
  la_gp(ra, APU.WriteP2TimerLow)
io_write_label(0x400a)
  j Scheduler.YieldFromCPU
  la_gp(ra, APU.WriteTriTimerLow)
io_write_label(0x400e)
  j Scheduler.YieldFromCPU
  la_gp(ra, APU.WriteNoisePeriod)

io_write_label(0x4003)
  j WriteLengthRegister
  la_gp(t2, APU.WriteP1Length)
io_write_label(0x4007)
  j WriteLengthRegister
  la_gp(t2, APU.WriteP2Length)
io_write_label(0x400b)
  j WriteLengthRegister
  la_gp(t2, APU.WriteTriLength)
io_write_label(0x400f)
  j WriteLengthRegister
  la_gp(t2, APU.WriteNoiseLength)

io_write_label(0x4010)
  j Scheduler.YieldFromCPU
  la_gp(ra, APU.WriteDMCFlags)
io_write_label(0x4011)
  j Scheduler.YieldFromCPU
  la_gp(ra, APU.WriteDMCLoad)
io_write_label(0x4012)
  j Scheduler.YieldFromCPU
  la_gp(ra, APU.WriteDMCSampleAddr)
io_write_label(0x4013)
  j Scheduler.YieldFromCPU
  la_gp(ra, APU.WriteDMCSampleLength)

io_write_label(0x4014)
// Stops the CPU for 513 cycles, or 514 if it has to wait for an even one
  stopped_here(t3, t4, a0)
  bnez t3,+
  nop
  daddi cycle_balance, -2 * cpu_div // one DMA stops the CPU for both
+
  ld t0, target_cycle (r0)
  lli t2, 513 * cpu_div
  dadd t0, cycle_balance
  andi t1, t0, cpu_div & (0 - cpu_div)
  beqz t1,+
  nop
  lli t2, 514 * cpu_div
+
  dadd cycle_balance, t2
  dadd t0, t2
  daddi t0, cpu_div
  sd t0, stolen_until (r0)
  sd t2, stolen_cycles (r0)
  jal PPU.OAMDMA
  la_gp(ra, io_write_done)

io_write_label(0x4015)
  j Scheduler.YieldFromCPU
  la_gp(ra, APU.WriteEnable)

io_write_label(0x4016)
  andi t0, cpu_t0, 1
  ls_gp(lbu t1, joy_strobe)
  ls_gp(sb t0, joy_strobe)
if {defined LAB} {
  bnez t0,+
  nop
  beqz t1, io_write_done
  nop
  jal Lab.Poll
  la_gp(ra, io_write_done)
+
} else {
  beqz t0, io_write_done
  nop
}

  ls_gp(lbu t0, joy_present + 0)
  ls_gp(lbu a0, joy + 0*4+0)
  beqzl t0,+
  lli a0, 0
  ls_gp(lb a1, joy + 0*4+2)
  jal calculate_joy
  ls_gp(lb a2, joy + 0*4+3)
+
  ls_gp(sh a0, joy_shift + 0*2)

  ls_gp(lbu t0, joy_present + 1)
  ls_gp(lbu a0, joy + 1*4+0)
  beqzl t0,+
  lli a0, 0
  ls_gp(lb a1, joy + 1*4+2)
  jal calculate_joy
  ls_gp(lb a2, joy + 1*4+3)
+
  j io_write_done
  ls_gp(sh a0, joy_shift + 1*2)

calculate_joy:
constant joystick_threshold(32)
  subi t3, a1, joystick_threshold
  bltz t3,+
  addi t3, a1, joystick_threshold
  ori a0, 0b0001
+
  bgtz t3,+
  subi t3, a2, joystick_threshold
  ori a0, 0b0010
+
  bltz t3,+
  addi t3, a2, joystick_threshold
  ori a0, 0b1000
+
  bgtz t3,+
  nop
  ori a0, 0b0100
+
  sll a0, 8
  jr ra
  ori a0, 0xff

io_write_label(0x4017)
  j Scheduler.YieldFromCPU
  la_gp(ra, APU.WriteFrameCounter)

// Halting and loading a length counter happens one cycle after the write, behind a tick of the
// frame counter in that cycle. t2: handler
WriteLengthRegister:
  ld t0, task_times + apu_frame_task * 8 (r0)
  ld t1, target_cycle (r0)
  dadd t1, cycle_balance
  dsub t0, t1
  sltiu t0, cpu_div
  bnez t0,+
  nop
  j Scheduler.YieldFromCPU
  move ra, t2
+
  ls_gp(lw t0, apu_len)
  ls_gp(sw t2, length_write_handler)
  ls_gp(sw t0, apu_len_before_tick)
  daddi cycle_balance, cpu_div
  jal Scheduler.Yield
  nop
  lli t0, 1
  ls_gp(sb t0, apu_ticked_during_write)
  lw t0, cpu_rw_handler_ra (r0)
  ls_gp(lw t2, length_write_handler)
  ls_gp(sw t0, length_write_ra)
  la_gp(t0,+)
  jr t2
  sw t0, cpu_rw_handler_ra (r0)
+
  ls_gp(lw ra, length_write_ra)
  ls_gp(sb r0, apu_ticked_during_write)
  jr ra
  daddi cycle_balance, -cpu_div

io_write_done:
// NOTE: A lot of handlers don't come through here, they load
// cpu_rw_handler_ra and return on their own.
  lw ra, cpu_rw_handler_ra (r0)
io_write_done_no_load_ra:
  jr ra
  nop

io_write_jump_table:
evaluate rep_i(0x4000)
while {rep_i} < 0x4018 {
  dw io_write_{rep_i}
evaluate rep_i({rep_i}+1)
}
while {rep_i} < 0x4020 {
  dw io_write_done
evaluate rep_i({rep_i}+1)
}

io_write_msg:
  db " IO write ", 0
io_read_msg:
  db " IO  read ", 0

align(4)
