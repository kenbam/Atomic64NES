// MMC5: two pulse waves like those of the NES without the sweep, and samples of 8 bits
//
// Register 0-21 for $5000-$5015

scope SoundMMC5: {
constant sound_cells(2)
constant sound_gain(35100)
constant quarter_frame(samplerate * sound_cells / 240)

align(8)
regs:;      fill 24
phases:;    dw 0, 0
clock:;     dw quarter_frame
lengths:;   db 0, 0
restart:;   db 0, 0
decay:;     db 0, 0
divider:;   db 0, 0
pcm:;       db 0
align(4)
length_table:
  db 10,254, 20,  2, 40,  4, 80,  6, 160,  8, 60, 10, 14, 12, 26, 14
  db 12, 16, 24, 18, 48, 20, 96, 22, 192, 24, 72, 26, 16, 28, 32, 30
duty_table:
  db 1, 2, 4, 6

SoundRegister:
  la t0, regs
  addu t0, a0
  sb a1, 0 (t0)
  la t0, lengths
  addi t1, a0, -0x11
  beqz t1, write_pcm
  addi t1, -4
  beqz t1, write_enable
  andi t1, a0, 0b1'0011
  addi t1, -3
  bnez t1, register_done
  srl t1, a0, 2
  andi t1, 1
  addu t0, t1
  lli t2, 1
  sb t2, restart - lengths (t0)
  la t3, phases
  sll t4, t1, 2
  addu t3, t4
  sw r0, 0 (t3)
  la t3, regs
  lbu t3, 0x15 (t3)
  srlv t3, t1
  andi t3, 1
  beqz t3, register_done
  srl t1, a1, 3
  la t3, length_table
  addu t1, t3
  lbu t1, 0 (t1)
  jr ra
  sb t1, 0 (t0)

write_pcm:
  bnezl a1, register_done   // 0 is not taken
  sb a1, pcm - lengths (t0)
register_done:
  jr ra
  nop

write_enable:
  andi t1, a1, 1
  beqzl t1,+
  sb r0, 0 (t0)
+
  andi t1, a1, 2
  beqzl t1,+
  sb r0, 1 (t0)
+
  jr ra
  nop

SoundRender:
  addi sp, 24
  sw ra, -8 (sp)
  sw a0, -12 (sp)
  sw a1, -16 (sp)

  la t0, pcm
  lbu t0, 0 (t0)
  beqz t0, no_pcm
  srl t0, 2
-
  lh t1, 0 (a0)
  addi a1, -1
  addu t1, t0
  sh t1, 0 (a0)
  bnez a1,-
  addi a0, 2
  lw a1, -16 (sp)
no_pcm:

  la t0, clock
  lw t1, 0 (t0)
  subu t1, a1
  bgtz t1,+
  sw t1, 0 (t0)
  addi t1, quarter_frame
  sw t1, 0 (t0)
  jal tick
  lli t9, 0
  jal tick
  lli t9, 1
+
  jal pulse
  lli t9, 0
  jal pulse
  lli t9, 1
  lw ra, -8 (sp)
  jr ra
  addi sp, -24

// Envelope and length of channel t9
tick:
  la t0, lengths
  addu t0, t9
  la t1, regs
  sll t2, t9, 2
  addu t1, t2
  lbu t1, 0 (t1)
  lbu t2, 0 (t0)
  andi t3, t1, 0x20
  bnez t3,+
  addi t2, -1
  bltz t2,+
  nop
  sb t2, 0 (t0)
+
  andi t4, t1, 0b1111
  lbu t2, restart - lengths (t0)
  beqz t2,+
  lli t3, 15
  sb r0, restart - lengths (t0)
  sb t3, decay - lengths (t0)
  jr ra
  sb t4, divider - lengths (t0)
+
  lbu t2, divider - lengths (t0)
  beqz t2,+
  addi t2, -1
  jr ra
  sb t2, divider - lengths (t0)
+
  sb t4, divider - lengths (t0)
  lbu t2, decay - lengths (t0)
  bnez t2,+
  addi t2, -1
  andi t3, t1, 0x20
  beqz t3, register_done
  lli t2, 15
+
  jr ra
  sb t2, decay - lengths (t0)

pulse:
  la t0, lengths
  addu t0, t9
  lbu t2, 0 (t0)
  beqz t2, register_done
  la t1, regs  // half after the jump
  sll t2, t9, 2
  addu t1, t2
  la a2, phases
  addu a2, t2
  lbu t2, 0 (t1)
  andi t3, t2, 0x10
  beqz t3,+
  lbu a3, decay - lengths (t0)
  andi a3, t2, 0b1111
+
  lbu t0, 3 (t1)
  andi t0, 0b111
  sll t0, 8
  lbu t3, 2 (t1)
  or t0, t3
  addi t0, 1
  pulse_step(12)            // 8 steps of 2 cycles
  srl t2, 6
  la t0, duty_table
  addu t0, t2
  lbu t9, 0 (t0)
  lw a0, -12 (sp)
  lw a1, -16 (sp)
  j AddPulse
  lli t8, 29

include "mixer.asm"
}
