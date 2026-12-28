if {defined NTSC_NES} {
constant clock_rate(21'477'272)
constant cpu_div(12)
constant ppu_div(4)
constant vblank_lines(20)
// After power-on the picture starts at line 0, and the PPU's loop with the line before. The rest is the
// difference between the starts of the CPU and the PPU. Measured against MesenCE.
constant power_on_pixels(348)

// CPU cycles from the reset of the frame counter to its steps
constant apu_step_1(7457)
constant apu_step_2(14913)
constant apu_step_3(22371)
constant apu_step_4(29829)
constant apu_step_5(37281)

align(2)
noise_period_table:
  dh    4,    8,   16,   32,   64,  96,  128,  160
  dh  202,  254,  380,  508, 762, 1016, 2034, 4068

dmc_rate_table:
  dh   428,  380,  340,  320,  286,  254,  226,  214
  dh   190,  160,  142,  128,  106,   84,   72,   54

dmc_cycle_table:
  dh   41088,  36480,  32640,  30720,  27456,  24384,  21696,  20544
  dh   18240,  15360,  13632,  12288,  10176,   8064,   6912,   5184


macro cpu_mul(reg, tmp) {
  sll {tmp}, {reg}, 3
  sll {reg}, 2
  add {reg}, {tmp}
}
macro ppu_mul(reg, tmp) {
  sll {reg}, 2
  nop // pad to equal size to make swapping easier
}
} else if {defined PAL_NES} {
constant clock_rate(26'601'712)
constant cpu_div(16)
constant ppu_div(5)
constant vblank_lines(70)
// With 348 a program that writes during the picture would hit some lines a dot too late. With 347 the very
// first vertical blank can show one CPU cycle late.
constant power_on_pixels(347)

constant apu_step_1(8313)
constant apu_step_2(16627)
constant apu_step_3(24939)
constant apu_step_4(33253)
constant apu_step_5(41565)

align(2)
noise_period_table:
  dh   4,   7,  14,  30,  60,   88,  118,  148
  dh 188, 236, 354, 472, 708,  944, 1890, 3778

dmc_rate_table:
  dh   398,  354,  316,  298,  276,  236,  210,  198
  dh   176,  148,  132,  118,   98,   78,   66,   50

dmc_cycle_table:
  dh   50944,  45312,  40448,  38144,  35328,  30208,  26880,  25344
  dh   22528,  18944,  16896,  15104,  12544,   9984,   8448,   6400
  
macro cpu_mul(reg, tmp) {
  sll {reg}, 4
  nop // pad to equal size to make swapping easier
  nop
}
macro ppu_mul(reg, tmp) {
  sll {tmp}, {reg}, 2
  add {reg}, {tmp}
}
}

align(4)
