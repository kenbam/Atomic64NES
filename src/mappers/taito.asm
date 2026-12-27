// Mappers 33 (Taito TC0190), 80 and 207 (X1-005), 82 (X1-017)

scope MapperTaito: {
constant banks(board_regs)        // the first two are for 2K
constant invert(board_regs + 8)

Init:
  addi sp, 8
  sw ra, -8 (sp)
  jal InitBanks
  nop

  ls_gp(lhu t0, mapper_number)
  addi t0, -33
  beqz t0,+
  la_gp(t1, WriteX1)
  sw t1, cpu_write_map + 0x7e * 4 (r0)
  la_gp(t1, Nothing)
  lli t2, 0
  lli t3, 0x80
-
  sw t1, cpu_write_map + 0x80 * 4 (t2)
  addi t3, -1
  bnez t3,-
  addi t2, 4
+
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

// Mapper 33
Write:
  andi a0, cpu_t1, 0b11
  srl t0, cpu_t1, 13
  andi t0, 0b11
  beqz t0, WriteFirst
  addi t0, -1
  bnez t0, Nothing
  nop
  move a1, cpu_t0
  j SetCHR1
  addi a0, 4

WriteFirst:
  addi t0, a0, -2
  bltz t0,+
  sll a0, t0, 1
  j SetCHR2
  move a1, cpu_t0
+
  andi t0, cpu_t1, 1
  bnez t0, WritePRG1
  andi a1, cpu_t0, 0b11'1111
  addi sp, 8
  sw ra, -8 (sp)
  srl a0, cpu_t0, 6
  jal SetMirroring
  andi a0, 1
  lw ra, -8 (sp)
  addi sp, -8
  andi a1, cpu_t0, 0b11'1111
  j SetPRG8
  lli a0, 1
WritePRG1:
  j SetPRG8
  lli a0, 2

Nothing:
  jr ra
  nop

// Registers at $7EF0-$7EFF, RAM below
WriteX1:
  andi a0, cpu_t1, 0xff
  addi a0, -0xf0
  bgez a0,+
  la t0, nes_extra_ram - 0x6000
  addu t0, cpu_t1
  jr ra
  sb cpu_t0, 0 (t0)
+
  catch_up()
  andi a0, cpu_t1, 0xf
  addi t0, a0, -6
  bltz t0, WriteCHR
  ls_gp(lhu t1, mapper_number)
  addi t1, -82
  beqz t1, WriteX1017
  addi t0, -2
  bltz t0, WriteMode
  addi t0, -2
  bltz t0, Nothing          // RAM protection
  srl a0, t0, 1
  addi a0, 1
  j SetPRG8
  move a1, cpu_t0

WriteX1017:
  addi t0, 2
  bnez t0,+
  addi t0, -4
  srl t1, cpu_t0, 1
  andi t1, 1
  ls_gp(sb t1, invert)
  addi sp, 8
  sw ra, -8 (sp)
  andi a0, cpu_t0, 1
  jal SetMirroring
  xori a0, 1
  lli a3, 5
-
  jal MapCHR
  move a0, a3
  bnez a3,-
  addi a3, -1
  lw ra, -8 (sp)
  jr ra
  addi sp, -8
+
  bltz t0, Nothing
  addi t1, t0, -3
  bgez t1, Nothing
  addi a0, t0, 1
  j SetPRG8
  srl a1, cpu_t0, 2

WriteMode:
  ls_gp(lhu t1, mapper_number)
  addi t1, -207
  beqz t1, Nothing
  andi a0, cpu_t0, 1
  j SetMirroring
  xori a0, 1

// a0: 0 or 1 for 2K, 2-5 for 1K
WriteCHR:
  la_gp(t0, banks)
  addu t0, a0
  sb cpu_t0, 0 (t0)
  ls_gp(lhu t1, mapper_number)
  addi t1, -207
  bnez t1, MapCHR
  addi t0, a0, -2
  bgez t0, MapCHR
  nop

// 207: the top bit selects the nametable
  addi sp, 8
  sw ra, -8 (sp)
  jal MapCHR
  sw a0, -4 (sp)
  ls_gp(lbu t0, banks + 0)
  ls_gp(lbu t1, banks + 1)
  srl t0, 7
  srl t1, 7
  sll t0, 10
  sll t1, 10
  la_gp(a0, ppu_ram)
  addu a2, a0, t1
  addu a0, t0
  move a1, a0
  move a3, a2
  lw ra, -8 (sp)
  j FourScreenMirroring
  addi sp, -8

// a0: register, kept in a3
MapCHR:
  la_gp(t0, banks)
  addu t0, a0
  lbu a1, 0 (t0)
  ls_gp(lbu t1, invert)
  sll t1, 2
  addi t2, a0, -2
  bgez t2,+
  sll t0, a0, 1
  ls_gp(lhu t2, mapper_number)
  addi t2, -207
  bnez t2, not_207
  nop
  andi a1, 0x7f
not_207:
  xor a0, t0, t1
  andi a1, 0xfe
  j SetCHR
  lli a2, 2
+
  addi a0, 2
  j SetCHR1
  xor a0, t1

include "lib/banks.asm"
}
