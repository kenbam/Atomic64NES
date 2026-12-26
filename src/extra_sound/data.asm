// Sound chips on the cartridge
//
// The CPU calculates them and adds them to what the RSP has rendered. Register writes go into a log
// with the sample they belong to. When a buffer of samples is ready, it is mixed with the state that
// the registers had at that time.

constant extra_sound_base(0x8007'8000)
constant sound_log(0x8007'c000)
constant sound_log_size(1024)               // entries of 8 bytes: sample, register, value
constant sound_mix(0x8007'e000)             // 16 bits for each cell, one or two cells for a sample
constant sound_saved_regs(0x8007'e400)

begin_bss()
align(4)
extra_sound_mixer:; dw 0  // 0 without extra sound
end_bss()

macro extra_sound_regs(op) {
  {op} v1, 0 (k0)
  {op} a2, 8 (k0)
  {op} a3, 16 (k0)
  {op} t3, 24 (k0)
  {op} t4, 32 (k0)
  {op} sp_t5, 40 (k0)
  {op} sp_t6, 48 (k0)
  {op} sp_t7, 56 (k0)
  {op} t8, 64 (k0)
  {op} t9, 72 (k0)
  {op} sp_s0, 80 (k0)
  {op} sp_s1, 88 (k0)
  {op} sp_s2, 96 (k0)
  {op} sp_s3, 104 (k0)
}

// Returns in v1 the phase to add for each cell for a wave of 2^32 / {scale} * t0 cycles
macro pulse_step(evaluate scale) {
  la v1, cell_cycles
  dsll v1, {scale}
  ddivu v1, t0
  mflo v1
  sll v1, 0
}
