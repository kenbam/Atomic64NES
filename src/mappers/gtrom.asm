// Mapper 111: GTROM. One register for everything, and the program is in a flash that games can write.

scope MapperGTROM: {
constant latch(board_regs)

Init:
  addi sp, 8
  sw ra, -8 (sp)
  jal InitBanks
  nop
  jal InitFlash
  nop

  la_gp(t0, WriteCaughtUp)
  la_gp(t1, WriteProgram)
  lli t2, 0
  lli t3, 0x10
-
  sw t0, cpu_write_map + 0x50 * 4 (t2)
  sw t0, cpu_write_map + 0x70 * 4 (t2)
  addi t3, -1
  bnez t3,-
  addi t2, 4
  lli t2, 0
  lli t3, 0x80
-
  sw t1, cpu_write_map + 0x80 * 4 (t2)
  addi t3, -1
  bnez t3,-
  addi t2, 4

  lli t0, 0x7fff
  ls_gp(sw t0, chrrom_mask)
  lw ra, -8 (sp)
  addi sp, -8
  j Write
  lli cpu_t0, 0

// 32K of RAM: two banks of 8K for tiles, then two for nametables
Write:
  ls_gp(sb cpu_t0, latch)
  addi sp, 8
  sw ra, -8 (sp)
  sw cpu_t0, -4 (sp)
  jal SetPRG32
  andi a1, cpu_t0, 0b1111
  lw t0, -4 (sp)
  srl a1, t0, 4
  jal SetCHR8
  andi a1, 1
  lw t0, -4 (sp)
  andi t0, 0b10'0000
  sll t0, 13 - 5
  la a0, chrram + 0x4000
  addu a0, t0
  addi a1, a0, 0x400
  addi a2, a0, 0x800
  addi a3, a0, 0xc00
  lw ra, -8 (sp)
  j FourScreenMirroring
  addi sp, -8

WriteProgram:
  ls_gp(lbu a1, latch)
  andi a1, 0b1111
  andi t0, cpu_t1, 0x7fff
  sll a1, 15
  j FlashWrite
  or a1, t0

include "lib/banks.asm"
include "lib/flash.asm"
}
