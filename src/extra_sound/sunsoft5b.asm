// Sunsoft 5B: three square waves, noise and an envelope, like the YM2149
//
// Register 0-15 as the chip has them

scope Sound5B: {
constant sound_cells(2)
constant sound_gain(8750)

align(8)
regs:;          fill 16
phases:;        dw 0, 0, 0
noise_phase:;   dw 0
noise_bits:;    dw 1
envelope_phase:;dw 0
envelope_step:; dw 0
// 1.5 dB for each step
level_table:
  db 0, 1, 2, 2, 2, 3, 3, 4, 5, 6, 7, 8, 9, 11, 13, 16
  db 19, 23, 27, 32, 38, 45, 54, 64, 76, 90, 107, 128, 152, 180, 214, 255
align(8)
constant noise_cells(0x8007'e800)       // 0 or -1 for each cell
constant envelope_cells(0x8007'ec00)    // level for each cell

SoundRegister:
  la t0, regs
  andi a0, 0b1111
  addu t0, a0
  sb a1, 0 (t0)
  addi t1, a0, -13
  bnez t1, register_done
  la t0, envelope_step  // half after the jump
  sw r0, 0 (t0)
register_done:
  jr ra
  nop

SoundRender:
  addi sp, 32
  sw ra, -8 (sp)
  sw a0, -12 (sp)
  sw a1, -16 (sp)

// Noise, only when a channel uses it
  la t9, regs
  lbu t0, 7 (t9)
  andi t0, 0b11'1000
  xori t0, 0b11'1000
  beqz t0, no_noise
  lbu t0, 6 (t9)
  andi t0, 0b1'1111
  beqzl t0,+
  lli t0, 1
+
  pulse_step(11)            // a step is 32 cycles, carried out of the phase
  la t9, noise_phase
  lw t0, 0 (t9)
  lw t1, noise_bits - noise_phase (t9)
  la t2, noise_cells
-
  andi t3, t1, 1
  subu t3, r0, t3
  sh t3, 0 (t2)
  addu t4, t0, v1
  sltu t3, t4, t0
  beqz t3,+
  move t0, t4
  srl t3, t1, 3
  xor t3, t1
  andi t3, 1
  sll t3, 16
  srl t1, 1
  or t1, t3
+
  addi a1, -1
  bnez a1,-
  addi t2, 2
  sw t0, 0 (t9)
  sw t1, noise_bits - noise_phase (t9)
  lw a1, -16 (sp)
no_noise:

// Envelope
  la t9, regs
  lbu t0, 8 (t9)
  lbu t1, 9 (t9)
  lbu t2, 10 (t9)
  or t0, t1
  or t0, t2
  andi t0, 0b1'0000
  beqz t0, no_envelope
  lbu t0, 12 (t9)
  sll t0, 8
  lbu t1, 11 (t9)
  or t0, t1
  beqzl t0,+
  lli t0, 1
+
  pulse_step(12)            // a step is 16 cycles
  lbu t8, 13 (t9)
  la t9, envelope_phase
  lw t0, 0 (t9)
  lw t1, envelope_step - envelope_phase (t9)
  la t2, envelope_cells
-
// t1: 0-31 in the first run, then 32-95
  andi t3, t1, 0b1'1111
  srl t4, t1, 5
  andi sp_t5, t8, 0b0100       // attack
  bnez t4, later_run
  srl sp_t5, 2
envelope_direction:
  beqzl sp_t5,+
  xori t3, 0b1'1111
+
envelope_level:
  la t4, level_table
  addu t3, t4
  lbu t3, 0 (t3)
  sh t3, 0 (t2)
  addu t4, t0, v1
  sltu t3, t4, t0
  addu t1, t3
  slti t3, t1, 96
  beqzl t3,+
  addi t1, -64
+
  move t0, t4
  addi a1, -1
  bnez a1,-
  addi t2, 2
  j envelope_done
  nop

later_run:
  andi sp_t6, t8, 0b1000       // continue
  beqz sp_t6, envelope_level
  lli t3, 0
  andi sp_t6, t8, 0b0001       // hold
  srl sp_t7, t8, 1             // alternate
  bnez sp_t6, hold
  andi sp_t7, 1
  andi t3, t1, 0b1'1111
  and sp_t7, t4
  j envelope_direction
  xor sp_t5, sp_t7
hold:
  xor sp_t5, sp_t7
  subu t3, r0, sp_t5
  j envelope_level
  andi t3, 0b1'1111

envelope_done:
  sw t0, 0 (t9)
  sw t1, envelope_step - envelope_phase (t9)
no_envelope:

  lli t9, 2
channel_loop:
  sw t9, -20 (sp)
  la t8, regs
  addu t0, t8, t9
  lbu t1, 8 (t0)            // volume
  lbu t2, 7 (t8)
  srlv t2, t9
  andi t3, t2, 1            // tone off
  srl t2, 3
  andi t2, 1                // noise off
  sll t4, t9, 1
  addu t4, t8
  lbu t0, 1 (t4)
  andi t0, 0b1111
  sll t0, 8
  lbu sp_t5, 0 (t4)
  or t0, sp_t5
  beqzl t0,+
  lli t0, 1
+
  pulse_step(11)
  bnezl t3,+
  lli v1, 0                 // always high
+
  lw a0, -12 (sp)
  lw a1, -16 (sp)
  sll t4, t9, 2
  la a2, phases
  addu a2, t4
  lw t0, 0 (a2)
  bnezl t3,+
  addi t0, r0, -1
+
  andi t4, t1, 0b1'0000
  andi t1, 0b1111
  bnez t4, slow_channel
  sll t1, 1
  addi t1, 1
  slti sp_t5, t1, 2
  bnez sp_t5, next_channel     // volume 0
  la sp_t5, level_table  // half after the jump
  addu t1, sp_t5
  beqz t2, slow_channel
  lbu a3, 0 (t1)

  jal AddPulse2
  nop
  j next_channel
  nop

// t4: not 0 with envelope, t2: 0 with noise
slow_channel:
  la t8, noise_cells
  la t9, envelope_cells
-
  sra t3, t0, 31
  bnez t2,+
  lh sp_t5, 0 (t8)
  and t3, sp_t5
+
  beqz t4,+
  lh sp_t5, 0 (t9)
  move a3, sp_t5
+
  and t3, a3
  lh sp_t5, 0 (a0)
  addu t0, v1
  addu sp_t5, t3
  sh sp_t5, 0 (a0)
  addi t8, 2
  addi t9, 2
  addi a1, -1
  bnez a1,-
  addi a0, 2
  bnez v1, next_channel
  sw t0, 0 (a2)
  sw r0, 0 (a2)

next_channel:
  lw t9, -20 (sp)
  bnez t9, channel_loop
  addi t9, -1
  lw ra, -8 (sp)
  jr ra
  addi sp, -32

AddPulse2:
-
  sra t1, t0, 31
  and t1, a3
  lh t3, 0 (a0)
  addu t0, v1
  addu t3, t1
  sh t3, 0 (a0)
  addi a1, -1
  bnez a1,-
  addi a0, 2
  jr ra
  sw t0, 0 (a2)

include "mixer.asm"
}
