// Loading and saving the cartridge RAM. Constants and variables are in save_data.asm.

// This only happens once at boot, before the scheduler gets going,
// so it is simpler to read synchronously.
scope LoadExtraRAMFromSRAM: {
  ls_gp(lw t0, save_ram_8k_addr)
  bnez t0,+
  nop
  jr ra
  nop
+
  ls_gp(sw r0, save_show)   // and the three flags after it
  la t1, large_ram
  beq t0, t1, LargeSave.Load
  ls_gp(sb r0, save_recovered)

load_8k:
  addi sp, 8
  sw ra, -8 (sp)

  jal PI.SetSRAMTiming
  nop

  la a0, second_save_state_cart_addr
  la a1, second_save_hash
  cache data_hit_invalidate, 0 (a1)
  cache data_hit_invalidate, 16 (a1)
  jal PI.ReadSync
  lli a2, second_save_state_size

// The first copy is good when header and footer are there
  la a0, sram_save_header_cart_addr
  jal read_mark
  lli a2, sram_save_header_size
  ls_gp(ld t0, sram_save_header)
  bne t0, t1, no_first_copy
  la a0, sram_save_footer_cart_addr  // half after the jump
  jal read_mark
  lli a2, sram_save_footer_size
  ls_gp(ld t0, sram_save_footer)
  bne t0, t1, no_first_copy
  la a0, sram_save_data_cart_addr  // half after the jump
  jal read_copy
  nop

// Was the core switched off before the first copy had the last save?
  jal is_second_in_use
  nop
  beqz t0, first_loaded
  ls_gp(ld t0, first_save_hash)
  beq t0, v1, try_second
  ls_gp(ld t0, second_save_hash)
  beq t0, v1, try_second
  nop
// An earlier version of the core has saved since then. That save is newer.
first_loaded:
  j end
  ls_gp(sd v1, first_save_hash)

no_first_copy:
  jal is_second_in_use
  nop
  bnez t0, read_second_copy
  lli t1, 0
  j end
  ls_gp(sd r0, first_save_hash)

try_second:
  lli t1, 1
read_second_copy:
  ls_gp(sb t1, save_first_good)
  la a0, second_save_cart_addr
  jal read_copy
  nop
  ls_gp(ld t0, second_save_hash)
  bne t0, v1, second_bad
  lli t0, 1
  j end
  ls_gp(sb t0, save_recovered)

second_bad:
  ls_gp(lbu t0, save_first_good)
  beqz t0, clear_ram
  la a0, sram_save_data_cart_addr  // half after the jump
  jal read_copy
  nop
  j end
  ls_gp(sd v1, first_save_hash)

clear_ram:
  ls_gp(lw t0, save_ram_8k_addr)
  lli t1, nes_extra_ram_size / 8
-
  sd r0, 0 (t0)
  addi t1, -1
  bnez t1,-
  addi t0, 8
  ls_gp(sd r0, first_save_hash)

end:
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

// Returns the 8 bytes at a0 in t1
read_mark:
  addi sp, 8
  sw ra, -8 (sp)
  la a1, nes_extra_ram_save_verify
  jal PI.ReadSync
  cache data_hit_invalidate, 0 (a1)
  la t3, nes_extra_ram_save_verify
  ld t1, 0 (t3)
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

// Returns not 0 in t0 if the first copy may be incomplete
is_second_in_use:
  ls_gp(ld t0, second_save_state)
  la t1, second_save_in_use
  xor t0, t1
  jr ra
  sltiu t0, 1

// Reads the copy at a0 and returns its hash in v1
read_copy:
  addi sp, 8
  sw ra, -8 (sp)
  ls_gp(lw a1, save_ram_8k_addr)
  move t0, a1
  lli t1, nes_extra_ram_size/DCACHE_LINE
-
  cache data_hit_invalidate, 0 (t0)
  addi t1, -1
  bnez t1,-
  addi t0, DCACHE_LINE
  jal PI.ReadSync
  lli a2, nes_extra_ram_size
  ls_gp(lw a0, save_ram_8k_addr)
  save_hash(nes_extra_ram_size)
  lw ra, -8 (sp)
  jr ra
  addi sp, -8
}

