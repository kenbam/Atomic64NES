// The CPU writes a color. In: cpu_t0, t0: address
// clobbers t0-t4, a0
WritePalette:
// TODO do palette writes also go to the underlying nametable?

  addi sp, 8
  sw ra, -8 (sp)
  jal BeforeColorChange
  sw t0, -4 (sp)
  lw ra, -8 (sp)
  lw t0, -4 (sp)
  addi sp, -8

  andi t0, 0x1f
  ls_gp(lbu t2, palette_color_mask)
  ls_gp(lw t4, palette_lut)
  and t2, cpu_t0
  sll t2, 1
  add t2, t4
  lhu t4, 0 (t2)

  la_gp(t1, working_rgb_palette)
  sll t2, t0, 1
  add t1, t2

  andi t2, t0, 0b11
  bnez t2,+
  add t3, t0, gp

  xori t1, 0b1'0000<<1

// Background, mirror to the other one
// Alpha = 0
  xori t2, t0, 0b1'0000
  andi t4, 0xfffe
  sh t4, 0 (t1)
  add t2, gp
  sb cpu_t0, palette_ram - gp_base (t2)
  xori t1, 0b1'0000<<1
+
  sh t4, 0 (t1)

  jr ra
  sb cpu_t0, palette_ram - gp_base (t3)

// Call before a write to PPUMASK that changes grayscale or emphasis.
// cpu_t0: new value
// clobbers t0-t4, a0
ColorModeChanged:
  addi sp, 8
  sw ra, -8 (sp)
  jal BeforeColorChange
  nop
  lw ra, -8 (sp)
  addi sp, -8

  andi t0, cpu_t0, 1
  beqz t0,+
  lli t1, 0x3f
  lli t1, 0x30
+
  ls_gp(sb t1, palette_color_mask)
  andi t0, cpu_t0, 0b1110'0000
  sll t0, 2               // 128 bytes for each combination
  la t2, palette_lut_memory
  add t2, t0
  ls_gp(sw t2, palette_lut)

  la_gp(t3, palette_ram)
  la_gp(t4, working_rgb_palette)
-
  lbu t0, 0 (t3)
  and t0, t1
  sll t0, 1
  add t0, t2
  lhu t0, 0 (t0)
  andi a0, t3, 0b11       // palette_ram is aligned
  bnez a0,+
  addi t3, 1
  andi t0, 0xfffe         // transparent
+
  sh t0, 0 (t4)
  la_gp(a0, palette_ram + 32)
  bne t3, a0,-
  addi t4, 2
  jr ra
  nop

// The CPU is about to change a color. Finds out from which line on that counts.
// clobbers t0-t4, a0
BeforeColorChange:
  lw t0, task_ras + ppu_task * 4 (r0)
  la t1, end_instruction
  lw t0, 0 (t0)
  lw t1, 0 (t1)
  bne t0, t1, from_this_line        // the PPU isn't inside a line, see line_end.asm
  ld t0, target_cycle (r0)
  ld t1, task_times + ppu_task * 8 (r0)
  dadd t0, cycle_balance
  dsub t0, t1
  daddi t0, 128 * ppu_div
  bltz t0, from_this_line
  lbu t0, palette_changed (r0)
  lli t1, 1
  bne t0, t1, from_next_line
  nop
// The same line had a change in its first half
  addi sp, 8
  sw ra, -8 (sp)
  jal Palette.CommitLine
  nop
  lw ra, -8 (sp)
  addi sp, -8
from_next_line:
  lli t0, 2
  jr ra
  sb t0, palette_changed (r0)
from_this_line:
  lli t0, 1
  jr ra
  sb t0, palette_changed (r0)
