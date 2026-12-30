// Code of the lab block, see lab_data.asm. Lies outside the memory of a release build.

// One write to `event` is what the test program sees.
// {block}: register with the block's address
macro lab_event(evaluate code, evaluate block, evaluate tmp) {
  lli {tmp}, {code}
  sw {tmp}, LAB_OFFSET_EVENT ({block})
}

scope Lab {
// After the mapper is set up, before the first instruction
Init:
  addi sp, 8
  sw ra, -8 (sp)

// 4 or 8 MB?
  la t0, 0xa060'0000
  la t1, 0x4c41'4221
  sw t1, 0 (t0)
  sw r0, 0x10 (t0)
  lw t2, 0 (t0)
  la s8, LAB_ADDRESS_8MB | 0xa000'0000
  lui t4, 0x80
  beq t1, t2,+
  nop
  la s8, lab_block_4mb | 0xa000'0000
  lui t4, 0x40
+
  ls_gp(sw s8, lab_block)

// The block may hold what an earlier run left
  move t0, s8
  lui t1, lab_block_size >> 16
  add t1, t0
-
  sd r0, 0 (t0)
  addi t0, 8
  bne t0, t1,-
  nop

  sw t4, LAB_OFFSET_MEMORY (s8)
  la t0, LAB_VERSION
  sw t0, LAB_OFFSET_VERSION (s8)
if {defined LAB_CHECKING} {
  lli t1, LAB_BUILD_CHECKING
} else {
  lli t1, LAB_BUILD_TIMED
}
if {defined PAL_NES} {
  la t0, (LAB_SYSTEM_NES << 24) | (1 << 8)
} else {
  la t0, LAB_SYSTEM_NES << 24
}
  sll t1, 16
  or t0, t1
  sw t0, LAB_OFFSET_SYSTEM (s8)
  la_gp(t0, lab_commit)
evaluate rep_i(0)
while {rep_i} < 6 {
  lw t1, {rep_i} * 4 (t0)
  sw t1, LAB_OFFSET_COMMIT + {rep_i} * 4 (s8)
evaluate rep_i({rep_i}+1)
}
  lui t0, lab_block_size >> 16
  sw t0, LAB_OFFSET_SIZE (s8)
  la t0, (256 << 16) | 240
  sw t0, LAB_OFFSET_PICTURE_WIDTH (s8)
if {defined LAB_CHECKING} {
  lui t0, 0x0100
  sw t0, LAB_OFFSET_PICTURE_FORM (s8)
}
macro lab_table(field, evaluate offset, evaluate count) {
  la t0, {offset}
  sw t0, LAB_OFFSET_{field} (s8)
  la t0, {count}
  sw t0, LAB_OFFSET_{field} + 4 (s8)
}
  lab_table(INPUTS, lab_inputs, 0)
  lab_table(FRAME_RING, lab_frame_ring, lab_frame_ring_size)
  lab_table(PICTURE_RING, lab_picture_ring, lab_picture_ring_size)

  ls_gp(sw r0, lab_waited)
  ls_gp(sw r0, lab_poll_time)
  ls_gp(sw r0, lab_pictures)
  ls_gp(sb r0, lab_nmi)
  la_gp(t0, lab_audio_regs)
  sd r0, 0 (t0)
  sd r0, 8 (t0)
  sd r0, 16 (t0)
  jal MemoryTable
  nop
  jal ReadJob
  nop

  jal CopyRecords
  nop
  mfc0 t0, Count
  ls_gp(sw t0, lab_last_time)
  lw t1, LAB_OFFSET_SYSTEM (s8)
  lli t0, LAB_STATE_RUNNING
  or t0, t1
  sw t0, LAB_OFFSET_SYSTEM (s8)
  la t0, LAB_MAGIC
  sw t0, LAB_OFFSET_MAGIC (s8)
  lab_event(LAB_EVENT_START, s8, t0)

  lw ra, -8 (sp)
  jr ra
  addi sp, -8

macro lab_memory(evaluate id, evaluate form, evaluate size, evaluate extra) {
// t0: address, t9: place in the table
  la t1, ({id} << 24) | ({form} << 16)
  sw t1, 0 (t9)
  sw t0, LAB_MEMORY_ADDRESS (t9)
  la t1, {size}
  sw t1, LAB_MEMORY_SIZE (t9)
  la t1, {extra}
  sw t1, LAB_MEMORY_EXTRA (t9)
  addi t9, LAB_MEMORY_ENTRY
}

// s8: block
MemoryTable:
  addi t9, s8, lab_memories
  la t0, (low_page_ram_base + nes_ram - low_page_base) | 0x8000'0000
  lab_memory(LAB_WORK_RAM, 0, 0x800, 0)
  la t0, ppu_ram
  lab_memory(LAB_VIDEO_MEMORY, 0, 0x800, 0)
  ls_gp(lbu t2, flags6)
  andi t3, t2, 0b1000
  beqz t3,+
  la t0, four_screen_ram  // half after the jump
  lab_memory(LAB_VIDEO_MEMORY, 0, 0x800, 0x800)
+
  la_gp(t0, palette_ram)
  lab_memory(LAB_PALETTE, 0, 0x20, 0)
  la_gp(t0, oam)
  lab_memory(LAB_SPRITE_MEMORY, 0, 0x100, 0)
  la_gp(t0, lab_picture_record)
  lab_memory(LAB_PICTURE_REGISTERS, 1, 0x20, 0)
  la_gp(t0, lab_audio_regs)
  lab_memory(LAB_AUDIO_REGISTERS, 0, 0x18, 0)
  la_gp(t0, lab_cpu_record)
  lab_memory(LAB_CPU_REGISTERS, 1, 0x10, 0)
  andi t3, t2, 0b10
  beqz t3,+
  ls_gp(lw t0, save_ram_8k_addr)
  lab_memory(LAB_SAVE_MEMORY, 0, nes_extra_ram_size, 0)
  la t1, large_ram
  bne t0, t1,+
  lli t1, large_ram_size
  sw t1, LAB_MEMORY_SIZE - LAB_MEMORY_ENTRY (t9)
+
  la t0, nes_rom
  lab_memory(LAB_PROGRAM_ROM, 0, 0, 0)
  ls_gp(lbu t1, prgrom_page_count)
  sll t1, prgrom_page_shift
  sw t1, LAB_MEMORY_SIZE - LAB_MEMORY_ENTRY (t9)
  ls_gp(lbu t1, chrrom_page_count)
  bnez t1,+
  la t0, chrram  // half after the jump
  lab_memory(LAB_PATTERN_RAM, 0, 0x2000, 0)
+
  lli t0, lab_memories
  sw t0, LAB_OFFSET_MEMORIES (s8)
  sub t9, s8
  addi t9, -lab_memories
  srl t9, 4
  jr ra
  sw t9, LAB_OFFSET_MEMORIES + 4 (s8)

// Reads the word at {offset} of the job
macro lab_job_word(evaluate reg, evaluate offset) {
  pi_wait(t8, {reg})
  lw {reg}, {offset} (a3)
}

// s8: block
ReadJob:
  lui t8, PI_BASE
  la a3, lab_cart + LAB_JOB_ROM
  addiu t0, r0, -1
  ls_gp(sw t0, lab_end_frame)
  lab_job_word(t0, 0)
  la t1, LAB_JOB_MAGIC
  beq t0, t1,+
  nop
  jr ra
  nop
+
  lab_job_word(t0, LAB_JOB_VERSION)
  srl t0, 16
  lli t1, LAB_VERSION >> 16
  lli a0, 1
  bne t0, t1, Fail
  nop
  lab_job_word(t0, LAB_JOB_INPUTS)
  sltiu t1, t0, LAB_JOB_INPUT_LIMIT + 1
  beqz t1, Fail
  ls_gp(sw t0, lab_input_count)
  sw t0, LAB_OFFSET_INPUTS + 4 (s8)
  lli t1, 1
  sw t1, LAB_OFFSET_INPUT_SOURCE (s8)
  lab_job_word(t1, LAB_JOB_END)
  ls_gp(sw t1, lab_end_frame)

// Let the core write to cartridge memory. This is the only command a lab build sends to the
// SummerCart64. It is not kept and touches neither the card nor the flash memory.
  la t2, lab_card
macro lab_card_write(evaluate offset, evaluate value) {
  la t0, {value}
  sw t0, {offset} (t2)
  pi_wait(t8, t1)
}
  pi_wait(t8, t1)
  lab_card_write(lab_card_key, 0)
  lab_card_write(lab_card_key, 0x5f55'4e4c)
  lab_card_write(lab_card_key, 0x4f43'4b5f)
  lab_card_write(lab_card_data0, 1)       // setting: writes to cartridge memory
  lab_card_write(lab_card_data1, 1)       // on
  lab_card_write(0, 0x43)                 // command: change a setting
card_busy:
  pi_wait(t8, t1)
  lw t0, 0 (t2)
  bltz t0, card_busy
  nop

// The results of an earlier run are not valid any more
  la t2, lab_cart + LAB_RESULT_END_ROM
  pi_wait(t8, t1)
  sw r0, 0 (t2)

// Input table
  ls_gp(lw t0, lab_input_count)
  addi t2, s8, lab_inputs
  addi t4, a3, LAB_JOB_ENTRIES
  sll t0, 4
  add t0, t4
copy_input:
  beq t4, t0, input_copied
  nop
  pi_wait(t8, t1)
  lw t1, 0 (t4)
  addi t4, 4
  sw t1, 0 (t2)
  j copy_input
  addi t2, 4
input_copied:

// Memory at power-on. The table has the memories in the order of the fill.
  addi t9, s8, lab_memories
  lw t4, LAB_OFFSET_MEMORIES + 4 (s8)
fill_memory:
  lbu t0, LAB_MEMORY_ID (t9)
  lli t1, (1 << LAB_WORK_RAM) | (1 << LAB_VIDEO_MEMORY) | (1 << LAB_SPRITE_MEMORY) | (1 << LAB_SAVE_MEMORY) | (1 << LAB_PATTERN_RAM)
  srlv t1, t0
  andi t1, 1
  beqz t1, fill_next
  nop
  lab_job_word(t3, LAB_JOB_FILL_KIND)
  srl t3, 24
  lab_job_word(a0, LAB_JOB_FILL_VALUE)
  lw t0, LAB_MEMORY_ADDRESS (t9)
  lw t1, LAB_MEMORY_SIZE (t9)
  add t1, t0
  beqz t3, fill_loop      // 0
  lli a1, 0
  subi t3, 1
  bnez t3, fill_loop      // 2
  ori a1, a0, 1
  andi a1, a0, 0xff       // 1
  sll a2, a1, 8
  or a1, a2
  sll a2, a1, 16
  or a1, a2
fill_loop:
  subi t2, t3, 1
  bnez t2,+
  nop
  sll a2, a1, 13
  xor a1, a2
  srl a2, a1, 17
  xor a1, a2
  sll a2, a1, 5
  xor a1, a2
+
  sw a1, 0 (t0)
  addi t0, 4
  bne t0, t1, fill_loop
  nop
fill_next:
  addi t4, -1
  bnez t4, fill_memory
  addi t9, LAB_MEMORY_ENTRY
// Three bits of each attribute byte do not exist
  la_gp(t0, oam)
  lli t1, 64
-
  lbu t2, 2 (t0)
  andi t2, 0xe3
  sb t2, 2 (t0)
  addi t1, -1
  bnez t1,-
  addi t0, 4
  jr ra
  nop

// a0: error
Fail:
  ls_gp(lw t1, lab_block)
  sw a0, LAB_OFFSET_ERROR (t1)
  sw a0, LAB_OFFSET_VALUE0 (t1)
  lw t0, LAB_OFFSET_SYSTEM (t1)
  ori t0, LAB_STATE_FAILED
  sw t0, LAB_OFFSET_SYSTEM (t1)
  la t0, LAB_MAGIC
  sw t0, LAB_OFFSET_MAGIC (t1)
  lab_event(LAB_EVENT_FAILED, t1, t0)
-
  j -
  nop

// Writes down the CPU and picture registers.
// clobbers t0-t3
CopyRecords:
  la_gp(t3, lab_cpu_record)
  lw t0, cpu_mpc_base (r0)
  subu t0, cpu_mpc, t0
  sh t0, 0 (t3)
  sb cpu_acc, 2 (t3)
  sb cpu_x, 3 (t3)
  sb cpu_y, 4 (t3)
  lbu t0, cpu_stack (r0)
  sb t0, 5 (t3)
  get_flags(t0, t1, t2)
  andi t0, 0b1110'1111
  ori t0, 0b0010'0000
  sb t0, 6 (t3)
  lbu t0, irq_pending (r0)
  move t2, t0
  lbu t0, nmi_pending (r0)
  beqz t0,+
  nop
  ori t2, 8
+
  sb t2, 7 (t3)
  ld t0, target_cycle (r0)
  lli t1, cpu_div
  dadd t0, cycle_balance
  ddivu t0, t1
  mflo t0
  sd t0, 8 (t3)

  la_gp(t3, lab_picture_record)
  lbu t0, ppu_ctrl (r0)
  sb t0, 0 (t3)
  lbu t0, ppu_mask (r0)
  sb t0, 1 (t3)
  lbu t0, ppu_status (r0)
// The overflow flag gets there when the game reads it
  ld t2, ppu_overflow_cycle (r0)
  ld t1, target_cycle (r0)
  bltz t2,+
  dadd t1, cycle_balance
  dsub t1, t2
  bltz t1,+
  nop
  ori t0, 0b0010'0000
+
  andi t0, 0b1110'0000
  sb t0, 2 (t3)
  lbu t0, oam_addr (r0)
  sb t0, 3 (t3)
  sh ppu_vaddr, 4 (t3)
  lhu t0, ppu_scroll (r0)
  sh t0, 6 (t3)
  lbu t0, ppu_fine_x_scroll (r0)
  sb t0, 8 (t3)
  lbu t0, ppu_scroll_latch (r0)
  sb t0, 9 (t3)
  lbu t0, ppu_read_buffer (r0)
  sb t0, 0xa (t3)
  jr ra
  nop

// Called when vertical blank begins, from the picture unit.
// clobbers t0-t4, t8, t9, a0-a3
FrameEnd:
  addi sp, 8
  sw ra, -8 (sp)
  sw s8, -4 (sp)
  ls_gp(lw s8, lab_block)

  lw t4, LAB_OFFSET_FRAME (s8)
  la t1, lab_frame_ring
  andi t0, t4, lab_frame_ring_size - 1
  sll t0, 5
  add t0, t1
  add t9, t0, s8

  mfc0 t0, Count
  ls_gp(lw t1, lab_last_time)
  ls_gp(lw t2, lab_waited)
  ls_gp(sw t0, lab_last_time)
  ls_gp(sw r0, lab_waited)
  sw t4, LAB_RING_FRAME (t9)
  sw t0, LAB_RING_TIME (t9)
  subu t0, t1
  subu t0, t2
  sw t0, LAB_RING_WORK (t9)
  ls_gp(lw t0, lab_poll_time)
  sw t0, LAB_RING_POLL_TIME (t9)
if !{defined PROFILE_RDP} {
  ls_gp(lw t0, frame_ppu_rsp_cycles)
  ls_gp(lw t1, frame_apu_rsp_cycles)
  addu t0, t1
  sw t0, LAB_RING_RSP (t9)
  lli t0, 0b0011'0000     // work and RSP are measured
}
  sw t0, LAB_RING_SAMPLES (t9)

  addi t4, 1
  sw t4, LAB_OFFSET_FRAME (s8)
  jal CopyRecords
  nop
  sw t4, LAB_OFFSET_VALUE0 (s8)
  lab_event(LAB_EVENT_FRAME, s8, t0)

  ls_gp(lw t0, lab_end_frame)
  beq t0, t4, Done
  nop
  lw ra, -8 (sp)
  lw s8, -4 (sp)
  jr ra
  addi sp, -8

// Leaves the block in cartridge memory and stops
Done:
  lw t0, LAB_OFFSET_SYSTEM (s8)
  srl t0, 8
  sll t0, 8
  ori t0, LAB_STATE_DONE
  sw t0, LAB_OFFSET_SYSTEM (s8)
  mtc0 r0, Status
  lui t8, PI_BASE
  pi_wait(t8, t0)
  la t1, 0x1fff'ffff
  and t0, s8, t1
  sw t0, PI_DRAM_ADDR (t8)
  la t0, rom_cart_addr + LAB_RESULT_ROM
  sw t0, PI_CART_ADDR (t8)
  la t0, lab_block_size - 1
  sw t0, PI_RD_LEN (t8)
  pi_wait(t8, t0)
  la t1, lab_cart + LAB_RESULT_END_ROM
  la t0, lab_block_size
  sw t0, 4 (t1)
  pi_wait(t8, t0)
  la t0, LAB_RESULT_MAGIC
  sw t0, 0 (t1)
  pi_wait(t8, t0)
  lab_event(LAB_EVENT_DONE, s8, t0)
-
  j -
  nop

// The game let go of the strobe line. The controllers return `input` from now on.
// clobbers t0-t4, t8, t9, a0-a3
Poll:
  addi sp, 8
  sw ra, -8 (sp)
  sw s8, -4 (sp)
  ls_gp(lw s8, lab_block)
  mfc0 t0, Count
  ls_gp(sw t0, lab_poll_time)

  lw t4, LAB_OFFSET_POLLS (s8)
  lw t0, LAB_OFFSET_INPUT_SOURCE (s8)
  subi t0, 1
  bnez t0,+
  nop
  jal JobInput
  nop
+
  addi t0, t4, 1
  sw t0, LAB_OFFSET_POLLS (s8)
  jal CopyRecords
  nop
  sw t4, LAB_OFFSET_VALUE0 (s8)
  lab_event(LAB_EVENT_POLL, s8, t0)

  lw t0, LAB_OFFSET_INPUT_SOURCE (s8)
  beqz t0,+
  lw t0, LAB_OFFSET_INPUT (s8)
  srl t1, t0, 16
  ori t1, 0xff
  andi t2, t0, 0xff00
  ori t2, 0xff
  ls_gp(sh t1, joy_shift + 0*2)
  ls_gp(sh t2, joy_shift + 1*2)
+
  lw ra, -8 (sp)
  lw s8, -4 (sp)
  jr ra
  addi sp, -8

// Buttons of this poll from the job's table.
// t4: poll number, s8: block. Keeps both
JobInput:
  lui t0, 0x2000
  subu a0, s8, t0         // cached, nobody writes there
  addi a0, lab_inputs
  ls_gp(lw t0, lab_input_count)
  sll t0, 4
  add a1, a0, t0
  lw a2, LAB_OFFSET_FRAME (s8)
  lli t8, 0
-
  beq a0, a1,+
  lbu t0, LAB_INPUT_KIND (a0)
  move t1, a2
  beqz t0, input_time
  lw t2, LAB_INPUT_START (a0)
  move t1, t4
input_time:
  subu t1, t2             // time since the start of the entry
  lw t2, LAB_INPUT_LENGTH (a0)
  sltu t1, t2
  beqz t1, input_next
  lbu t0, LAB_INPUT_PLAYER (a0)
  lhu t1, LAB_INPUT_BUTTONS (a0)
  lli t2, 16
  bnez t0, input_second
  nop
  sllv t1, t2
input_second:
  or t8, t1
input_next:
  j -
  addi a0, LAB_INPUT_ENTRY
+
  jr ra
  sw t8, LAB_OFFSET_INPUT (s8)

// The first instruction of the NMI handler is next.
// clobbers t0-t4
Vblank:
  addi sp, 8
  sw ra, -8 (sp)
  jal CopyRecords
  ls_gp(sb r0, lab_nmi)
  ls_gp(lw t1, lab_block)
  lw t0, LAB_OFFSET_FRAME (t1)
  sw t0, LAB_OFFSET_VALUE0 (t1)
  lab_event(LAB_EVENT_VBLANK, t1, t0)
  lw ra, -8 (sp)
  jr ra
  addi sp, -8
}
