// The SST39SF040 flash that holds the program of some homebrew boards. Games erase and program its
// sectors to save. Include it inside the scope of the mapper, and call InitFlash at the start.
//
// The changed sectors go into the 8K for a save, each with its number and length and without the FF
// at its end. Sectors that don't fit any more are not saved.

constant flash_state(board_regs + 8)
constant flash_count(board_regs + 9)
constant flash_sectors(board_regs + 10)    // numbers of the changed ones, 16 bits each
constant flash_max_sectors(8)
constant flash_sector_size(0x1000)
constant flash_save_mark(0x4e46'4c31)
constant flash_rest(30 * 262 * scanline_pixels * ppu_div)

// States
constant flash_program(3)
constant flash_erase(6)

InitFlash:
  ls_gp(sh r0, flash_state)     // and the count
  la_gp(t0, FlashLoad)
  jr ra
  ls_gp(sw t0, save_loaded_cb)

// cpu_t0: value
// a1: address in the flash
FlashWrite:
  ls_gp(lw t0, prgrom_mask)
  ls_gp(lbu t3, flash_state)
  and a1, t0
  lli t0, flash_program
  beq t3, t0, program
  lli t0, flash_erase
  beq t3, t0, erase

// The steps before that: AA to 5555, 55 to 2AAA, a command to 5555, and the first two again to erase
  andi t2, a1, 0x7fff
  lli t1, 0x5555
  andi t0, t3, 1
  srlv t1, t0
  bne t2, t1, flash_set_state
  lli t4, 0
  lli t1, 2
  beq t3, t1, command
  lli t1, 0xaa
  srlv t1, t0
  bne cpu_t0, t1, flash_set_state
  nop
  j flash_set_state
  addi t4, t3, 1
command:
  lli t0, 0xa0
  beq cpu_t0, t0, flash_set_state
  lli t4, flash_program
  lli t0, 0x80
  beq cpu_t0, t0, flash_set_state
  lli t4, 4
  lli t4, 0
flash_set_state:
  jr ra
  ls_gp(sb t4, flash_state)

// Programming can only clear bits
program:
  ls_gp(lw t0, prgrom_start_phys)
  lui t1, 0x8000
  or t0, t1
  addu t0, a1
  lbu t1, 0 (t0)
  and t1, cpu_t0
  j flash_changed
  sb t1, 0 (t0)

erase:
  lli t0, 0x30
  bne cpu_t0, t0, flash_set_state
  lli t4, 0
  srl t1, a1, 12
  sll t1, 12
  ls_gp(lw t0, prgrom_start_phys)
  addu t0, t1
  lui t1, 0x8000
  or t0, t1
  daddi t2, r0, -1
  lli t1, flash_sector_size
-
  sd t2, 0 (t0)
  addi t1, -8
  bnez t1,-
  addi t0, 8

// The sector of a1 has changed. It is stored when the game leaves the flash alone for half a second.
flash_changed:
  ls_gp(sb r0, flash_state)
  srl a0, a1, 12
  sw ra, 0 (sp)
  jal flash_remember
  addi sp, 8
  addi sp, -8
  lw ra, 0 (sp)
  la a0, flash_rest
  la_gp(a1, FlashStore)
  j Scheduler.ScheduleTaskFromNow
  lli a2, mapper_irq_task

// a0: number of a sector
flash_remember:
  ls_gp(lbu t0, flash_count)
  la_gp(t1, flash_sectors)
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
  addi t3, t0, -flash_max_sectors
  beqz t3,+
  addi t0, 1
  sh a0, 0 (t1)
  ls_gp(sb t0, flash_count)
+
  jr ra
  nop

FlashStore:
  la t0, nes_extra_ram
  la a3, nes_extra_ram + nes_extra_ram_size
  la t1, flash_save_mark
  sw t1, 0 (t0)
  sw r0, 4 (t0)
  addi t0, 8
  ls_gp(lbu a2, flash_count)
  la_gp(a1, flash_sectors)
store_sector:
  beqz a2, store_rest
  addi a2, -1
  lhu a0, 0 (a1)
  addi a1, 2
  sll t1, a0, 12
  ls_gp(lw t2, prgrom_start_phys)
  addu t1, t2
  lui t2, 0x8000
  or t1, t2
// Length without the FF at the end
  addi t2, t1, flash_sector_size
  daddi t4, r0, -1
-
  beq t2, t1,+
  nop
  ld t3, -8 (t2)
  beql t3, t4,-
  addi t2, -8
+
  subu t2, t1
  addu t3, t0, t2
  addi t3, 8
  sltu t3, a3, t3
  bnez t3, store_sector
  nop
  sw a0, 0 (t0)
  addi t3, t2, 1            // 0 is the end
  sw t3, 4 (t0)
  addi t0, 8
-
  beqz t2, store_sector
  addi t2, -8
  ld t3, 0 (t1)
  addi t1, 8
  sd t3, 0 (t0)
  j -
  addi t0, 8
store_rest:
  beq t0, a3,+
  nop
  sd r0, 0 (t0)
  j store_rest
  addi t0, 8
+
  j Scheduler.FinishTask
  nop

// Puts the saved sectors back into the program, once both are loaded
FlashLoad:
  addi sp, 8
  sw ra, -8 (sp)
  la a1, nes_extra_ram
  la a3, nes_extra_ram + nes_extra_ram_size
  lw t0, 0 (a1)
  la t1, flash_save_mark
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
// Only what FlashStore writes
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
  jal flash_remember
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
