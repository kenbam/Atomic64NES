// Each chip includes this. It provides
//   sound_cells      cells for a sample, 1 or 2
//   sound_gain       the sum of the cells of a sample is multiplied by this / 256
//   SoundRegister    a0: register, a1: value
//   SoundRender      a0: first cell, a1: cells. Adds to them.
// Both may use t0-t9, a0-a3, v1. The names sp_t5 to sp_s3 are for the registers that belong to the
// emulated CPU, saved by the mixer.

constant sound_buffer_lines((abuf_size + DCACHE_LINE - 1) / DCACHE_LINE)

align(8)
log_write:;     dw 0
log_read:;      dw 0
sound_buffer:;  dw 0  // next one to mix
sound_done:;    dw 0  // samples in the mixed buffers
sound_sample:;  dw 0  // the sample of the emulated time that comes next

InitSound:
  la t0, MixSound
  jr ra
  ls_gp(sw t0, extra_sound_mixer)

// a0: register, a1: value. clobbers t0-t3
LogSound:
  ld t0, target_cycle (r0)
  dadd t0, cycle_balance
  lli t1, cycles_per_sample
  ddivu t0, t1
  la t2, log_write
  lw t3, 0 (t2)
  andi t1, t3, sound_log_size - 1
  sll t1, 3
  mflo t0
  lui t2, sound_log >> 16
  ori t2, sound_log & 0xffff
  addu t1, t2
  sw t0, 0 (t1)
  sh a0, 4 (t1)
  sh a1, 6 (t1)
  addi t3, 1
  la t2, log_write
  jr ra
  sw t3, 0 (t2)

// Called from interrupts, which have saved t0-t2, a0, a1, lo and hi
MixSound:
  la k0, sound_saved_regs
  extra_sound_regs(sd)
  addi sp, 8
  sw ra, -8 (sp)

mix_buffer:
  lui t0, SP_MEM_BASE
  lw t1, SP_DMEM + dmem_abuf_write (t0)
  la t2, sound_buffer
  lw t3, 0 (t2)
  beq t1, t3, mixed_all
  lli t1, abuf_samples * sound_cells / 4

  la sp_s0, sound_mix
  move t0, sp_s0
-
  sd r0, 0 (t0)
  addi t1, -1
  bnez t1,-
  addi t0, 8
  lli sp_s1, abuf_samples

mix_part:
  la t0, log_read
  lw t1, 0 (t0)
  lw t2, log_write - log_read (t0)
  beq t1, t2, no_more_writes
  move t9, sp_s1
  andi t2, t1, sound_log_size - 1
  sll t2, 3
  la t3, sound_log
  addu t2, t3
  lw t3, 0 (t2)
  lw t4, sound_sample - log_read (t0)
  subu t3, t4
  bgtz t3, next_write
  addi t1, 1
  sw t1, 0 (t0)
  lhu a0, 4 (t2)
  jal SoundRegister
  lhu a1, 6 (t2)
  j mix_part
  nop

next_write:
  slt t4, t3, sp_s1
  beqz t4, no_more_writes
  nop
  move t9, t3
no_more_writes:
  lw t4, sound_sample - log_read (t0)
  addu t4, t9
  sw t4, sound_sample - log_read (t0)
  subu sp_s1, t9
  move a0, sp_s0
if sound_cells == 2 {
  sll a1, t9, 1
} else {
  move a1, t9
}
  sll t0, a1, 1
  jal SoundRender
  addu sp_s0, t0
  bnez sp_s1, mix_part
  nop

// Add to the buffer
  la t0, sound_buffer
  lw t0, 0 (t0)
  lli t1, abuf_size
  mult t0, t1
  la a2, (audiobuffer & 0x1fff'ffff) | 0x8000'0000
  mflo t0
  addu a2, t0
  move t1, a2
  lli t2, sound_buffer_lines
-
  cache data_hit_invalidate, 0 (t1)
  addi t2, -1
  bnez t2,-
  addi t1, DCACHE_LINE

  la t0, sound_mix
  la t1, sound_gain
  move t2, a2
  lli t3, abuf_samples
  lli t9, 0x7fff
  addi t8, r0, -0x8000
add_loop:
  lh t4, 0 (t0)
if sound_cells == 2 {
  lh sp_t5, 2 (t0)
  addu t4, sp_t5
}
  mult t4, t1
  lh sp_t6, 0 (t2)
  addi t0, sound_cells * 2
  mflo t4
  sra t4, 8
  addu t4, sp_t6
  slt sp_t5, t9, t4
  bnezl sp_t5, in_range
  move t4, t9
  slt sp_t5, t4, t8
  bnezl sp_t5, in_range
  move t4, t8
in_range:
  andi t4, 0xffff
  sll sp_t5, t4, 16
  or t4, sp_t5
  sw t4, 0 (t2)
  addi t3, -1
  bnez t3, add_loop
  addi t2, 4

  lli t2, sound_buffer_lines
-
  cache data_hit_write_back, 0 (a2)
  addi t2, -1
  bnez t2,-
  addi a2, DCACHE_LINE

  la t0, sound_buffer
  lw t1, 0 (t0)
  addi t1, 1
  addi t2, t1, -num_abufs
  beqzl t2,+
  move t1, r0
+
  sw t1, 0 (t0)
  lw t1, sound_done - sound_buffer (t0)
  addi t1, abuf_samples
  sw t1, sound_done - sound_buffer (t0)

// The RSP fills up a buffer when the emulator is late. Those samples don't belong to any time.
  lui t2, SP_MEM_BASE
  lw t2, SP_DMEM + dmem_samples_filled (t2)
  subu t1, t2
  j mix_buffer
  sw t1, sound_sample - sound_buffer (t0)

mixed_all:
  la k0, sound_saved_regs
  extra_sound_regs(ld)
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

// CPU cycles in a cell, * 65536
constant cell_cycles((clock_rate * 65536) / cpu_div / samplerate / sound_cells)

// Adds a pulse wave. a0, a1: cells as above, a2: address of the phase, a3: what to add when it is
// high, v1: phase to add for each cell, t9: high while the top bits of the phase are below this,
// t8: how far to shift the phase for that
AddPulse:
  lw t0, 0 (a2)
-
  srlv t1, t0, t8
  sltu t1, t9
  subu t1, r0, t1
  and t1, a3
  lh t2, 0 (a0)
  addu t0, v1
  addu t2, t1
  sh t2, 0 (a0)
  addi a1, -1
  bnez a1,-
  addi a0, 2
  jr ra
  sw t0, 0 (a2)
