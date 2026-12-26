// Konami VRC6: two pulse waves and a sawtooth
//
// Register 0-11 for $9000-$9003, $A000-$A003, $B000-$B003

scope SoundVRC6: {
constant sound_cells(2)
constant sound_gain(62340)

align(8)
regs:;    fill 16
phases:;  dw 0, 0, 0
levels:;  fill 8

SoundRegister:
  la t0, regs
  addu t0, a0
  jr ra
  sb a1, 0 (t0)

// Returns the period at t1 + 1 in t0, not 0
period:
  lbu t0, 2 (t1)
  andi t0, 0b1111
  sll t0, 8
  lbu t2, 1 (t1)
  or t0, t2
  la t2, regs
  lbu t2, 3 (t2)
  andi t3, t2, 0b100
  bnezl t3, period_done
  srl t0, 8
  andi t3, t2, 0b010
  bnezl t3, period_done
  srl t0, 4
period_done:
  jr ra
  addi t0, 1

SoundRender:
  la t0, regs
  lbu t0, 3 (t0)
  andi t0, 1
  beqz t0,+
  addi sp, 24
// All stand still
  addi sp, -24
  jr ra
  nop
+
  sw ra, -8 (sp)
  sw a0, -12 (sp)
  sw a1, -16 (sp)
  la t1, regs
  la a2, phases
  jal pulse
  nop
  la t1, regs + 4
  la a2, phases + 4
  jal pulse
  nop

// The sawtooth adds its rate 6 times in 7 steps of 2 cycles
  la t1, regs + 8
  lbu t0, 2 (t1)
  andi t0, 0x80
  la a2, phases + 8
  beqz t0, silent
  lbu t3, 0 (t1)
  beqz t3, silent
  andi t3, 0b11'1111
  la t0, levels
  lli t4, 0
  lli t2, 7
-
  srl sp_t5, t4, 3
  sb sp_t5, 0 (t0)
  addu t4, t3
  andi t4, 0xff
  addi t2, -1
  bnez t2,-
  addi t0, 1
  jal period
  nop
  lli t2, 14
  mult t0, t2
  mflo t0
  pulse_step(16)
  lw t0, 0 (a2)
  lw a0, -12 (sp)
  lw a1, -16 (sp)
  la t8, levels
  lli t9, 7
-
  multu t0, t9
  lh t2, 0 (a0)
  addi a1, -1
  mfhi t1
  addu t1, t8
  lbu t1, 0 (t1)
  addu t0, v1
  addu t2, t1
  sh t2, 0 (a0)
  bnez a1,-
  addi a0, 2
  j sawtooth_done
  sw t0, 0 (a2)
silent:
  sw r0, 0 (a2)
sawtooth_done:
  lw ra, -8 (sp)
  jr ra
  addi sp, -24

pulse:
  sw ra, -20 (sp)
  lbu t0, 2 (t1)
  andi t0, 0x80
  bnez t0,+
  lbu t4, 0 (t1)
  jr ra
  sw r0, 0 (a2)
+
  jal period
  andi a3, t4, 0b1111
  pulse_step(12)
  lw a0, -12 (sp)
  lw a1, -16 (sp)
  srl t9, t4, 4
  andi t0, t4, 0x80
  beqz t0,+
  addi t9, 1
  lli t9, 16
+
  lw ra, -20 (sp)
  j AddPulse
  lli t8, 28

include "mixer.asm"
}
