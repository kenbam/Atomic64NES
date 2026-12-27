// The SST39SF040 flash that holds the program of some homebrew boards. Games erase and program its
// sectors to save, see flash_save.asm. Include it inside the scope of the mapper, and call InitFlash
// at the start.

constant flash_state(board_regs + 8)

// States
constant flash_program(3)
constant flash_erase(6)

InitFlash:
  ls_gp(sb r0, flash_state)
  la t0, FlashSave.Load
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
  j FlashSave.Changed
  srl a0, a1, 12
