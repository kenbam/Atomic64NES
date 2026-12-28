// Shows a step of the start, see trace_data.inc
if pc() > TraceStep {
  error "no room for the trace"
}
fill TraceStep - pc()
macro trace_box(evaluate x, evaluate y, evaluate w, evaluate h) {
  la t0, 0xa020'0000 + ({y}*320+{x})*2
  lli t1, {w}
  jal trace_fill
  lli t2, {h}
}

// a0: step. Uses t0 to t4, a1 to a3
  move a3, ra
  la t0, trace_step
  sw a0, 0 (t0)
if {defined TRACE} {
  srl t1, a0, 4
  sll t1, 1
  la t0, trace_colors - 2
  add t0, t1
  lhu a1, 0 (t0)
  trace_box(8, 8, 268, 8)
  trace_box(8, 224, 268, 8)
  trace_box(8, 16, 8, 208)
  trace_box(268, 16, 8, 208)
// Blocks of the part before
  move a2, a1
  lli a1, 1
  trace_box(24, 24, 112, 16)
  move a1, a2
  andi a2, a0, 0xf
  la t0, 0xa020'0000 + (24*320+24)*2
-
  move t4, t0
  lli t1, 16
  jal trace_fill
  lli t2, 16
  addi a2, -1
  bnez a2,-
  addi t0, t4, 28*2
}
if {defined BEAT} {
if {defined TEST_AT} {
// Not in the loader: the write waits for the cartridge, and that would hide how the test program left it
  addi t1, a0, -0x21
  bltz t1,+
  nop
}
  jal BeatWrite
  nop
+
}
  jr a3
  nop

// t0: first pixel, t1: width, t2: height, a1: color
trace_fill:
-
  sll t3, t1, 1
-
  addi t3, -2
  sh a1, 0 (t0)
  bnez t3,-
  addi t0, 2
  sll t3, t1, 1
  sub t0, t3
  addi t2, -1
  bnez t2,--
  addi t0, 320*2
  jr ra
  nop

trace_colors:
  dh 0xffff           // 1 white: loader
  dh 0xffc1           // 2 yellow: the core has started
  dh 0xf801           // 3 red: the RSP
  dh 0x07c1           // 4 green: video, sound and controller
  dh 0x003f           // 5 blue: the parts of the NES
  dh 0xf83f           // 6 pink: the game is loaded
align(4)

if {defined BEAT} {
if pc() > TraceBeat {
  error "no room for the beat"
}
fill TraceBeat - pc()
constant beat_cart(0xb33f'f000)
constant beat_block(0xb280'0000)
constant beat_mark(0xb27f'fff0)
constant beat_picture(320*240*2)
constant beat_size(0x200 + beat_picture)

// From the video interrupt. a0: finished pictures. Uses t0 to t4, a0, a1
  la t0, trace_step
  sw a0, trace_frames - trace_step (t0)
  lw t1, trace_beats - trace_step (t0)
  addi t1, 1
  sw t1, trace_beats - trace_step (t0)
// The start uses the cartridge until the last step
  lw t1, 0 (t0)
  addi t1, -0x62
  bnez t1, beat_return
  lli t1, beat_end
  bne a0, t1, BeatWrite
  nop
// Only once: the count of pictures stays the same for more than one interrupt
  lui t1, beat_block >> 16
  lw t2, 0 (t1)
  la t3, 0x454c'4142                // ELAB
  beq t2, t3, beat_return
  move a1, ra
  jal BeatWrite
  nop
  lui t2, beat_block >> 16
  la t0, beat_head
  lli t4, 13
-
  lw t3, 0 (t0)
  jal beat_word
  addi t0, 4
  addi t4, -1
  bnez t4,-
  nop
// The words of the heartbeat, then the picture on the screen
  jal BeatWriteTo
  addi t2, 0x100 - 13*4
  la t0, trace_tlb_misses
  la t2, beat_block + 0x140
  jal beat_copy
  lli t4, 36
  lui t0, VI_BASE
  lw t0, VI_ORIGIN (t0)
  lui t1, 0xa000
  or t0, t1
  la t2, beat_block + 0x200
  la t4, beat_picture / 4
  jal beat_copy
  nop
  la t2, beat_mark + 4
  la t3, beat_size
  jal beat_word
  nop
  la t2, beat_mark
  la t3, 0x4545'4e44                // EEND
  move ra, a1
// t3 to t2, which advances. Uses t1
beat_word:
  lui t1, PI_BASE
-
  lw t1, PI_STATUS (t1)
  andi t1, 3
  bnez t1,-
  lui t1, PI_BASE
  sw t3, 0 (t2)
beat_return:
  jr ra
  addi t2, 4

// t4 words from t0 to t2. Uses a0
beat_copy:
  move a0, ra
-
  lw t3, 0 (t0)
  addi t0, 4
  jal beat_word
  addi t4, -1
  bnez t4,-
  nop
  jr a0
  nop

BeatWrite:
  la t2, beat_cart
BeatWriteTo:
  move a0, ra
  la t0, beat_sources
  lli t4, 16
-
  lw t3, 0 (t0)
  lw t3, 0 (t3)
  addi t0, 4
  jal beat_word
  addi t4, -1
  bnez t4,-
  nop
  jr a0
  nop

// Allows writes to the memory of the cartridge, the only command for the SC64. Neither card nor flash memory.
BeatStart:
  move a0, ra
  la t0, beat_unlock
  lli t4, 6
-
  lw t2, 0 (t0)
  lw t3, 4 (t0)
  jal beat_word
  addi t0, 8
  addi t4, -1
  bnez t4,-
  nop
// Until the setting is on, writes get lost
  lui t2, 0xbfff
-
  lui t0, PI_BASE
-
  lw t1, PI_STATUS (t0)
  andi t1, 3
  bnez t1,-
  nop
  lw t1, 0 (t2)
  bltz t1,--
  nop
  la t2, beat_mark
  jal beat_word
  lli t3, 0
// The results of the job before stay in the cartridge, and TraceBeat would take them for its own
  lui t2, beat_block >> 16
  jal beat_word
  lli t3, 0
  jr a0
  nop

beat_unlock:
  dw 0xbfff'0010, 0, 0xbfff'0010, 0x5f55'4e4c, 0xbfff'0010, 0x4f43'4b5f
  dw 0xbfff'0004, 1, 0xbfff'0008, 1, 0xbfff'0000, 0x43
beat_magic:
  dw 0x4245'4154                    // BEAT
beat_sources:
  dw beat_magic, trace_beats, trace_step, trace_frames, 0xa440'0000, 0xa440'0004, 0xa404'0010, 0xa410'000c
  dw 0xa410'0008, trace_waited, trace_dmem, 0xa430'0008, 0xa430'000c, 0xa450'000c, 0xa460'0010, 0xa404'0018
beat_head:
  dw 0x454c'4142, 0x0001'0000, 0xff02'0003, 0
  dw 0x{BEAT}, 0,0,0,0
  dw 1, beat_size, 0, beat_end
}