// This happens while the game is running, so it is broken into async steps.
scope SaveExtraRAMToSRAM: {
// The menu starts here
  lli t0, 1
  ls_gp(lbu t1, save_busy)
  ls_gp(sb t0, save_show)
  beqz t1, start
  nop
// The core is saving already. Do it again after that, and tell the player at once.
  ls_gp(sb t0, save_again)
  lli t0, 2
  j ShowSaving
  ls_gp(sb t0, save_show)

// Saving without being asked starts here
start:
  ls_gp(lw t0, save_ram_8k_addr)
  bnez t0,+
  nop
// no save RAM is set up, should not have attempted to save
  syscall 1
+
  la t1, large_ram
  beq t0, t1, LargeSave.Start
  nop

  addi sp, 8
  sw ra, -8 (sp)

  lli t0, 1
  ls_gp(sb t0, save_busy)
  ls_gp(sb r0, save_again)

// Make a copy
  lli t0, nes_extra_ram_size
  ls_gp(lw t1, save_ram_8k_addr)
  la t2, nes_extra_ram_save_copy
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

  la a0, nes_extra_ram_save_copy
  save_hash(nes_extra_ram_size)
  ls_gp(sd v1, second_save_hash)
  la t0, second_save_in_use
  ls_gp(sd t0, second_save_state)
  la t0, second_save_hash
  cache data_hit_write_back, 0 (t0)
  cache data_hit_write_back, 16 (t0)

  jal PI.SetSRAMTiming
  nop

  lw ra, -8 (sp)
  addi sp, -8

  ls_gp(lbu t0, save_recovered)
  bnez t0, remove_header    // the second copy is the only good one
  ls_gp(sb r0, save_recovered)

// Write the second copy
  la a0, second_save_cart_addr
  la a1, nes_extra_ram_save_copy
  lli a2, nes_extra_ram_size
// Tail call
  la a3, write_state
  j PI.WriteAsync
  nop

write_state:
  la a0, second_save_state_cart_addr
  la a1, second_save_hash
  lli a2, second_save_state_size
// Tail call
  la a3, read_second
  j PI.WriteAsync
  nop

// Read it back, which also shows whether there is any memory for saves
read_second:
  la a0, second_save_cart_addr
  la a3, check_second
  j read_back
  nop

check_second:
  addi sp, 8
  sw ra, -8 (sp)
  jal compare
  nop
  lw ra, -8 (sp)
  bnez v1, failed
  addi sp, -8

  la t0, remove_header
// t0: what follows after the pause
saved:
  ls_gp(sw t0, save_next_step)
  lli t0, save_step_pause
  ls_gp(sb t0, save_step_wait)

  ls_gp(lbu t0, save_show)
  lli t1, 2
  bne t0, t1,+
  nop
// Don't come back when the player has closed the message
  ls_gp(lbu t0, menu_enabled)
+
// Tail call
  bnez t0, ShowSaveSuccess
  ls_gp(sb r0, save_show)
  jr ra
  nop

// Without a header the first copy doesn't count while it is incomplete. Should this fail, the next
// save must leave the second copy alone until the first one is good.
remove_header:
  lli t0, 1
  ls_gp(sb t0, save_recovered)
  la a0, sram_save_header_cart_addr
  la a1, no_header
  lli a2, sram_save_header_size
// Tail call
  la a3, write_data
  j PI.WriteAsync
  nop

write_data:
  la a0, sram_save_data_cart_addr
  la a1, nes_extra_ram_save_copy
  lli a2, nes_extra_ram_size
// Tail call
  la a3, write_footer
  j PI.WriteAsync
  nop

write_footer:
  la a0, sram_save_footer_cart_addr
  la_gp(a1, sram_save_footer)
  lli a2, sram_save_footer_size
// Tail call
  la a3, read_data
  j PI.WriteAsync
  nop

read_data:
  la a0, sram_save_data_cart_addr
  la a3, check_data
read_back:
  la t0, nes_extra_ram_save_verify
  lli t1, nes_extra_ram_size/DCACHE_LINE
-
  cache data_hit_invalidate, 0 (t0)
  addi t1, -1
  bnez t1,-
  addi t0, DCACHE_LINE

  la a1, nes_extra_ram_save_verify
  lli a2, nes_extra_ram_size
// Tail call
  j PI.ReadAsync
  nop

// Returns 0 in v1 if what was read is what was written
compare:
  la t0, nes_extra_ram_save_copy
  la t1, nes_extra_ram_save_verify
  lli t2, nes_extra_ram_size
-
  ld t3, 0 (t0)
  addi t0, 8
  ld t4, 0 (t1)
  addi t1, 8
  bne t3, t4, compare_done
  lli v1, 1
  addi t2, -8
  bnez t2,-
  lli v1, 0
compare_done:
  jr ra
  nop

check_data:
  addi sp, 8
  sw ra, -8 (sp)
  jal compare
  nop
  lw ra, -8 (sp)
  bnez v1, failed
  addi sp, -8

// Read footer
  la a0, sram_save_footer_cart_addr
  la a1, nes_extra_ram_save_verify
  cache data_hit_invalidate, 0 (a1)
  lli a2, sram_save_footer_size
// Tail call
  la a3, check_footer
  j PI.ReadAsync
  nop

check_footer:
  ls_gp(ld t0, sram_save_footer)
  la t3, nes_extra_ram_save_verify
  ld t1, 0 (t3)
// Tail call
  bne t0, t1, failed
  nop

  la t0, write_header
  ls_gp(sw t0, save_next_step)
  lli t0, save_step_pause
  jr ra
  ls_gp(sb t0, save_step_wait)

write_header:
  la a0, sram_save_header_cart_addr
  la_gp(a1, sram_save_header)
  lli a2, sram_save_header_size
// Tail call
  la a3, read_header
  j PI.WriteAsync
  nop

read_header:
  la a0, sram_save_header_cart_addr
  la a1, nes_extra_ram_save_verify
  cache data_hit_invalidate, 0 (a1)
  lli a2, sram_save_header_size
// Tail call
  la a3, clear_state
  j PI.ReadAsync
  nop

// The second copy is not needed any more
clear_state:
  ls_gp(ld t0, sram_save_header)
  la t3, nes_extra_ram_save_verify
  ld t1, 0 (t3)
// Tail call
  bne t0, t1, failed
  nop

  ls_gp(sd r0, second_save_state)
  ls_gp(ld t0, second_save_hash)
  ls_gp(sd t0, first_save_hash)
  la a1, second_save_hash
  cache data_hit_write_back, 0 (a1)
  cache data_hit_write_back, 16 (a1)
  la a0, second_save_state_cart_addr
  lli a2, second_save_state_size
// Tail call
  la a3, finished
  j PI.WriteAsync
  nop

finished:
  ls_gp(sb r0, save_recovered)
  ls_gp(sb r0, save_busy)
  ls_gp(sb r0, save_failed)
  ls_gp(lbu t0, save_again)
  bnez t0, start
  nop
  jr ra
  nop

failed:
  lli t1, 1
  ls_gp(sb t1, save_failed)
  ls_gp(sb r0, save_busy)
  ls_gp(lbu t0, save_show)
// Tail call
  bnez t0, ShowSaveError
  ls_gp(sb r0, save_show)
  jr ra
  nop
}

