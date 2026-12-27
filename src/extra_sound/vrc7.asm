// Konami VRC7: six channels of FM sound, a smaller YM2413
//
// How the chip behaves, and its 15 instruments, are from emu2413 by Mitsutaka Okazaki, where the
// instruments are credited to Nuke.YKT. The envelopes are calculated for 16 samples at a time.
//
// Register 0-0x35 as the chip has them, reset_register the switch in $E000

scope SoundVRC7: {
constant sound_cells(1)
constant sound_gain(2234)
constant reset_register(0x40)
constant step_samples(16)

// Each channel has these twice, for the modulator and the carrier
constant phase(0)
constant phase_step(8)
constant feedback(16)       // the last two values of the modulator
constant attenuation(24)    // of the envelope, 0.375 dB / 2^20
constant state(32)
constant volume(40)
constant key(48)
constant channel_size(64)

constant state_damp(0)      // fades out what played before
constant state_attack(4)
constant state_decay(8)
constant state_sustain(12)
constant state_release(16)
constant silent(127)

align(8)
regs:;        fill 64
channels:;    fill 6 * channel_size
wave:;        fill 3 * 1024     // the negative half of a sine wave, the positive half and silence
step_left:;   dw 0              // samples until the next step of the envelopes
tremolo:;     dw 0              // 1/65536 of 210 steps
vibrato:;     dw 0              // 8 steps in the top bits
tremolo_level:; dw 0
is_ready:;    dw 0
sound_off:;   dw 0
instruments:
  db 0, 0, 0, 0, 0, 0, 0, 0    // registers 0 to 7
  db 0x03, 0x21, 0x05, 0x06, 0xe8, 0x81, 0x42, 0x27
  db 0x13, 0x41, 0x14, 0x0d, 0xd8, 0xf6, 0x23, 0x12
  db 0x11, 0x11, 0x08, 0x08, 0xfa, 0xb2, 0x20, 0x12
  db 0x31, 0x61, 0x0c, 0x07, 0xa8, 0x64, 0x61, 0x27
  db 0x32, 0x21, 0x1e, 0x06, 0xe1, 0x76, 0x01, 0x28
  db 0x02, 0x01, 0x06, 0x00, 0xa3, 0xe2, 0xf4, 0xf4
  db 0x21, 0x61, 0x1d, 0x07, 0x82, 0x81, 0x11, 0x07
  db 0x23, 0x21, 0x22, 0x17, 0xa2, 0x72, 0x01, 0x17
  db 0x35, 0x11, 0x25, 0x00, 0x40, 0x73, 0x72, 0x01
  db 0xb5, 0x01, 0x0f, 0x0f, 0xa8, 0xa5, 0x51, 0x02
  db 0x17, 0xc1, 0x24, 0x07, 0xf8, 0xf8, 0x22, 0x12
  db 0x71, 0x23, 0x11, 0x06, 0x65, 0x74, 0x18, 0x16
  db 0x01, 0x02, 0xd3, 0x05, 0xc9, 0x95, 0x03, 0x02
  db 0x61, 0x63, 0x0c, 0x00, 0x94, 0xc0, 0x33, 0xf6
  db 0x21, 0x72, 0x0d, 0x00, 0xc1, 0xd5, 0x56, 0x06
// Twice the factor of the frequency
multiple_table:
  db 1, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 20, 24, 24, 30, 30
// 0.5 dB, for the top bits of the frequency in the highest octave
key_level_table:
  db 0, 18, 24, 27, 30, 32, 33, 35, 36, 37, 38, 39, 39, 40, 41, 42
vibrato_table:
  db 0, 0, 0, 0, 0, 0, 0, 0
  db 0, 0, 1, 0, 0, 0, -1, 0
  db 0, 1, 2, 1, 0, -1, -2, -1
  db 0, 1, 3, 1, 0, -1, -3, -1
  db 0, 2, 4, 2, 0, -2, -4, -2
  db 0, 2, 5, 2, 0, -2, -5, -2
  db 0, 3, 6, 3, 0, -3, -6, -3
  db 0, 3, 7, 3, 0, -3, -7, -3
include "vrc7_tables.asm"

SoundRegister:
  andi t1, a0, reset_register
  bnez t1, write_reset
  la t0, regs  // half after the jump
  addu t0, a0
  lbu t2, 0 (t0)
  sb a1, 0 (t0)
  slti t1, a0, 8
  beqz t1,+
  addi t1, a0, -0x20
  la t0, instruments
  addu t0, a0
  jr ra
  sb a1, 0 (t0)
+
  bltz t1, register_done
  slti t3, t1, 6
  beqz t3, register_done
  xor t2, a1
  andi t2, 0x10
  beqz t2, register_done
// A key goes down or up
  sll t1, 6                 // channel_size
  la t0, channels
  addu t0, t1
  andi t2, a1, 0x10
  sw t2, key (t0)
  beqz t2,+
  sw t2, key + 4 (t0)
  sw r0, state (t0)
  jr ra
  sw r0, state + 4 (t0)
+
  lli t2, state_release
  sw t2, state + 4 (t0)
register_done:
  jr ra
  nop

write_reset:
  la t0, sound_off
  beqz a1, register_done
  sw a1, 0 (t0)
  la t0, regs
  lli t1, (64 + 6 * channel_size) / 8
-
  sd r0, 0 (t0)
  addi t1, -1
  bnez t1,-
  addi t0, 8
  la t0, instruments
  sd r0, 0 (t0)
silence_channels:
  la t0, channels
  lli t1, 6
  lui t2, silent << 4
  lli t3, state_release
-
  sw t2, attenuation (t0)
  sw t2, attenuation + 4 (t0)
  sw t3, state (t0)
  sw t3, state + 4 (t0)
  addi t1, -1
  bnez t1,-
  addi t0, channel_size
  jr ra
  nop

Prepare:
  la t0, is_ready
  lli t1, 1
  sw t1, 0 (t0)
  la t0, quarter_sine
  la t1, wave
  addi t2, t1, 1022
  lli t3, 256
-
  lh t4, 0 (t0)
  addi t0, 2
  sh t4, 1024 (t1)
  sh t4, 1024 (t2)
  subu t4, r0, t4
  sh t4, 0 (t1)
  sh t4, 0 (t2)
  addi t1, 2
  addi t3, -1
  bnez t3,-
  addi t2, -2
  j silence_channels
  nop

SoundRender:
  addi sp, 32
  sw ra, -8 (sp)
  sw a0, -12 (sp)
  sw a1, -16 (sp)
  la t0, is_ready
  lw t0, 0 (t0)
  bnez t0,+
  nop
  jal Prepare
  nop
+
  la t0, sound_off
  lw t0, 0 (t0)
  bnez t0, render_done
  nop

render_part:
  la t9, step_left
  lw t0, 0 (t9)
  bnez t0,+
  nop
  jal Step
  nop
  la t9, step_left
  lli t0, step_samples
+
  lw a1, -16 (sp)
  slt t1, a1, t0
  beqzl t1,+
  move a1, t0
+
  subu t0, a1
  sw t0, 0 (t9)
  sw a1, -20 (sp)

  lli t0, 5
channel_loop:
  sw t0, -24 (sp)
  jal RenderChannel
  nop
  lw t0, -24 (sp)
  lw a0, -12 (sp)
  lw a1, -20 (sp)
  bnez t0, channel_loop
  addi t0, -1

  sll t0, a1, 1
  addu a0, t0
  sw a0, -12 (sp)
  lw t0, -16 (sp)
  subu t0, a1
  bnez t0, render_part
  sw t0, -16 (sp)
render_done:
  lw ra, -8 (sp)
  jr ra
  addi sp, -32

// t0: channel, a0: first cell, a1: cells
RenderChannel:
  sll t1, t0, 6
  la t2, channels
  addu t2, t1
  la t1, regs
  addu t0, t1
  lbu t0, 0x30 (t0)
  srl t0, 4
  sll t0, 3
  la t1, instruments
  addu t0, t1
  lbu t9, 3 (t0)            // wave forms and feedback

  lw t3, phase (t2)
  lw t4, phase_step (t2)
  lw sp_t5, phase + 4 (t2)
  lw sp_t6, phase_step + 4 (t2)
  lw sp_s3, volume + 4 (t2)
  bnez sp_s3,+
  lw sp_s2, volume (t2)
// Nothing to hear
  mult t4, a1
  mflo t4
  addu t3, t4
  sw t3, phase (t2)
  mult sp_t6, a1
  mflo sp_t6
  addu sp_t5, sp_t6
  jr ra
  sw sp_t5, phase + 4 (t2)
+
  lw sp_t7, feedback (t2)
  lw t8, feedback + 4 (t2)

// The full wave starts in the middle of the table, so its phase is half a wave off
  la a2, wave
  andi t0, t9, 0b0'1000
  beqzl t0, modulator_full
  lui t0, 0x8000
  addi a2, 1024
  lli t0, 0
modulator_full:
  xor t3, t0
  sw t0, phase (t2)
  la a3, wave
  andi t0, t9, 0b1'0000
  beqzl t0, carrier_full
  lui t0, 0x8000
  addi a3, 1024
  lli t0, 0
carrier_full:
  xor sp_t5, t0
  sw t0, phase + 4 (t2)
  sw t2, -28 (sp)

  andi t9, 0b111
  sltu v1, r0, t9
  subu v1, r0, v1           // 0 without feedback
  addi t9, -1
  andi t9, 0b111

sample_loop:
  addu t3, t4
  addu t0, sp_t7, t8
  sra t0, 4
  sllv t0, t9
  and t0, v1
  addu t0, t3
  srl t0, 21
  andi t0, 0x7fe
  addu t0, a2
  lh t0, 0 (t0)
  move t8, sp_t7
  addu sp_t5, sp_t6
  mult t0, sp_s2
  addi a0, 2
  addi a1, -1
  mflo sp_t7
  sll t1, sp_t7, 4
  addu t1, sp_t5
  srl t1, 21
  andi t1, 0x7fe
  addu t1, a3
  lh t1, 0 (t1)
  lh t2, -2 (a0)
  mult t1, sp_s3
  mflo t1
  sra t1, 19
  subu t2, t1
  bnez a1, sample_loop
  sh t2, -2 (a0)

  lw t2, -28 (sp)
  sw sp_t7, feedback (t2)
  sw t8, feedback + 4 (t2)
  lw t0, phase (t2)
  xor t3, t0
  sw t3, phase (t2)
  lw t0, phase + 4 (t2)
  xor sp_t5, t0
  jr ra
  sw sp_t5, phase + 4 (t2)

// Envelopes, volume and frequency of all channels for the next samples
Step:
  la t9, tremolo
  lw t0, 0 (t9)
  la t1, tremolo_step
  addu t0, t1
  la t1, 210 << 16
  slt t2, t0, t1
  beqzl t2,+
  subu t0, t1
+
  sw t0, 0 (t9)
  srl t0, 16
  slti t1, t0, 107
  bnez t1,+
  lli t2, 210
  subu t0, t2, t0
+
  srl t0, 3
  sw t0, tremolo_level - tremolo (t9)
  lw t0, vibrato - tremolo (t9)
  la t1, vibrato_step
  addu t0, t1
  sw t0, vibrato - tremolo (t9)

  la a2, channels
  la t8, regs
  lli t9, 5
step_channel:
  lbu t0, 0x30 (t8)
  andi v1, t0, 0b1111
  sll v1, 3                 // volume of the carrier
  srl t0, 4
  sll t0, 3
  la a3, instruments
  addu a3, t0
  lbu t0, 0x20 (t8)
  andi t0, 0b1111
  sll t0, 8
  lbu sp_t5, 0x10 (t8)
  or sp_t5, t0              // 3 bits octave, 9 bits frequency
  lli sp_s3, 0
step_slot:
// Rate of the envelope
  lbu sp_s2, 0 (a3)
  andi t0, sp_s2, 0x10
  bnez t0,+
  srl sp_t6, sp_t5, 8       // faster for high notes
  srl sp_t6, 2
+
  lw t2, state (a2)
  lbu t1, 4 (a3)
  lbu t3, 6 (a3)
  la t0, state_table
  addu t0, t2
  lw t0, 0 (t0)
  jr t0
  andi t4, sp_s2, 0x20      // the tone holds while the key is down

state_table:
  dw damp, attack, decay, sustain, release

release:
  beqz sp_s3, no_change     // the modulator does not end
  lbu t0, 0x20 (t8)
  andi t0, 0x20
  bnez t0, have_rate
  lli t1, 5
  beqz t4, have_rate
  lli t1, 7
  j have_rate
  andi t1, t3, 0b1111
sustain:
  bnez t4, no_change
  nop
  j have_rate
  andi t1, t3, 0b1111
decay:
  j have_rate
  andi t1, 0b1111
damp:
  j have_rate
  lli t1, 12
attack:
  srl t1, 4
have_rate:
  beqz t1, no_change
  lw t0, key (a2)
  or t0, sp_s3
  beqz t0, no_change
  srl t0, sp_t6, 2
  addu t1, t0
  slti t0, t1, 15
  bnez t0,+
  andi t4, sp_t6, 0b11
  lli t1, 15
  lli t4, 0
+
  lw t0, attenuation (a2)
  addi sp_t7, t2, -state_attack
  bnez sp_t7, fade
  nop

  sll t1, 3
  sll t4, 1
  addu t1, t4
  la t4, attack_table
  addu t1, t4
  lhu t1, 0 (t1)
  la t4, 17 << 19           // because each step is one more than a 16th of the rest
  addu t0, t4
  dmultu t0, t1
  mflo t0
  dsrl t0, 16
  subu t0, t4
  bgtz t0, envelope_done
  nop
  lli t0, 0
  j envelope_done
  lli t2, state_decay

fade:
  sll t4, 1
  la sp_t7, decay_table
  addu t4, sp_t7
  lhu t4, 0 (t4)
  sllv t4, t1
  addu t0, t4
  lui t4, silent << 4
  slt t1, t0, t4
  beqzl t1,+
  move t0, t4
+
  beqz t2, damping
  addi t1, t2, -state_decay
  bnez t1, envelope_done
  srl t3, 4
  sll t3, 23
  slt t1, t0, t3
  bnez t1, envelope_done
  nop
  move t0, t3
  j envelope_done
  lli t2, state_sustain
damping:
  lui t4, 123 << 4
  slt t1, t0, t4
  bnez t1, envelope_done
  nop
  lli t2, state_attack
  beqz sp_s3, envelope_done
  nop
  sw r0, phase - 4 (a2)
  sw r0, phase (a2)
envelope_done:
  sw t0, attenuation (a2)
  sw t2, state (a2)
no_change:

// Volume
  lw t0, attenuation (a2)
  lui t1, 124 << 4
  slt t1, t0, t1
  beqz t1, volume_done
  lli t1, 0
  srl t0, 20
  lbu t1, 2 (a3)            // the carrier has its own bits here in the next byte
  bnez sp_s3,+
  move t2, v1
  andi t2, t1, 0b11'1111
  sll t2, 1
+
  addu t0, t2
  andi t2, sp_s2, 0x80
  beqz t2,+
  la t2, tremolo_level  // half after the jump
  lw t2, 0 (t2)
  addu t0, t2
+
  srl t1, 6                 // quieter for high notes
  beqz t1, no_key_level
  srl t2, sp_t5, 5
  andi t2, 0b1111
  la t3, key_level_table
  addu t2, t3
  lbu t2, 0 (t2)
  srl t3, sp_t5, 9
  addi t3, -7
  sll t4, t3, 2
  sll t3, 1
  addu t3, t4
  addu t2, t3
  blez t2, no_key_level
  lli t3, 3
  subu t3, t1
  srlv t2, t3
  lli t3, 171
  mult t2, t3
  mflo t2
  srl t2, 6                 // * 8 / 3
  addu t0, t2
no_key_level:
  slti t1, t0, 128
  beqzl t1,+
  lli t0, 127
+
  andi t1, t0, 0b1111
  sll t1, 1
  la t2, volume_table
  addu t1, t2
  lhu t1, 0 (t1)
  srl t0, 4
  srlv t1, t0
volume_done:
  sw t1, volume (a2)

// Frequency
  andi t0, sp_t5, 0x1ff
  sll t0, 1
  andi t1, sp_s2, 0x40
  beqz t1,+
  la t1, vibrato  // half after the jump
  lw t1, 0 (t1)
  srl t1, 29
  srl t2, t0, 7
  sll t2, 3
  or t1, t2
  la t2, vibrato_table
  addu t1, t2
  lb t1, 0 (t1)
  addu t0, t1
+
  andi t1, sp_s2, 0b1111
  la t2, multiple_table
  addu t1, t2
  lbu t1, 0 (t1)
  mult t0, t1
  mflo t0
  la t1, phase_scale
  srl t2, sp_t5, 9
  dmult t0, t1
  mflo t0
  dsllv t0, t2
  dsrl t0, 8
  sll t0, 0
  sw t0, phase_step (a2)

  addi a2, 4
  addi a3, 1
  beqz sp_s3, step_slot
  lli sp_s3, 1

  addi a2, channel_size - 8
  addi t8, 1
  bnez t9, step_channel
  addi t9, -1
  jr ra
  nop

// The chip makes a sample every 72 cycles of its own crystal
constant chip_clock(3'579'545)
constant phase_scale((chip_clock << 19) / 72 / samplerate)
constant tremolo_step(chip_clock * step_samples * 1024 / 72 / samplerate)
constant vibrato_step((chip_clock * step_samples << 19) / 72 / samplerate)

include "mixer.asm"
}
