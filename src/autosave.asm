// Saves without being asked
//
// Every frame looks at one of the 32 blocks of the cartridge RAM, or at four of 128. A block that changed
// and then stayed the same for a pass of 32 frames gets saved. Blocks that change all the time are work
// memory of the game. They don't start a save, except now and then in case a save is among them.

scope AutoSave: {
// Call this once the save is loaded.
Init:
  ls_gp(sh r0, autosave_wait)
  ls_gp(sb r0, autosave_next)
  ls_gp(sb r0, save_step_wait)
  ls_gp(lbu t0, save_recovered)
  ls_gp(sb t0, autosave_want)
  ls_gp(lw a0, save_ram_8k_addr)
  bnez a0,+
  lli a2, 0
// Memory with a battery that can't be saved: the player gets told
  ls_gp(lbu t0, flags6)
  andi t0, 0b10
  jr ra
  ls_gp(sb t0, autosave_want)
+
  la t0, large_ram
  la a3, large_table
  beq a0, t0,+
  lli t1, large_blocks
  la a3, autosave_table
  lli t1, autosave_blocks
+
  la t0, table
  sw a3, 0 (t0)
  sw t1, blocks - table (t0)
-
  save_hash(autosave_block)
  sll t0, a2, 4
  addu t1, a3, t0
  sd v1, 0 (t1)
  sd v1, 8 (t1)
  subu t1, a3, a2
  sb r0, -1 (t1)
  addi a2, 1
  la t0, blocks
  lw t0, 0 (t0)
  bne t0, a2,-
  nop
init_done:
  jr ra
  nop

// clobbers t0-t4, a0-a3, v1
Frame:
  ls_gp(lw a0, save_ram_8k_addr)
  beqz a0, no_save_ram
  ls_gp(lbu t0, save_step_wait)
  beqz t0, watch
  addi t0, -1
  bnez t0, init_done
  ls_gp(sb t0, save_step_wait)
  ls_gp(lw t0, save_next_step)
  jr t0
  nop

no_save_ram:
  ls_gp(lbu t0, autosave_want)
  beqz t0, init_done
  ls_gp(sb r0, autosave_want)
  j ShowCannotSave
  nop

watch:
  ls_gp(lbu t0, save_failed)
  bnez t0, init_done
watch_block:
  ls_gp(lbu a2, autosave_next)
  ls_gp(lw a0, save_ram_8k_addr)

  sll t0, a2, 8
  addu a0, t0
  save_hash(autosave_block)
  la a3, table
  lw t3, blocks - table (a3)
  lw a3, 0 (a3)
  sll t0, a2, 4
  addu a1, a3, t0
  subu a3, a2
  ld t0, 0 (a1)
  ld t1, 8 (a1)
  lbu t2, -1 (a3)
  addi a2, 1
  addi t4, t3, -1
  and a2, t4
  ls_gp(sb a2, autosave_next)

  beq t0, v1, same
  sd v1, 0 (a1)
  addi t2, 1
  addi t3, t2, -autosave_restless
  bnez t3, checked
  sb t2, -1 (a3)
same:
  sb r0, -1 (a3)
  beqz t2, checked
  nop
  beq t1, v1, checked
  lli t0, 1
  ls_gp(sb t0, autosave_want)
checked:
  la t0, blocks
  lw t0, 0 (t0)
  addi t0, -large_blocks
  bnez t0,+
  andi t1, a2, large_blocks / autosave_blocks - 1
  bnez t1, watch_block
  nop
+

  ls_gp(lhu t0, autosave_wait)
  beqz t0,+
  addi t0, -1
  jr ra
  ls_gp(sh t0, autosave_wait)
+
  ls_gp(lbu t0, autosave_want)
  ls_gp(lbu t1, save_busy)
  beqz t0, init_done
  nop
  bnez t1, init_done
  lli t0, autosave_pause
  ls_gp(sh t0, autosave_wait)
  ls_gp(sb r0, autosave_want)

  la t0, table
  lw t1, blocks - table (t0)
  lw t0, 0 (t0)
-
  ld t2, 0 (t0)
  sd t2, 8 (t0)
  addi t1, -1
  bnez t1,-
  addi t0, 16
  j SaveExtraRAMToSRAM.start
  nop

table:;  dw 0     // autosave_table or large_table
blocks:; dw 0
}