align_dcache()
no_header:
  dd 0
align_dcache()

ShowSaving:
  la t0, SavingHeader
  j show_message
  nop
ShowSaveSuccess:
  la t0, SaveSuccessHeader
  j show_message
  nop
ShowCannotSave:
  la t0, CannotSaveHeader
  j show_message
  nop
ShowSaveError:
  la t0, SaveErrorHeader
show_message:
  addi sp, 16
  sw ra, -8 (sp)
  sw t0, -16 (sp)

  lli t0, 1
  ls_gp(sb t0, menu_enabled)

  jal Menu.StartBuild
  nop

  lw t0, -16 (sp)
  ls_gp(sw t0, menu_header_proc)

  jal Menu.AddItem
  la_gp(a0, ok_menu_item)

  jal Menu.FinishBuild
  nop

  lw ra, -8 (sp)
  jr ra
  addi sp, -16

CannotSaveHeader:
  la a0, cannot_save_msg
// Tail call
  j PrintStr0
  nop
SavingHeader:
// Tail call
  la a0, saving_msg
  j PrintStr0
  nop

SaveErrorHeader:
// Tail call
  la a0, save_error_msg
  j PrintStr0
  nop

SaveSuccessHeader:
// Tail call
  la a0, save_success_header_msg
  j PrintStr0
  nop

saving_msg:
  db " Saving...      \n",0
save_success_header_msg:
  db " Save ok!       \n",0
cannot_save_msg:
  db "This game can't\nbe saved       \n",0
save_error_msg:
  db " Save failed    \n",0
align(4)
