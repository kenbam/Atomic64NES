// Namco 163: up to 8 channels, which play waves of 4 bits from the 128 bytes of the chip
//
// Register 0-127 is that memory, 128 the switch in $E000.
// The chip plays one channel after the other for 15 cycles each. The mean value is used here.

scope SoundN163: {
constant sound_cells(1)
constant level_unit(210)

align(8)
phases:;      fill 8 * 8     // 24 bits and 8 bits more
memory:;      fill 128       // at the time that is rendered
cpu_memory:;  fill 128       // for the game
levels:;      fill 32
channels:;    dw 0
sound_off:;   dw 0

constant sound_gain(158)

SoundRegister:
  la t0, memory
  andi t1, a0, 0x80
  bnez t1,+
  addu t0, a0
  sb a1, 0 (t0)

// Writing the phase
  andi t1, a0, 0x40
  beqz t1, register_done
  andi t2, a0, 0b111
  addi t2, -1
  beqz t2, new_phase
  addi t2, -2
  beqz t2, new_phase
  addi t2, -2
  bnez t2, register_done
new_phase:
  andi t0, a0, 0b0111'1000
  la t1, memory
  addu t0, t1
  lbu t1, 5 (t0)
  lbu t2, 3 (t0)
  lbu t3, 1 (t0)
  sll t1, 8
  or t1, t2
  sll t1, 8
  or t1, t3
  dsll t1, 8
  andi t0, a0, 0b0011'1000
  la t2, phases
  addu t0, t2
  sd t1, 0 (t0)
register_done:
  jr ra
  nop
+
  la t0, sound_off
  jr ra
  sw a1, 0 (t0)

SoundRender:
  la t0, sound_off
  lw t0, 0 (t0)
  bnez t0, register_done
  la t0, memory  // half after the jump
  lbu t0, 0x7f (t0)
  srl t0, 4
  andi t0, 0b111
  addi t8, t0, 1            // channels
  la a2, memory + 0x78
  la a3, phases + 7 * 8
  move t9, t8

channel_loop:
  lbu t0, 7 (a2)
  andi t0, 0b1111
  beqz t0, next_channel
  lbu t1, 4 (a2)

// Level of each of the 16 values
  lli t2, level_unit
  mult t0, t2
  mflo t0
  nop                       // two instructions between reading LO and dividing
  nop
  divu t0, t8
  la t2, levels
  mflo t0
  sll t3, t0, 3
  subu t3, r0, t3
  lli t4, 16
-
  sh t3, 0 (t2)
  addu t3, t0
  addi t4, -1
  bnez t4,-
  addi t2, 2

// t1: length, 256 down to 4 values
  andi t2, t1, 0b11
  sll t2, 8
  lbu t3, 2 (a2)
  or t2, t3
  sll t2, 8
  lbu t3, 0 (a2)
  or t2, t3                 // frequency
  andi t1, 0b1111'1100
  lli t3, 256
  subu t1, t3, t1
  dsll t1, 24               // where the phase starts again
  la t3, cell_cycles / 15
  dmultu t2, t3
  mflo t2
  lbu t4, 6 (a2)            // where the wave starts
  nop
  ddivu t2, t8
  mflo v1
  dsrl v1, 8                // phase for each cell

  ld t0, 0 (a3)
  move sp_t5, a0
  move sp_t6, a1
cell_loop:
  sltu t2, t0, t1
  beqz t2, wrap
  dsrl t2, t0, 24
  addu t2, t4
  srl t3, t2, 1
  andi t3, 0x7f
  la sp_t7, memory
  addu t3, sp_t7
  lbu t3, 0 (t3)
  andi t2, 1
  sll t2, 2
  srlv t3, t2
  andi t3, 0b1111
  sll t3, 1
  addu t3, sp_t7
  lh t3, levels - memory (t3)
  lh t2, 0 (sp_t5)
  daddu t0, v1
  addu t2, t3
  sh t2, 0 (sp_t5)
  addi sp_t6, -1
  bnez sp_t6, cell_loop
  addi sp_t5, 2
  sd t0, 0 (a3)

next_channel:
  addi a2, -8
  addi t9, -1
  bnez t9, channel_loop
  addi a3, -8
  jr ra
  nop
wrap:
  j cell_loop
  dsubu t0, t1

// $4800: the address is in namco163_sound_address, its top bit counts it up
WriteData:
  ls_gp(lbu a0, namco163_sound_address)
  andi t1, a0, 0x80
  beqz t1,+
  andi a0, 0x7f
  addi t0, a0, 1
  andi t0, 0x7f
  or t0, t1
  ls_gp(sb t0, namco163_sound_address)
+
  la t0, cpu_memory
  addu t0, a0
  sb cpu_t0, 0 (t0)
  j LogSound
  move a1, cpu_t0

ReadData:
  ls_gp(lbu t2, namco163_sound_address)
  andi t1, t2, 0x80
  beqz t1,+
  andi t2, 0x7f
  addi t0, t2, 1
  andi t0, 0x7f
  or t0, t1
  ls_gp(sb t0, namco163_sound_address)
+
  la t0, cpu_memory
  addu t0, t2
  jr ra
  lbu cpu_t1, 0 (t0)

// cpu_t0: value for $E000
WriteSwitch:
  andi a1, cpu_t0, 0x40
  j LogSound
  lli a0, 0x80

include "mixer.asm"
}
