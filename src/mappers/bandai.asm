// Mappers 16, 153, 157, 159: Bandai FCG and LZ93D50
//
// 16 and 159 have a serial EEPROM for the save, 153 has cartridge RAM, 157 is the Datach reader,
// whose bar codes are missing.

scope MapperBandai: {
constant latch(board_regs)        // two bytes, low one first
constant prg_bank(board_regs + 2)
constant prg_outer(board_regs + 3)
constant chr_low(board_regs + 4)

Init:
  addi sp, 8
  sw ra, -8 (sp)
  jal InitCycleIrq
  nop
  jal InitBanks
  nop

  ls_gp(lhu t0, mapper_number)
  addi t0, -153
  beqz t0, init_153

  la_gp(t0, WriteCaughtUp)
  la_gp(t1, Read)
  lli t2, 0
  lli t3, 0x20
-
  sw t0, cpu_write_map + 0x60 * 4 (t2)
  sw t1, cpu_read_map + 0x60 * 4 (t2)
  addi t3, -1
  bnez t3,-
  addi t2, 4

  lli t0, 1
  ls_gp(sb t0, eeprom_out)
  ls_gp(lhu t0, mapper_number)
  addi t0, -159
  lli t1, 0xff
  bnez t0,+
  lli t2, 7
  lli t1, 0x7f
  lli t2, 3
+
  ls_gp(sb t1, eeprom_mask)
  ls_gp(sb t2, eeprom_page)
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

// RAM at $6000, and the ROM starts in its first half
init_153:
// Its only game, Famicom Jump II, plays sound from this RAM before it sets it up. It hangs when the
// RAM starts with zeros. A save is loaded over this.
  la t0, nes_extra_ram
  lli t1, nes_extra_ram_size / 8
  daddi t2, r0, -1
-
  sd t2, 0 (t0)
  addi t1, -1
  bnez t1,-
  addi t0, 8
  lli a1, 0b1111
  lw ra, -8 (sp)
  addi sp, -8
  j SetPRG16
  lli a0, 3

// Returns the value in cpu_t1
Read:
  ls_gp(lbu t0, eeprom_out)
  srl cpu_t1, 8
  andi cpu_t1, 0b1110'1111
  sll t0, 4
  jr ra
  or cpu_t1, t0

Write:
  andi a0, cpu_t1, 0b1111
  addi t0, a0, -8
  bltz t0, WriteCHR
  nop
  jump_table(t0, t1, registers)

registers:
  dw WritePRG, WriteMode, WriteIrqControl, WriteLatchLow, WriteLatchHigh, WriteSerial, Nothing, Nothing

Nothing:
  jr ra
  nop

WriteCHR:
  ls_gp(lhu t0, mapper_number)
  addi t0, -153
  beqz t0,+
  ls_gp(lbu t0, chrrom_page_count)
  bnez t0, SetCHR1
  move a1, cpu_t0
  jr ra                     // 157 has RAM without banks
  nop
+
// The first four select one half of the PRG ROM
  andi t0, a0, 0b100
  bnez t0, Nothing
  andi t0, cpu_t0, 1
  sll t0, 4
  ls_gp(sb t0, prg_outer)
  addi sp, 8
  sw ra, -8 (sp)
  jal MapPRG
  nop
  lw ra, -8 (sp)
  addi sp, -8
  ls_gp(lbu a1, prg_outer)
  ori a1, 0b1111
  j SetPRG16
  lli a0, 3

WritePRG:
  andi t0, cpu_t0, 0b1111
  ls_gp(sb t0, prg_bank)
MapPRG:
  ls_gp(lbu a1, prg_bank)
  ls_gp(lbu t0, prg_outer)
  or a1, t0
  j SetPRG16
  lli a0, 1

WriteMode:
  j SetMirroring
  andi a0, cpu_t0, 0b11

WriteLatchLow:
  jr ra
  ls_gp(sb cpu_t0, latch + 0)
WriteLatchHigh:
  jr ra
  ls_gp(sb cpu_t0, latch + 1)

WriteIrqControl:
  irq_clear(intMapper, t0, t1)
  andi t0, cpu_t0, 1
  beqz t0, StopCycleIrq
  ls_gp(lbu t0, latch + 0)
  ls_gp(lbu a0, latch + 1)
  sll a0, 8
  or a0, t0
  j StartCycleIrq
  addi a0, 1

WriteSerial:
  ls_gp(lhu t0, mapper_number)
  addi t0, -153
  beqz t0, Nothing
  srl a0, cpu_t0, 5
  andi a0, 1
  srl a1, cpu_t0, 6
  j WriteEeprom
  andi a1, 1

include "lib/banks.asm"
include "lib/cycle_irq.asm"
include "lib/i2c_eeprom.asm"
}
