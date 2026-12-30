// Games with more than 8K of RAM behind the battery.
//
// All of it is saved, also when only half of it has a battery. The save goes into one of two slots of
// 32K, always the older one, and its header follows once the data has been read back. Switching off can
// only damage the save before the last. Without a slot the 8K of earlier versions are loaded. Those
// versions showed the same 8K in every bank.

// In place of the RAM of the MMC5 and of the buffers for ordinary saves
constant large_ram_size(0x8000)
constant large_ram(nes_mmc5_ram7)
constant large_copy(nes_mmc5_ram3)          // up to the end of nes_extra_ram_save_verify
constant large_verify(nes_extra_ram_save_copy)
constant large_verify_size(nes_extra_ram_size)
constant large_blocks(large_ram_size / autosave_block)
constant large_table(nes_extra_ram + large_blocks)
constant large_header(large_table + large_blocks * 16)
constant large_header_check(large_header + large_header_size)
constant large_count(large_header_check + large_header_size)  // of the last good save, 8 bytes
constant large_offset(large_count + 8)                        // how much has been read back
constant large_end(large_offset + 4)

if large_copy + large_ram_size != nes_extra_ram_save_copy {
  error "large_copy isn't in one piece"
}

constant large_slot0_cart_addr(sram_cart_addr)
constant large_header0_cart_addr(sram_cart_addr + 0x1'8000)
constant large_header_distance_shift(14)
constant large_mark(0x4e36'344c)

// Header: hash of the data, mark, size, count, sum of the three. The count is one higher with each
// save, and its lowest bit is the number of the slot.
constant large_header_size(32)
constant large_header_mark(8)
constant large_header_count(16)
constant large_header_sum(24)

scope LargeSave: {
// Returns the number of the last bank of 8K in v1, or 0 for games with 8K or less. If there are more,
// large_ram is empty and becomes the memory that gets saved.
Setup:
  lli v1, 0
  ls_gp(lbu t0, flags7)
  andi t0, 0b1100
  lli t1, 0b1000            // only NES 2.0 has the size
  bne t0, t1, setup_done
  ls_gp(lbu t0, nes_header + 10)

  lli t1, 0x90              // 32K with a battery
  beq t0, t1, setup_large
  lli v1, 3
  lli t1, 0x09              // 32K without one
  beq t0, t1, setup_large
  lli t1, 0x77              // 8K of each
  beq t0, t1, setup_large
  lli v1, 1
  lli t1, 0x80              // 16K
  beq t0, t1, setup_large
  lli t1, 0x08
  beq t0, t1, setup_large
  nop
setup_done:
  jr ra
  lli v1, 0

setup_large:
  la t0, large_ram
  lli t1, large_ram_size / 8
-
  sd r0, 0 (t0)
  addi t1, -1
  bnez t1,-
  addi t0, 8

  ls_gp(lbu t0, flags6)
  andi t0, 0b10
  beqz t0,+
  la t0, large_ram          // half after the jump
  ls_gp(sw t0, save_ram_8k_addr)
+
  jr ra
  nop

// Happens once at boot
Load:
  addi sp, 8
  sw ra, -8 (sp)
  la t0, large_count
  sd r0, 0 (t0)
  jal PI.SetSRAMTiming
  nop
  la a1, large_header
  jal read_header
  lli a3, 0
  la a1, large_header_check
  jal read_header
  lli a3, 1

// The one with the higher count first
try_slot:
  la a3, large_header
  ld t0, large_header_count (a3)
  ld t1, large_header_size + large_header_count (a3)
  sltu t2, t0, t1
  beqz t2,+
  nop
  move t0, t1
  addi a3, large_header_size
+
  beqz t0, no_slot
  andi t1, t0, 1
  sll t1, 15
  la a0, large_slot0_cart_addr
  addu a0, t1
  la a1, large_ram
  lli a2, large_ram_size
  jal PI.ReadSyncInvalidateDCache
  nop
  la a0, large_ram
  save_hash(large_ram_size)
  ld t0, 0 (a3)
  ld t1, large_header_count (a3)
  bne t0, v1, try_slot
  sd r0, large_header_count (a3)
  la t0, large_count
  j load_done
  sd t1, 0 (t0)

no_slot:
// A damaged slot may have left something
  la t0, large_ram
  lli t1, large_ram_size / 8
-
  sd r0, 0 (t0)
  addi t1, -1
  bnez t1,-
  addi t0, 8

  jal LoadExtraRAMFromSRAM.load_8k
  nop
  la t0, large_ram
  lli t1, (large_ram_size - nes_extra_ram_size) / 8
-
  ld t2, 0 (t0)
  sd t2, nes_extra_ram_size (t0)
  addi t1, -1
  bnez t1,-
  addi t0, 8
load_done:
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

// Reads the header of slot a3 to a1. Its count is 0 if it isn't good.
read_header:
  addi sp, 16
  sw ra, -8 (sp)
  sw a1, -16 (sp)
  la a0, large_header0_cart_addr
  sll t0, a3, large_header_distance_shift
  addu a0, t0
  jal PI.ReadSyncInvalidateDCache
  lli a2, large_header_size

  lw a1, -16 (sp)
  ld t0, 0 (a1)
  ld t1, large_header_mark (a1)
  ld t2, large_header_count (a1)
  ld t3, large_header_sum (a1)
  la t4, large_mark
  dsll32 t4, 0
  ori t4, large_ram_size
  bne t1, t4, header_bad
  daddu t0, t1
  daddu t0, t2
  bne t0, t3, header_bad
  andi t0, t2, 1
  beq t0, a3, header_read
  nop
header_bad:
  sd r0, large_header_count (a1)
header_read:
  lw ra, -8 (sp)
  jr ra
  addi sp, -16

// SaveExtraRAMToSRAM.start comes here
Start:
  addi sp, 8
  sw ra, -8 (sp)
  lli t0, 1
  ls_gp(sb t0, save_busy)
  ls_gp(sb r0, save_again)

  la t1, large_ram
  la t2, large_copy
  lli t0, large_ram_size
-
  ld t3, 0 (t1)
  ld t4, 8 (t1)
  addi t1, 16
  cache data_create_dirty_exclusive, 0 (t2)
  sd t3, 0 (t2)
  sd t4, 8 (t2)
  cache data_hit_write_back, 0 (t2)
  addi t0, -16
  bnez t0,-
  addi t2, 16

  la a0, large_copy
  save_hash(large_ram_size)
  la t0, large_header
  sd v1, 0 (t0)
  la t1, large_mark
  dsll32 t1, 0
  ori t1, large_ram_size
  sd t1, large_header_mark (t0)
  la t2, large_count
  ld t2, 0 (t2)
  daddi t2, 1
  sd t2, large_header_count (t0)
  daddu v1, t1
  daddu v1, t2
  sd v1, large_header_sum (t0)
  cache data_hit_write_back, 0 (t0)
  cache data_hit_write_back, 16 (t0)

  la t0, large_offset
  sw r0, 0 (t0)
  jal PI.SetSRAMTiming
  nop
  jal slot
  nop
  lw ra, -8 (sp)
  addi sp, -8
  la a1, large_copy
  lli a2, large_ram_size
// Tail call
  la a3, read_part
  j PI.WriteAsync
  nop

// Returns the cart address for the count in large_header in a0 and that of its header in t1
slot:
  la t0, large_header
  ld t0, large_header_count (t0)
  andi t0, 1
  sll t1, t0, large_header_distance_shift
  la a0, large_header0_cart_addr
  addu t1, a0
  sll t0, 15
  la a0, large_slot0_cart_addr
  jr ra
  addu a0, t0

// Read it back, which also shows whether there is any memory for saves
read_part:
  addi sp, 8
  sw ra, -8 (sp)
  la a1, large_verify
  lli a2, large_verify_size
  jal invalidate
  nop
  jal slot
  nop
  lw ra, -8 (sp)
  addi sp, -8
  la t0, large_offset
  lw t0, 0 (t0)
  addu a0, t0
// Tail call
  la a3, check_part
  j PI.ReadAsync
  nop

check_part:
  la t0, large_offset
  lw t1, 0 (t0)
  la t2, large_copy
  addu t2, t1
  addi t1, large_verify_size
  sw t1, 0 (t0)
  la t3, large_verify
  lli t4, large_verify_size
-
  ld t0, 0 (t2)
  ld v1, 0 (t3)
  addi t2, 8
  bne t0, v1, SaveExtraRAMToSRAM.failed
  addi t4, -8
  bnez t4,-
  addi t3, 8
  lli t0, large_ram_size
  bne t0, t1, read_part
  nop

  addi sp, 8
  sw ra, -8 (sp)
  jal slot
  nop
  lw ra, -8 (sp)
  addi sp, -8
  move a0, t1
  la a1, large_header
  lli a2, large_header_size
// Tail call
  la a3, header_written
  j PI.WriteAsync
  nop

header_written:
  addi sp, 8
  sw ra, -8 (sp)
  la a1, large_header_check
  lli a2, large_header_size
  jal invalidate
  nop
  jal slot
  nop
  lw ra, -8 (sp)
  addi sp, -8
  move a0, t1
// Tail call
  la a3, check_header
  j PI.ReadAsync
  nop

check_header:
  la t0, large_header
  lli t1, large_header_size
-
  ld t2, 0 (t0)
  ld t3, large_header_size (t0)
  bne t2, t3, SaveExtraRAMToSRAM.failed
  addi t1, -8
  bnez t1,-
  addi t0, 8

  la t0, large_header
  ld t1, large_header_count (t0)
  sd t1, large_count - large_header (t0)
  la t0, SaveExtraRAMToSRAM.finished
// Tail call
  j SaveExtraRAMToSRAM.saved
  nop

// a2 bytes at a1
invalidate:
  addu t0, a1, a2
-
  addi t0, -DCACHE_LINE
  bne t0, a1,-
  cache data_hit_invalidate, 0 (t0)
  jr ra
  nop
}
