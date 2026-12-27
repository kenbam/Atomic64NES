// Boards of long Chinese games: mappers 162 and 178 (Waixing) and 163 (Nanjing)

scope MapperChinese: {
constant prg_low(board_regs)      // 163: $5000
constant prg_high(board_regs + 1) // 163: $5200
constant prg_mode(board_regs + 2) // 163: $5300
constant answer(board_regs + 3)   // 163: what $5500 returns
constant answer_on(board_regs + 4)
constant strobe(board_regs + 5)
constant regs(board_regs)         // 162: one for each of $5000, $5100, $5200 and $5300
constant size_mode(board_regs)    // 178: $4800
constant inner(board_regs + 1)    // 178: $4801
constant outer(board_regs + 2)    // 178: $4802

Init:
  addi sp, 8
  sw ra, -8 (sp)
  jal InitBanks
  nop

  ls_gp(lhu t0, mapper_number)
  addi t0, -178
  beqz t0, init_178
  la_gp(t1, Write163)

  la_gp(t2, Read163)
  ls_gp(lhu t0, mapper_number)
  addi t0, -162
  bnez t0,+
  lli t0, 7
  ls_gp(sb t0, regs + 3)
  la_gp(t1, Write162)
  lw t2, cpu_read_map + 0x50 * 4 (r0)
+
  lli t0, 0
  lli t3, 0x10
-
  sw t1, cpu_write_map + 0x50 * 4 (t0)
  sw t2, cpu_read_map + 0x50 * 4 (t0)
  addi t3, -1
  bnez t3,-
  addi t0, 4

  la_gp(t0, Line163)
  ls_gp(sw t0, line_handler)
  load_overlay_from_rom(ppu_overlay, lines)
  la a0, 0
  la_gp(a1, ppu_lines.FrameLoop)
  jal Scheduler.ScheduleTaskFromNow
  lli a2, ppu_task
  jal SetPRG32
  lli a1, 3
  ls_gp(lhu t0, mapper_number)
  addi t0, -162
  bnez t0, init_done
  nop
  jal Update162
  nop
  j init_done
  nop

init_178:
  la_gp(t1, Write178)
  sw t1, cpu_write_map + 0x48 * 4 (r0)
  jal SetPRG32
  lli a1, 0

init_done:
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

// $8000 has no register
Write:
  jr ra
  nop

Write163:
  catch_up()
  srl t0, cpu_t1, 8
  andi t0, 0b11
  beqz t0, WriteLow
  addi t0, -2
  beqz t0, WriteHigh
  nop
  bgtz t0, WriteMode163
  andi t1, cpu_t1, 1

// $5100 and $5101 are the copy protection
  bnez t1,+
  ls_gp(lbu t1, strobe)
  jr ra
  ls_gp(sb cpu_t0, answer)
+
  ls_gp(sb cpu_t0, strobe)
  beqz t1,+
  nop
  bnez cpu_t0,+
  ls_gp(lbu t0, answer_on)
  xori t0, 1
  ls_gp(sb t0, answer_on)
+
  jr ra
  nop

WriteLow:
  ls_gp(sb cpu_t0, prg_low)
// Without the automatic change both halves of the picture have the same tiles
  andi t0, cpu_t0, 0x80
  bnez t0, UpdatePRG
  nop
  addi sp, 8
  sw ra, -8 (sp)
  jal SetCHR8
  lli a1, 0
  lw ra, -8 (sp)
  j UpdatePRG
  addi sp, -8
WriteHigh:
  j UpdatePRG
  ls_gp(sb cpu_t0, prg_high)
WriteMode163:
  ls_gp(sb cpu_t0, prg_mode)

UpdatePRG:
  ls_gp(lbu a1, prg_low)
  ls_gp(lbu t0, prg_high)
  ls_gp(lbu t1, prg_mode)
  andi a1, 0b1111
  andi t0, 0b11
  sll t0, 4
  or a1, t0
  andi t1, 0b100
  bnez t1, SetPRG32
  nop
  j SetPRG32
  ori a1, 0b11

Write162:
  catch_up()
  srl t0, cpu_t1, 8
  andi t0, 0b11
  la_gp(t1, regs)
  addu t1, t0
  sb cpu_t0, 0 (t1)
// Like 163, the first register decides about the tiles
  bnez t0, Update162
  andi t0, cpu_t0, 0x80
  bnez t0, Update162
  nop
  addi sp, 8
  sw ra, -8 (sp)
  jal SetCHR8
  lli a1, 0
  lw ra, -8 (sp)
  addi sp, -8

// The mode says where the lowest two bits of the bank come from
Update162:
  ls_gp(lbu t0, regs + 0)
  ls_gp(lbu t1, regs + 1)
  ls_gp(lbu t2, regs + 2)
  ls_gp(lbu t3, regs + 3)
  andi a1, t0, 0b1100
  andi t2, 0b1111
  sll t2, 4
  or a1, t2
  andi t2, t3, 0b100
  beqz t2,+
  andi t2, t3, 0b001
  andi a3, t0, 0b0010
  or a1, a3
  andi t0, 1
  bnez t2, SetPRG32
  or a1, t0
  xor a1, t0                // bit 0 from the second register
  srl t1, 1
  andi t1, 1
  j SetPRG32
  or a1, t1
+
  bnez t2, SetPRG32
  andi t1, 0b10
  j SetPRG32
  or a1, t1

Read163:
  srl t0, cpu_t1, 8
  andi t0, 0b111
  addi t1, t0, -5
  beqz t1,+
  nop
  jr ra
  lli cpu_t1, 4
+
  ls_gp(lbu t0, answer_on)
  ls_gp(lbu cpu_t1, answer)
  bnez t0,+
  nop
  lli cpu_t1, 0
+
  jr ra
  nop

// Before each line. The upper half of the picture uses the first 4K of the tiles for both
// tables, the lower half the second 4K.
Line163:
  ls_gp(lbu t0, prg_low)
  andi t0, 0x80
  beqz t0, line_done
  lbu t0, cur_scanline (r0)
  beqz t0, line_change
  addi t1, t0, -128
  bnez t1, line_done
  nop
line_change:
  addi sp, 8
  sw ra, -8 (sp)
  srl a3, t0, 7
  move a1, a3
  jal SetCHR4
  lli a0, 0
  move a1, a3
  jal SetCHR4
  lli a0, 4
  lw ra, -8 (sp)
  jr ra
  addi sp, -8
line_done:
  jr ra
  nop

Write178:
  catch_up()
  andi t0, cpu_t1, 0b11
  beqz t0, WriteMode178
  addi t0, -1
  beqz t0,+
  addi t0, -1
  bnez t0, WriteRAMBank
  nop
  j Update178
  ls_gp(sb cpu_t0, outer)
+
  j Update178
  ls_gp(sb cpu_t0, inner)

WriteMode178:
  ls_gp(sb cpu_t0, size_mode)
  addi sp, 8
  sw ra, -8 (sp)
  jal SetMirroring
  andi a0, cpu_t0, 1
  lw ra, -8 (sp)
  addi sp, -8

Update178:
  ls_gp(lbu t0, size_mode)
  ls_gp(lbu t4, outer)
  ls_gp(lbu t1, inner)
  sll t4, 3
  andi t2, t1, 0b111
  or a1, t4, t2             // bank at $8000
  andi t3, t0, 0b010
  bnez t3, upper_fixed
  andi t3, t0, 0b100
  beqz t3, SetPRG32
  srl a1, 1
// 16K twice
  or a1, t4, t2
  j set_both
  move t4, a1
upper_fixed:
  beqz t3, set_both
  ori t4, 0b111
  xori t4, 0b001
  andi t1, 1
  or t4, t1
set_both:
  addi sp, 8
  sw ra, -8 (sp)
  sw t4, -4 (sp)
  jal SetPRG16
  lli a0, 1
  lw a1, -4 (sp)
  lw ra, -8 (sp)
  addi sp, -8
  j SetPRG16
  lli a0, 3

// Four banks of 8K at $6000. Only the first one gets saved.
WriteRAMBank:
  ls_gp(lbu t0, banks_tlb_index)
  la a1, nes_extra_ram & 0x1fff'ffff
  andi t1, cpu_t0, 0b11
  beqz t1,+
  sll t1, 13
  la a1, (nes_mmc5_ram1 + 0x2000) & 0x1fff'ffff
  subu a1, t1
+
  ls_gp(lw a0, banks_vaddr)
  j TLB.Map8K
  mtc0 t0, Index

include "lib/banks.asm"
}
