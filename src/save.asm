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

  addi sp, 8
  sw ra, -8 (sp)

  ls_gp(sw r0, save_show)   // and the three flags after it
  ls_gp(sb r0, save_recovered)
  jal PI.SetSRAMTiming
  nop

// Was writing the first copy interrupted?
  la a0, second_save_state_cart_addr
  la a1, second_save_hash
  cache data_hit_invalidate, 0 (a1)
  jal PI.ReadSync
  lli a2, 16
  ls_gp(ld t0, second_save_state)
  lli t1, second_save_in_use >> 16
  dsll t1, 16
  ori t1, second_save_in_use & 0xffff
  bne t0, t1, first_copy
  nop

  ls_gp(lw t0, save_ram_8k_addr)
  lli t1, nes_extra_ram_size/DCACHE_LINE
-
  cache data_hit_invalidate, 0 (t0)
  addi t1, -1
  bnez t1,-
  addi t0, DCACHE_LINE
  la a0, second_save_cart_addr
  ls_gp(lw a1, save_ram_8k_addr)
  jal PI.ReadSync
  lli a2, nes_extra_ram_size
  ls_gp(lw a0, save_ram_8k_addr)
  save_hash(nes_extra_ram_size)
  ls_gp(ld t0, second_save_hash)
  bne t0, v1, first_copy
  lli t0, 1
  j end
  ls_gp(sb t0, save_recovered)

first_copy:
// Read header
  la a0, sram_save_header_cart_addr
  la a1, nes_extra_ram_save_verify
  cache data_hit_invalidate, 0 (a1)
  jal PI.ReadSync
  lli a2, sram_save_header_size

// Check header
  ls_gp(ld t0, sram_save_header)
  la t3, nes_extra_ram_save_verify
  ld t1, 0 (t3)
  bne t0, t1, end
  nop

// Read footer
  la a0, sram_save_footer_cart_addr
  la a1, nes_extra_ram_save_verify
  cache data_hit_invalidate, 0 (a1)
  jal PI.ReadSync
  lli a2, sram_save_footer_size

// Check footer
  ls_gp(ld t0, sram_save_footer)
  la t3, nes_extra_ram_save_verify
  ld t1, 0 (t3)
  bne t0, t1, end
  nop

// Read save data
  ls_gp(lw t0, save_ram_8k_addr)
  lli t1, nes_extra_ram_size/DCACHE_LINE
-
  cache data_hit_invalidate, 0 (t0)
  addi t1, -1
  bnez t1,-
  addi t0, DCACHE_LINE

  la a0, sram_save_data_cart_addr
  ls_gp(lw a1, save_ram_8k_addr)
  jal PI.ReadSync
  lli a2, nes_extra_ram_size

end:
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
  jr ra
  ls_gp(sb t0, save_again)

// Saving without being asked starts here
start:
  ls_gp(lw t0, save_ram_8k_addr)
  bnez t0,+
  nop
// no save RAM is set up, should not have attempted to save
  syscall 1
+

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

  jal PI.SetSRAMTiming
  nop

  lw ra, -8 (sp)
  addi sp, -8

  ls_gp(lbu t0, save_recovered)
  bnez t0, write_header     // the second copy is the only good one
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
  lli a2, 16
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

  la t0, write_header
  ls_gp(sw t0, save_next_step)
  lli t0, save_step_pause
  ls_gp(sb t0, save_step_wait)

  ls_gp(lbu t0, save_show)
// Tail call
  bnez t0, ShowSaveSuccess
  ls_gp(sb r0, save_show)
  jr ra
  nop

write_header:
  la a0, sram_save_header_cart_addr
  la_gp(a1, sram_save_header)
  lli a2, sram_save_header_size
// Tail call
  la a3, write_footer
  j PI.WriteAsync
  nop

write_footer:
// Write footer
  la a0, sram_save_footer_cart_addr
  la_gp(a1, sram_save_footer)
  lli a2, sram_save_footer_size
// Tail call
  la a3, read_header
  j PI.WriteAsync
  nop

read_header:
// Read back header
  la a0, sram_save_header_cart_addr
  la a1, nes_extra_ram_save_verify
  cache data_hit_invalidate, 0 (a1)
  lli a2, sram_save_header_size
// Tail call
  la a3, write_data
  j PI.ReadAsync
  nop

write_data:
// Check header
  ls_gp(ld t0, sram_save_header)
  la t3, nes_extra_ram_save_verify
  ld t1, 0 (t3)
// Tail call
  bne t0, t1, failed
  nop

// Write save data
  la a0, sram_save_data_cart_addr
  la a1, nes_extra_ram_save_copy
  lli a2, nes_extra_ram_size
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

  la t0, clear_state
  ls_gp(sw t0, save_next_step)
  lli t0, save_step_pause
  jr ra
  ls_gp(sb t0, save_step_wait)

// The second copy is not needed any more
clear_state:
  ls_gp(sd r0, second_save_state)
  la a1, second_save_hash
  cache data_hit_write_back, 0 (a1)
  la a0, second_save_state_cart_addr
  lli a2, 16
// Tail call
  la a3, finished
  j PI.WriteAsync
  nop

finished:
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

ShowSaveSuccess:
  addi sp, 8
  sw ra, -8 (sp)

  lli t0, 1
  ls_gp(sb t0, menu_enabled)

  jal Menu.StartBuild
  nop

  la t0, SaveSuccessHeader
  ls_gp(sw t0, menu_header_proc)

  jal Menu.AddItem
  la_gp(a0, ok_menu_item)

  jal Menu.FinishBuild
  nop

  lw ra, -8 (sp)
  jr ra
  addi sp, -8

ShowSaveError:
  addi sp, 8
  sw ra, -8 (sp)

  lli t0, 1
  ls_gp(sb t0, menu_enabled)

  jal Menu.StartBuild
  nop

  la t0, SaveErrorHeader
  ls_gp(sw t0, menu_header_proc)

  jal Menu.AddItem
  la_gp(a0, ok_menu_item)

  jal Menu.FinishBuild
  nop

  lw ra, -8 (sp)
  jr ra
  addi sp, -8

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

save_success_header_msg:
  db " Save ok!       \n",0
save_error_msg:
  db " Save failed    \n",0
