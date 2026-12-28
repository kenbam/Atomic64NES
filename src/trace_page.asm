// For a test build that looks for a freeze in play: colored blocks at the left edge of the picture, the
// measured wait for the RSP, and a page that comes up before anything else is read.
if {defined TRACE} {

begin_bss()
align(8)
paint_regs:; fill 8*2
paint_back:; dw 0
paint_handler:; dw 0
end_bss()

// {1}: first line of the block. t0: 64 bits of color, uses k0
macro paint_block(evaluate y) {
evaluate buffer(0)
while {buffer} < 2 {
  lui k0, 0xa020 + {buffer} * 4
  ori k0, ({y}*width + 4)*2
evaluate row(0)
while {row} < 8 {
  sd t0, {row}*width*2 (k0)
  sd t0, {row}*width*2 + 8 (k0)
evaluate row({row}+1)
}
evaluate buffer({buffer}+1)
}
}
constant paint_y_int(40)
constant paint_y_wait(60)
constant paint_y_page(80)
constant paint_gray(0x4211)

// t0: color, 16 bits to 64. Uses t1
macro paint_color() {
  dsll t1, t0, 16
  or t0, t1
  dsll32 t1, t0, 0
  or t0, t1
}

// Runs a handler with its color in the first block, then gray. From the exception handler, back to k1.
// The handlers do not nest.
macro paint_entry(name, evaluate color, handler) {
{name}:
  ls_gp(sw k1, paint_back)
  la k0, {handler}
  ls_gp(sw k0, paint_handler)
  ls_gp(sd t0, paint_regs)
  j PaintInterrupt
  lli t0, {color}
}
paint_entry(PaintSP, 0xf801, RSP.SP_Interrupt)   // red
paint_entry(PaintAI, 0xffc1, AI.Interrupt)       // yellow
paint_entry(PaintDP, 0x003f, VI.DP_Interrupt)    // blue
paint_entry(PaintSI, 0xffff, SI.Interrupt)       // white
paint_entry(PaintCall, 0xfc01, VI.QueueDlist)    // orange: a list is queued

// The video interrupt also draws the other two, a new picture has none
PaintVI:
  ls_gp(sw k1, paint_back)
  la k0, VI.VI_Interrupt
  ls_gp(sw k0, paint_handler)
  ls_gp(sd t0, paint_regs)
  ls_gp(sd t1, paint_regs + 8)
  la k0, trace_tlb_misses
  sw r0, 0 (k0)
  lli t0, paint_gray
  paint_color()
  paint_block(paint_y_wait)
  paint_block(paint_y_page)
  j paint_run
  lli t0, 0x07c1               // green

PaintInterrupt:
  ls_gp(sd t1, paint_regs + 8)
paint_run:
  paint_color()
  paint_block(paint_y_int)
  ls_gp(ld t0, paint_regs)
  ls_gp(ld t1, paint_regs + 8)
  ls_gp(lw k0, paint_handler)
  jalr k1, k0
  nop
  ls_gp(lw k1, paint_back)

// Back to k1
PaintNone:
  ls_gp(sd t0, paint_regs)
  lli t0, paint_gray
PaintOnly:
  ls_gp(sd t1, paint_regs + 8)
  paint_color()
  paint_block(paint_y_int)
  ls_gp(ld t0, paint_regs)
  jr k1
  ls_gp(ld t1, paint_regs + 8)

// A fetch missed. Counts, and stops when the same goes on and on
TLBTraced:
  la a0, trace_tlb_misses
  lw t0, 0 (a0)
  addi t0, 1
  sw t0, 0 (a0)
  addi t0, -200                // per picture
  bgez t0, TLBAgain
  nop
  la k1, TLBMiss.tlb_traced
  ls_gp(sd t0, paint_regs)
  j PaintOnly
  lli t0, 0xf83f               // pink

// Instead of the loop in RSP.Run while the RSP is idle but not halted. Keeps all but t0 and t1
RunWait:
  addi sp, 40
  sd t2, -40 (sp)
  sd t3, -32 (sp)
  sd t4, -24 (sp)
  sd k0, -16 (sp)
  mfc0 t2, Count
  lui t1, SP_BASE
  lw t3, SP_STATUS (t1)
-
  lw t0, SP_STATUS (t1)
  andi t0, RSP_SG7|RSP_HLT
  xori t0, RSP_SG7
  bnez t0, run_wait_over
  mfc0 t4, Count
  subu t4, t2
  sltiu t0, t4, 5000           // about 0.1 ms
  bnez t0,-
  nop
// Long: show it. With interrupts on k0 is not safe
  mfc0 t0, Status
  andi t0, 2
  beqz t0, run_wait_long
  nop
  lli t0, 0xf801
  paint_color()
  paint_block(paint_y_wait)
run_wait_long:
  lui t1, SP_BASE
-
  lw t0, SP_STATUS (t1)
  andi t0, RSP_SG7|RSP_HLT
  xori t0, RSP_SG7
  bnez t0, run_wait_over
  mfc0 t4, Count
  subu t4, t2
  srl t0, t4, 22               // about 0.09 s
  beqz t0,-
  nop
  j RunWaitDead
  nop

run_wait_over:
  subu t4, t2
  mfc0 t0, Status
  andi t0, 2
  sll t0, 4
  la t1, trace_waits
  add t1, t0                   // 0x20 further with interrupts off
  lw t0, 0 (t1)
  addi t0, 1
  sw t0, 0 (t1)
macro count_over(evaluate limit, evaluate offset) {
  sltiu t0, t4, {limit}
  bnez t0, run_wait_most
  lw t0, {offset} (t1)
  addi t0, 1
  sw t0, {offset} (t1)
}
  count_over(47, 4)
  count_over(469, 8)
  count_over(4688, 12)
run_wait_most:
  lw t0, 16 (t1)
  sltu t0, t0, t4
  beqz t0,+
  nop
  sw t4, 16 (t1)
+
  ld t2, -40 (sp)
  ld t3, -32 (sp)
  ld t4, -24 (sp)
  ld k0, -16 (sp)
  j RSP.Run
  addi sp, -40

// The RSP did not halt. All of this is read while it may still run: single words, no write.
// t3: first status, t1: SP_BASE
constant dead_task(SP_DMEM + dmem_running_task/4*4)
constant dead_count(SP_DMEM + dmem_no_work_count/4*4)
RunWaitDead:
  la t2, trace_dead
  sw t3, 0 (t2)
  lw t0, SP_STATUS (t1)
  sw t0, 4 (t2)
  lw t0, SP_DMA_FULL (t1)
  sw t0, 8 (t2)
  lw t0, SP_DMA_BUSY (t1)
  sw t0, 12 (t2)
  lui t3, SP_MEM_BASE
macro dead_word(evaluate from, evaluate offset) {
evaluate word(SP_DMEM + {from}/4*4)
  lw t0, {word} (t3)
  sw t0, {offset} (t2)
}
  dead_word(dmem_running_task, 16)
  dead_word(dmem_task_ras, 20)
  dead_word(dmem_no_work_count, 24)
  dead_word(dmem_completion_vector, 28)

// Its PC and its scheduler, 20,000 times in about 50 ms
  lui t4, SP_PC_BASE
  lw t0, SP_PC (t4)
  sw t0, 32 (t2)               // first, lowest and highest PC
  move a0, t0
  move a1, t0
  la a2, 20000
  lli a3, 0                    // changes of the running task or its count
  lw t8, dead_task (t3)
  lw v1, dead_count (t3)
-
  lw t0, SP_PC (t4)
  sltu t1, t0, a0
  beqz t1,+
  nop
  move a0, t0
+
  sltu t1, a1, t0
  beqz t1,+
  nop
  move a1, t0
+
  lw t0, dead_task (t3)
  xor t1, t0, t8
  move t8, t0
  lw t0, dead_count (t3)
  xor v1, t0
  or t1, v1
  move v1, t0
  beqz t1,+
  nop
  addi a3, 1
+
  addi a2, -1
  bnez a2,-
  nop
  sw a0, 36 (t2)
  sw a1, 40 (t2)
  sw a3, 44 (t2)
  lui t1, SP_BASE
  lw t0, SP_STATUS (t1)
  sw t0, 48 (t2)

// What that says
  la t1, dead_runs
  bnez a3,+                    // the tasks take turns
  nop
  la t1, dead_loops
  bne a0, a1,+
  nop
  la t1, dead_stands
+
  la t2, trace_reason
  sw t1, 0 (t2)
  j timer_interrupt
  nop

TLBAgain:
  la t1, dead_tlb
  la t2, trace_reason
  sw t1, 0 (t2)
  j timer_interrupt
  nop

dead_stands:; db "\nWAIT 9: RSP STANDS STILL",0
dead_loops:; db "\nWAIT 9: RSP LOOPS IN A TASK",0
dead_runs:; db "\nWAIT 9: RSP RUNS, IDLE IS OLD",0
dead_tlb:; db "\nWAIT 10: TLB MISS REPEATS",0
align(4)

// Before anything else is read: the picture with a border. Uses t0 to t4, a0 to a3. Keeps k0, k1
PageStart:
  la t0, trace_step
  lw t0, 0 (t0)
  sltiu t0, t0, 0x25
  bnez t0, page_not_yet        // the start has its own border
  nop
  la t1, trace_page
  lw t0, 0 (t1)
  bnez t0, page_failed
  lli t0, 1
  sw t0, 0 (t1)
  move a3, k0
  lli t0, 0xffff
  paint_color()
  paint_block(paint_y_page)
  move k0, a3
  lui t0, VI_BASE
  la t1, framebuffer0 & 0x7f'ffff
  sw t1, VI_ORIGIN (t0)
  la t0, framebuffer0
  la t1, width*height*2
-
  sd r0, 0 (t0)
  addi t1, -8
  bnez t1,-
  addi t0, 8
  lli a1, 0xffff
PageBorder:
  move a2, ra
macro page_box(evaluate x, evaluate y, evaluate w, evaluate h) {
  la t0, framebuffer0 + ({y}*width+{x})*2
  lli t1, {w}
  jal page_fill
  lli t2, {h}
}
  page_box(8, 4, 268, 4)
  page_box(8, 234, 268, 4)
  page_box(8, 8, 4, 226)
  page_box(272, 8, 4, 226)
  jr a2
  nop
page_not_yet:
  jr ra
  nop

// The code of the page failed itself: red border, the text so far stays
page_failed:
  jal PageBorder
  lli a1, 0xf801
-
  j -
  nop

page_fill:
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
  addi t0, width*2
  jr ra
  nop

// Shows the text so far. Keeps s8 and v1
PageText:
  la a0, framebuffer0 + (16*width+22)*2
  j VI.PrintDebugToScreen
  lli a1, 31

if {defined TEST_PLAY} {
TestPlay:
// Plays by itself on a console without hands: START three times, then both launchers until they are empty
  lli t0, 1
  ls_gp(sb t0, joy_present + 0)
  ls_gp(lw t0, frames_finished)
  lli t2, 0
  addi t1, t0, -800
  bgez t1, test_shoot
  andi t1, t0, 127
  addi t1, -8
  bgez t1, test_keys
  addi t1, t0, -480
  bltz t1, test_keys
  nop
  lui t2, 0x1000
  j test_keys
  nop
test_shoot:
  srl t1, t0, 6
  andi t1, 3
  lui t2, 0x0800
  srlv t2, t1
  andi t1, t0, 31
  sltiu t1, t1, 5
  beqz t1,+
  lui t1, 0x8000
  or t2, t1
+
  andi t1, t0, 31
  addi t1, -16
  sltiu t1, t1, 5
  beqz t1, test_keys
  lui t1, 0x4000
  or t2, t1
test_keys:
  dsll32 t2, t2, 0
  dsrl32 t2, t2, 0
  j Joy.test_played
  nop
}
}
