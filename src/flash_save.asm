// Saves of homebrew games that write to their own flash.
//
// A save has the changed sectors, each with its number and length and without the FF at its end. It
// goes into the 8K of an ordinary save. When it doesn't fit there, it goes into one of two slots of
// 32K, always the older one, so that switching off can only damage the save before the last. From
// then on the 8K stay as they are. If an earlier version of the core changes them, its save is newer.

// The boards with a flash don't use the RAM of the MMC5, and the cartridge has 64K of SRAM before the
// other saves.
constant flash_slot0_cart_addr(sram_cart_addr)
constant flash_slot_size(0x8000)
constant flash_image(nes_mmc5_ram7)
constant flash_image_max(0x7800)
constant flash_header_size(64)
constant flash_image_hash(flash_image)
constant flash_image_mark(flash_image + 8)
constant flash_image_length(flash_image + 12)
constant flash_image_count(flash_image + 16)       // one higher with each save
constant flash_image_small0(flash_image + 24)      // hash of the 8K save, before and after it is written
constant flash_image_small1(flash_image + 32)
constant flash_verify(flash_image + flash_slot_size)
constant flash_sectors(flash_image + flash_image_max)  // numbers of the changed ones, 16 bits each
constant flash_max_sectors(128)
constant flash_saves(flash_sectors + flash_max_sectors * 2)  // the last count, 8 bytes
constant flash_small_hash(flash_saves + 8)
constant flash_large(flash_saves + 16)             // 1: saves don't go into the 8K any more
constant flash_told(flash_saves + 17)              // the player knows that a save doesn't fit
constant flash_sector_size(0x1000)
constant flash_small_mark(0x4e46'4c31)
constant flash_small_sectors(8)
constant flash_large_mark(0x4e46'4c32)
constant flash_rest(30 * 262 * scanline_pixels * ppu_div)
constant flash_count(board_regs + 9)               // of flash_sectors

scope FlashSave: {
// a0: number of a sector the game has changed. It is stored when the game leaves the flash alone for
// half a second.
Changed:
  addi sp, 8
  sw ra, -8 (sp)
  jal remember
  nop
  lw ra, -8 (sp)
  addi sp, -8
  la a0, flash_rest
  la a1, Store
  j Scheduler.ScheduleTaskFromNow
  lli a2, mapper_irq_task

remember:
  ls_gp(lbu t0, flash_count)
  la t1, flash_sectors
  move t2, t0
-
  beqz t2,+
  addi t2, -1
  lhu t3, 0 (t1)
  bne t3, a0,-
  addi t1, 2
  jr ra
  nop
+
  addi t0, 1
  sh a0, 0 (t1)
  jr ra
  ls_gp(sb t0, flash_count)

// a1: place in flash_sectors
// Returns the number in a0, the address in t1 and the length without the FF at the end in t2
// clobbers t3, t4
sector:
  lhu a0, 0 (a1)
  addi a1, 2
  sll t1, a0, 12
  ls_gp(lw t2, prgrom_start_phys)
  addu t1, t2
  lui t2, 0x8000
  or t1, t2
  addi t2, t1, flash_sector_size
  daddi t4, r0, -1
-
  beq t2, t1,+
  nop
  ld t3, -8 (t2)
  beql t3, t4,-
  addi t2, -8
+
  jr ra
  subu t2, t1

// Runs as a task
Store:
  ls_gp(lbu a2, flash_count)
  la a1, flash_sectors
  lli v1, 0
-
  jal sector
  addi a2, -1
  addi t2, 8
  bnez a2,-
  addu v1, t2

  la t0, flash_large
  lbu t0, 0 (t0)
  bnez t0, store_large
  sltiu t0, v1, nes_extra_ram_size - 8 + 1
  beqz t0, store_large
  ls_gp(lbu t0, flash_count)
  sltiu t0, t0, flash_small_sectors + 1
  beqz t0, store_large
  nop

// AutoSave finds the change
  la t0, nes_extra_ram
  la t1, flash_small_mark
  sw t1, 0 (t0)
  sw r0, 4 (t0)
  jal store_sectors
  addi t0, 8
  la a3, nes_extra_ram + nes_extra_ram_size
  jal clear_rest
  nop
  j Scheduler.FinishTask
  nop

store_large:
  ls_gp(lw t0, save_ram_8k_addr)
  beqz t0, store_done               // nothing gets saved
  sltiu t0, v1, flash_image_max - flash_header_size + 1
  beqz t0, too_large
  ls_gp(lbu t0, save_failed)
  bnez t0, store_done
  ls_gp(lbu t0, save_busy)
  bnez t0, store_later
  ls_gp(lhu t0, autosave_wait)      // the flashcart has to write the last save to the SD card first
  bnez t0, store_later
  nop

  la t0, flash_image
  la a3, flash_image + flash_header_size
  jal clear_rest
  nop
  jal store_sectors
  nop
  la t1, flash_image
  subu t2, t0, t1
  addi t2, 31
  srl t2, 5
  sll t2, 5
  jal clear_rest
  addu a3, t1, t2

  la t0, flash_image_mark
  la t1, flash_large_mark
  sw t1, 0 (t0)
  sw t2, flash_image_length - flash_image_mark (t0)
  la t1, flash_saves
  ld t1, 0 (t1)
  daddi t1, 1
  sd t1, flash_image_count - flash_image_mark (t0)
  ls_gp(ld t1, first_save_hash)
  sd t1, flash_image_small0 - flash_image_mark (t0)
  la a0, nes_extra_ram
  save_hash(nes_extra_ram_size)
  la t0, flash_image_small1
  sd v1, 0 (t0)
  la a0, flash_image
  lw a1, flash_image_length - flash_image (a0)
  srl a1, 5
  save_hash_blocks()
  la t0, flash_image
  sd v1, 0 (t0)

  lw a2, flash_image_length - flash_image (t0)
  addu t1, t0, a2
-
  addi t1, -DCACHE_LINE
  bne t1, t0,-
  cache data_hit_write_back, 0 (t1)

  lli t0, 1
  ls_gp(sb t0, save_busy)
  ls_gp(sb r0, save_again)
  la t1, flash_large
  sb t0, 0 (t1)
  jal PI.SetSRAMTiming
  nop
  jal slot
  nop
  la a1, flash_image
  lw a2, flash_image_length - flash_image (a1)
  la a3, written
  jal PI.WriteAsync
  nop
store_done:
  j Scheduler.FinishTask
  nop

store_later:
  la t0, flash_rest
  jal Scheduler.Yield
  daddu cycle_balance, t0
  j Store
  nop

// The last save stays as it is
too_large:
  la t0, flash_told
  lbu t1, 0 (t0)
  bnez t1, store_done
  lli t1, 1
  sb t1, 0 (t0)
  la t0, TooLargeHeader
  jal show_message
  nop
  j Scheduler.FinishTask
  nop

TooLargeHeader:
  la a0, too_large_msg
// Tail call
  j PrintStr0
  nop

// Writes all sectors to t0 and returns the end there
store_sectors:
  addi sp, 8
  sw ra, -8 (sp)
  ls_gp(lbu a2, flash_count)
  la a1, flash_sectors
store_sector:
  jal sector
  addi a2, -1
  sw a0, 0 (t0)
  addi t3, t2, 1            // 0 is the end
  sw t3, 4 (t0)
  addi t0, 8
-
  beqz t2,+
  addi t2, -8
  ld t3, 0 (t1)
  addi t1, 8
  sd t3, 0 (t0)
  j -
  addi t0, 8
+
  bnez a2, store_sector
  nop
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

// From t0 to a3. Leaves a3 in t0.
clear_rest:
  beq t0, a3,+
  nop
  sd r0, 0 (t0)
  j clear_rest
  addi t0, 8
+
  jr ra
  nop

// Returns the cart address for the count in flash_image in a0
slot:
  la t0, flash_image_count
  ld t0, 0 (t0)
  la a0, flash_slot0_cart_addr
  andi t0, 1
  sll t0, 15
  jr ra
  addu a0, t0

written:
  la t0, flash_image_length
  lw a2, 0 (t0)
  la a1, flash_verify
  addu t1, a1, a2
-
  addi t1, -DCACHE_LINE
  bne t1, a1,-
  cache data_hit_invalidate, 0 (t1)
  addi sp, 8
  sw ra, -8 (sp)
  jal slot
  nop
  lw ra, -8 (sp)
  addi sp, -8
// Tail call
  la a3, check
  j PI.ReadAsync
  nop

check:
  la t0, flash_image
  la t1, flash_verify
  lw t2, flash_image_length - flash_image (t0)
-
  ld t3, 0 (t0)
  addi t0, 8
  ld t4, 0 (t1)
  bne t3, t4, SaveExtraRAMToSRAM.failed
  addi t2, -8
  bnez t2,-
  addi t1, 8

  la t0, flash_image_count
  ld t1, 0 (t0)
  la t0, flash_saves
  sd t1, 0 (t0)
  lli t0, autosave_pause
  ls_gp(sh t0, autosave_wait)
  ls_gp(sb r0, save_failed)
  ls_gp(sb r0, save_busy)
// The player asked for a save in the meantime
  ls_gp(lbu t0, save_again)
  bnez t0, SaveExtraRAMToSRAM.start
  nop
  jr ra
  nop

// Puts the saved sectors back into the program, once that and the 8K are loaded
Load:
  addi sp, 8
  sw ra, -8 (sp)
  ls_gp(sb r0, flash_count)
  la a0, nes_extra_ram
  save_hash(nes_extra_ram_size)
  la t0, flash_saves
  sd r0, 0 (t0)
  sd v1, flash_small_hash - flash_saves (t0)
  sh r0, flash_large - flash_saves (t0)

// The slot with the higher count is newer
  jal read_slot
  lli a3, 0
  la t0, flash_verify
  sd v1, 0 (t0)
  jal read_slot
  lli a3, 1
  la t0, flash_verify
  ld t1, 0 (t0)
  sltu t0, v1, t1
  beqz t0, slot_chosen          // slot 1 is in the image already
  nop
  jal read_slot
  lli a3, 0
slot_chosen:
  beqz v1, load_small
  la t0, flash_saves  // half after the jump
  sd v1, 0 (t0)
  lli t1, 1
  sb t1, flash_large - flash_saves (t0)

  ld t0, flash_small_hash - flash_saves (t0)
  la a1, flash_image
  ld t1, flash_image_small0 - flash_image (a1)
  ld t2, flash_image_small1 - flash_image (a1)
  lw a3, flash_image_length - flash_image (a1)
  addu a3, a1
  beq t0, t1, load_sector
  addi a1, flash_header_size
  beq t0, t2, load_sector
  nop

load_small:
  la a1, nes_extra_ram
  la a3, nes_extra_ram + nes_extra_ram_size
  lw t0, 0 (a1)
  la t1, flash_small_mark
  bne t0, t1, load_done
  addi a1, 8
load_sector:
  beq a1, a3, load_done
  nop
  lw a0, 0 (a1)
  lw a2, 4 (a1)
  addi a1, 8
  beqz a2, load_done
  addi a2, -1
// Only what store_sectors writes
  sltiu t0, a2, flash_sector_size + 1
  beqz t0, load_done
  andi t0, a2, 7
  bnez t0, load_done
  addu t0, a1, a2
  sltu t0, a3, t0
  bnez t0, load_done
  ls_gp(lw t1, prgrom_mask)
  srl t1, 12
  sltu t0, t1, a0
  bnez t0, load_done
  nop
  jal remember
  nop
  sll t1, a0, 12
  ls_gp(lw t2, prgrom_start_phys)
  addu t1, t2
  lui t2, 0x8000
  or t1, t2
  lli t2, flash_sector_size
-
  beqz a2,+
  daddi t3, r0, -1
  ld t3, 0 (a1)
  addi a1, 8
  addi a2, -8
+
  sd t3, 0 (t1)
  addi t2, -8
  bnez t2,-
  addi t1, 8
  j load_sector
  nop
load_done:
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

// Reads slot a3 into the image. Returns its count in v1, 0 if it isn't a whole save.
read_slot:
  addi sp, 8
  sw ra, -8 (sp)
  la a0, flash_slot0_cart_addr
  sll t0, a3, 15
  addu a0, t0
  la a1, flash_image
  lli a2, flash_image_max
  jal PI.ReadSyncInvalidateDCache
  nop

  la a0, flash_image
  lw t0, flash_image_mark - flash_image (a0)
  la t1, flash_large_mark
  bne t0, t1, slot_bad
  lw a1, flash_image_length - flash_image (a0)
  andi t0, a1, 31
  bnez t0, slot_bad
  sltiu t0, a1, flash_image_max + 1
  beqz t0, slot_bad
  sltiu t0, a1, flash_header_size
  bnez t0, slot_bad
  srl a1, 5
  ld a2, 0 (a0)
  sd r0, 0 (a0)
  save_hash_blocks()
  bne v1, a2, slot_bad
  la t0, flash_image_count  // half after the jump
  j slot_read
  ld v1, 0 (t0)
slot_bad:
  lli v1, 0
slot_read:
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

too_large_msg:
  db " Save too large \n",0
align(4)
}
