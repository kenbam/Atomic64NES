// Mapper 5: MMC5, ExROM

//define LOG_MMC5()

// A basic implementation:
// - all PRG and CHR modes, up to 64K PRG RAM
//   - save with 8K (1x8K or first of 2x8K)
// - extended attributes, fill mode
// - multiplier
// - reading $5010 and $5015 is missing
// - no split scrolling

scope Mapper5: {
Init:
  addi sp, 8
  sw ra, -8 (sp)

// Init vars
  ls_gp(sd r0, mmc5_chr_a + 0)
  ls_gp(sd r0, mmc5_chr_a + 8)
  ls_gp(sd r0, mmc5_chr_b)
  ls_gp(sd r0, mmc5_prg)
  ls_gp(sb r0, mmc5_chr_high)
  ls_gp(sb r0, mmc5_last_set)
  ls_gp(sb r0, mmc5_fill_tile)
  ls_gp(sb r0, mmc5_fill_color)
  lli t0, -1
  ls_gp(sb t0, mmc5_prg + 4)
  ls_gp(sh t0, mmc5_mult1)
  lli t0, 3
  ls_gp(sb t0, mmc5_prg_mode)
  ls_gp(sb t0, mmc5_chr_mode)
  ls_gp(sb r0, mmc5_irq_enabled)
  ls_gp(sb r0, mmc5_in_frame)
  ls_gp(sb r0, mmc5_extended_ram_mode)

// Init TLB
// These 5 8K pages should be adjacent in virtual address and TLB index space,
// so only the first address and index is stored.

// 8K page for 0x6000-0x8000
  jal TLB.AllocateVaddr
  lli a0, 0x2000
  ls_gp(sw a0, mmc5_prgrom_vaddr)
  ls_gp(sb a1, mmc5_prgrom_tlb_index)

// 8K page for 0x8000-0xa000
  jal TLB.AllocateVaddr
  lli a0, 0x2000

// 8K page for 0xa000-0xc000
  jal TLB.AllocateVaddr
  lli a0, 0x2000

// 8K page for 0xc000-0xe000
  jal TLB.AllocateVaddr
  lli a0, 0x2000

// 8K page for 0xe000-0x1'0000
  jal TLB.AllocateVaddr
  lli a0, 0x2000

// Map PRG (WRAM, PRG-ROM). SetPRG changes the writes when ROM is mapped.
  ls_gp(lw t0, mmc5_prgrom_vaddr)
  addi t0, -0x6000
  lli t2, 0
  lli t3, 0xa0

-
  sw t0, cpu_read_map + 0x60 * 4 (t2)
  sw t0, cpu_write_map + 0x60 * 4 (t2)
  addi t3,-1
  bnez t3,-
  addi t2, 4

// Set up save RAM using NES 2.0
// Note: By default all 3 bits are used, specific masking isn't needed since the
// same bank index is used consistently. This can be overridden to control save
// RAM placement.
  lli a1, 0b111
  ls_gp(lbu t0, flags6)
  andi t0, 0b10 // persistent memory present
  beqz t0, finish_save_ram
  lli a0, 0 // by default disable save
  ls_gp(lbu t0, flags7)
  lli t1, 0b1000
  andi t0, 0b1100
  bne t0, t1, finish_save_ram
  nop
  ls_gp(lbu t0, nes_header + 10) // PRG-RAM size
  srl t1, t0, 4       // non-volatile size
  beqz t1, finish_save_ram
  nop

  lli t1, 0b0111'0111 // 8K V, 8K NV, log2(8K/64) = 7
  beq t0, t1, save_8k
  lli t1, 0b0111'0000 // 8K NV
  bne t0, t1,+
  nop
save_8k:
  la a0, nes_extra_ram
  j finish_save_ram
  lli a1, 0b100 // only chip select (1 should be open bus for 1x8K)
+
  // TODO 32k save?

finish_save_ram:
  ls_gp(sw a0, save_ram_8k_addr)
  ls_gp(sb a1, mmc5_extra_ram_bank_mask)

// Map config register page
  la_gp(t1, Write50)
  sw t1, cpu_write_map + 0x50 * 4 (r0)
  la_gp(t1, Write51)
  sw t1, cpu_write_map + 0x51 * 4 (r0)
  la_gp(t1, Write52)
  sw t1, cpu_write_map + 0x52 * 4 (r0)
  la_gp(t1, Read52)
  sw t1, cpu_read_map + 0x52 * 4 (r0)

// Map extended RAM into CPU at 0x5c00-0x6000
  la t0, (four_screen_ram & rdram_mask) + tlb_rdram - 0x5c00
  lli t1, (4-1) * 4
-
  sw t0, cpu_read_map + 0x5c * 4 (t1)
  sw t0, cpu_write_map + 0x5c * 4 (t1)
  bnez t1,-
  addi t1, -4

  jal RemapPRG
  nop
  jal RemapCHR
  nop
  la_gp(t0, RemapCHR)
  sw t0, ppu_sprite_size_cb (r0)
  jal Fill
  nop
  load_overlay_from_rom(extra_sound, mmc5)
  jal SoundMMC5.InitSound
  nop

// Load our hooked PPU
  load_overlay_from_rom(ppu_overlay, mmc5)
  la a0, 0
  la_gp(a1, ppu_mmc5.FrameLoop)
  jal Scheduler.ScheduleTaskFromNow
  lli a2, ppu_task

  lw ra, -8 (sp)
  jr ra
  addi sp, -8

Write50:
  andi a0, cpu_t1, 0xff
  sltiu t0, a0, 0x16
  beqz t0, unimplemented
  nop
  j SoundMMC5.LogSound
  move a1, cpu_t0

// cpu_t0: value
// cpu_t1: address
Write51:
if {defined LOG_MMC5} {
  addi sp, 8
  sw ra, -8(sp)

  jal PrintStr0
  la_gp(a0, mmc5_msg)

  move a0, cpu_t0
  jal PrintHex
  lli a1, 2

  jal PrintStr0
  la_gp(a0, mmc5_arrow_msg)

  move a0, cpu_t1
  jal PrintHex
  lli a1, 4

  jal NewlineAndFlushDebug
  nop

  lw ra, -8(sp)
  addi sp, -8
}
  addi a0, cpu_t1, -0x5113
  sltiu t0, a0, 5
  bnez t0, WritePRG
  addi t0, cpu_t1, -0x5100
  beqz t0, WritePRGMode
  nop

// The rest of these registers affect rendering, catchup the PPU
  lw t1, ppu_catchup_cb (r0)
  beqz t1,+
  nop
  sw ra, cpu_rw_handler_ra (r0)
  jalr t1
  nop
  lw ra, cpu_rw_handler_ra (r0)
+
  addi a0, cpu_t1, -0x5120
  bltz a0, not_chr_bank
  addi t0, a0, -12
  bltz t0, WriteCHR
  addi t0, a0, -0x10
  bnez t0, unimplemented
  nop
  andi t0, cpu_t0, 0b11
  jr ra
  ls_gp(sb t0, mmc5_chr_high)

not_chr_bank:
  addi t0, cpu_t1, -0x5101
  beqz t0, WriteCHRMode
  addi t0, -3
  beqz t0, WriteExtendedMode
  addi t0, -1
  beqz t0, Nametable
  addi t0, -1
  beqz t0, WriteFillTile
  addi t0, -1
  beqz t0, WriteFillColor
  nop
unimplemented:
  jr ra
  nop

WriteExtendedMode:
// TODO maybe should affect 0x5c00 access?
  andi t0, cpu_t0, 0b11
  jr ra
  ls_gp(sb t0, mmc5_extended_ram_mode)

WriteFillTile:
  j Fill
  ls_gp(sb cpu_t0, mmc5_fill_tile)

WriteFillColor:
  ls_gp(sb cpu_t0, mmc5_fill_color)

// The nametable that is the same everywhere
Fill:
  ls_gp(lbu t0, mmc5_fill_tile)
  sll t1, t0, 8
  or t0, t1
  sll t1, t0, 16
  or t0, t1
  la t2, four_screen_ram + 0x400
  lli t3, 0x3c0
-
  sw t0, 0 (t2)
  addi t3, -4
  bnez t3,-
  addi t2, 4
  ls_gp(lbu t0, mmc5_fill_color)
  andi t0, 0b11
  sll t1, t0, 2
  or t0, t1
  sll t1, t0, 4
  or t0, t1
  sll t1, t0, 8
  or t0, t1
  sll t1, t0, 16
  or t0, t1
  lli t3, 0x40
-
  sw t0, 0 (t2)
  addi t3, -4
  bnez t3,-
  addi t2, 4
  jr ra
  nop

WritePRGMode:
  andi t0, cpu_t0, 0b11
  ls_gp(lbu t1, mmc5_prg_mode)
  beq t0, t1, unimplemented
  ls_gp(sb t0, mmc5_prg_mode)
  j RemapPRG
  nop

// a0: 0 for $5113 to 4 for $5117
WritePRG:
  la_gp(t1, mmc5_prg)
  addu t1, a0
  lbu t0, 0 (t1)
  beq t0, cpu_t0, unimplemented
  sb cpu_t0, 0 (t1)

// All five windows. A larger bank takes the register of its last window.
RemapPRG:
  addi sp, 8
  sw ra, -8 (sp)
  lli v1, 4
-
  jal MapWindow
  nop
  addi v1, -1
  bgez v1,-
  nop
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

// v1: window, 0 for $6000 to 4 for $E000
MapWindow:
  move t0, v1             // register
  beqz v1, window_ready
  lli t1, 0               // the bits of the bank that the address replaces
  ls_gp(lbu t2, mmc5_prg_mode)
  addi t3, v1, -3
  beqzl t2, window_ready
  lli t0, 4
  addi t2, -3
  beqz t2, window_ready
  addi t2, 1
  bltz t3, half
  nop
  beqz t2, window_ready   // mode 2 has two small banks at $C000
  nop
  j window_ready
  lli t0, 4
half:
  lli t0, 2
window_ready:
  ls_gp(lbu t2, mmc5_prg_mode)
  beqz v1, mask_ready
  nop
  beqzl t2, mask_ready
  lli t1, 0b11
  addi t3, v1, -3
  addi t2, -2
  bltzl t2, mask_ready    // mode 1
  lli t1, 0b01
  bnez t2, mask_ready     // mode 3
  nop
  bltzl t3, mask_ready
  lli t1, 0b01
mask_ready:
  la_gp(t2, mmc5_prg)
  addu t2, t0
  lbu a1, 0 (t2)
  nor t2, t1, r0
  and t2, a1
  addi t3, v1, -1
  and t3, t1
  move t4, a1
  or a1, t2, t3
  move a0, v1
  beqz v1, MMC5Set8KRAMBank
  addi t0, -4
  beqz t0, map_rom
  andi t4, 0x80
  beqz t4, MMC5Set8KRAMBank
map_rom:
  andi a1, 0x7f
  j MMC5Set8KPRGBank
  nop

WriteCHRMode:
  andi t0, cpu_t0, 0b11
  ls_gp(lbu t1, mmc5_chr_mode)
  beq t0, t1, unimplemented
  ls_gp(sb t0, mmc5_chr_mode)
  j RemapCHR
  nop

// a0: 0-7 for the first set, 8-11 for the second one
WriteCHR:
  ls_gp(lbu t0, mmc5_chr_high)
  sll t0, 8
  or t0, cpu_t0
  sll t1, a0, 1
  la_gp(t2, mmc5_chr_a)
  addu t1, t2
  lhu t2, 0 (t1)
  slti t3, a0, 8
  xori t3, 1
  ls_gp(lbu t4, mmc5_last_set)
  xor t2, t0
  xor t4, t3
  or t2, t4
  beqz t2, unimplemented
  sh t0, 0 (t1)
  ls_gp(sb t3, mmc5_last_set)

// Tall sprites use the first set and the background the second one. With small sprites both use
// the set that was written last.
// clobbers t0-t4, t8, t9, a0-a3
RemapCHR:
  ls_gp(lbu a2, mmc5_chr_mode)
  la_gp(t0, chr_masks)
  addu a2, t0
  lbu a2, 0 (a2)          // pages in a bank, less one
  lbu t0, ppu_ctrl (r0)
  andi t0, 0b10'0000
  ls_gp(lbu t9, mmc5_last_set)
  sltu t0, r0, t0         // tall sprites
  ls_gp(lw a3, chrrom_start)
  ls_gp(lw t8, chrrom_mask)
  lli a0, 7

remap_page:
// First set
  or t1, a0, a2
  sll t1, 1
  la_gp(t2, mmc5_chr_a)
  addu t2, t1
  lhu t1, 0 (t2)
  addi t3, a2, 1
  mult t1, t3
  and t2, a0, a2
  mflo t1
  addu t1, t2
  sll t1, 10
  and t1, t8
  addu t1, a3
  sll t2, a0, 10
  subu t1, t2             // for the first set

// Second set, four banks for both halves
  andi t2, a0, 0b11
  andi t3, a2, 0b11
  or t2, t3
  sll t2, 1
  la_gp(t3, mmc5_chr_b)
  addu t2, t3
  lhu t2, 0 (t2)
  addi t3, a2, 1
  mult t2, t3
  and t3, a0, a2
  mflo t2
  addu t2, t3
  sll t2, 10
  and t2, t8
  addu t2, a3
  sll t3, a0, 10
  subu t2, t3             // for the second set

  sll t3, a0, 2
  addu t4, t3, gp
  bnez t0, page_ready
  nop
  bnezl t9, page_ready
  move t1, t2
  move t2, t1
page_ready:
  sw t1, ppu_map (t3)
  sw t2, mmc5_pattern_map - gp_base (t4)
  bnez a0, remap_page
  addi a0, -1
  jr ra
  nop

chr_masks:
  db 7, 3, 1, 0

name_table_pages:
  dw ppu_ram
  dw ppu_ram + 0x400
  dw four_screen_ram // rough approximation of internal extended RAM
  dw four_screen_ram + 0x400 // fill mode

Nametable:
  sll t1, cpu_t0, 2

  andi t2, t1, 0b1100
  add t2, gp
  lw t2, name_table_pages - gp_base (t2)
  srl t1, 2
  subi t2, 0x2000
  sw t2, ppu_map + 8*4 (r0)

  andi t2, t1, 0b1100
  add t2, gp
  lw t2, name_table_pages - gp_base (t2)
  srl t1, 2
  subi t2, 0x2400
  sw t2, ppu_map + 9*4 (r0)

  andi t2, t1, 0b1100
  add t2, gp
  lw t2, name_table_pages - gp_base (t2)
  srl t1, 2
  subi t2, 0x2800
  sw t2, ppu_map + 10*4 (r0)

  andi t2, t1, 0b1100
  add t2, gp
  lw t2, name_table_pages - gp_base (t2)
  subi t2, 0x2c00
  sw t2, ppu_map + 11*4 (r0)

  jr ra
  nop

MMC5Set8KPRGBank:
// a0: 8K page index (0: 0x6000-0x8000, 1: 0x8000-0xa000, etc)
// a1: 8K bank to use
  ls_gp(lbu t3, mmc5_prgrom_tlb_index)
  ls_gp(lwu t1, prgrom_mask)
  add t3, a0
  ls_gp(lw t0, mmc5_prgrom_vaddr)
  sll t2, a1, 13 // 8K
  ls_gp(lw a1, prgrom_start_phys)
  and t1, t2
  add a1, t1

// Writes don't reach the ROM
  la_gp(t2, unimplemented)
  sll a0, 13 // 8K
  j map_writes
  add a0, t0

MMC5Set8KRAMBank:
// a0: 8K page index (0: 0x6000-0x8000, 1: 0x8000-0xa000, etc)
// a1: 8K bank to use
  ls_gp(lbu t3, mmc5_prgrom_tlb_index)
  ls_gp(lbu t1, mmc5_extra_ram_bank_mask)
  ls_gp(lw t0, mmc5_prgrom_vaddr)
  and a1, t1
  add t3, a0

  sll t2, a1, 2
  add t2, gp
  lw a1, extra_ram_pages - gp_base (t2)

  addi t2, t0, -0x6000
  sll a0, 13 // 8K
  add a0, t0

// t2: what to put into the write map
map_writes:
  subu t1, a0, t0
  srl t1, 6               // 4 bytes for each 256
  lw t4, cpu_write_map + 0x60 * 4 (t1)
  beq t4, t2, writes_mapped
  lli t4, 0x20
-
  sw t2, cpu_write_map + 0x60 * 4 (t1)
  addi t4, -1
  bnez t4,-
  addi t1, 4
writes_mapped:
// Tail call
  j TLB.Map8K
  mtc0 t3, Index

extra_ram_pages:
  dw nes_extra_ram & 0x1fff'ffff
  dw nes_mmc5_ram1 & 0x1fff'ffff
  dw nes_mmc5_ram2 & 0x1fff'ffff
  dw nes_mmc5_ram3 & 0x1fff'ffff
  dw nes_mmc5_ram4 & 0x1fff'ffff
  dw nes_mmc5_ram5 & 0x1fff'ffff
  dw nes_mmc5_ram6 & 0x1fff'ffff
  dw nes_mmc5_ram7 & 0x1fff'ffff

Read52:
// cpu_t1: address
// return value in cpu_t1
  lli t1, 0x5204
  beq cpu_t1, t1, ReadIRQ
  lli t1, 0x5205
  beq cpu_t1, t1, ReadMultLow
  lli t1, 0x5206
  beq cpu_t1, t1, ReadMultHigh
  nop

  jr ra
  lli cpu_t1, 0 // TODO open bus?

ReadIRQ:
  lbu t0, irq_pending (r0)
  irq_clear(intMapper, t1, t2)
  andi t0, intMapper
  beqz t0,+
  ls_gp(lbu cpu_t1, mmc5_in_frame)
  ori cpu_t1, 0b1000'0000 // IRQ pending
+
  jr ra
  nop

Write52:
// cpu_t0: value
// cpu_t1: address
  lli t1, 0x5203
  beq cpu_t1, t1, WriteScanlineCompare
  lli t1, 0x5204
  beq cpu_t1, t1, WriteIRQ
  lli t1, 0x5205
  beq cpu_t1, t1, WriteMult1
  lli t1, 0x5206
  beq cpu_t1, t1, WriteMult2
  nop

  jr ra
  nop

ScanlineCounter:
  lbu t1, ppu_mask (r0)
  ls_gp(lbu t0, mmc5_in_frame)
  andi t1, 0b0001'1000
  bnez t1,+
  ls_gp(lbu t2, mmc5_irq_enabled)

// rendering disabled, clear in-frame
  j Scheduler.FinishTask
  ls_gp(sb r0, mmc5_in_frame)
+

  bnez t0,+
  ls_gp(lbu t1, mmc5_irq_scanline)

// in-frame becomes true:
// init scanline counter, set in-frame, clear pending IRQ
  irq_clear(intMapper, t0, t1)
  lli t0, 0b0100'0000
  ls_gp(sb t0, mmc5_in_frame)
  j Scheduler.FinishTask
  ls_gp(sb r0, mmc5_cur_scanline)
+

  ls_gp(lbu t0, mmc5_cur_scanline)
  andi t2, 0b1000'0000
  addi t0, 1
  beqz t2,+
  ls_gp(sb t0, mmc5_cur_scanline)
  bne t0, t1,+
  nop
  irq_raise(intMapper, t0, t1)
+

  j Scheduler.FinishTask
  nop

ClearInFrameAndIRQ:
// clear in-frame, clear pending IRQ
  irq_clear(intMapper, t0, t1)
  jr ra
  ls_gp(sb r0, mmc5_in_frame)

WriteScanlineCompare:
  jr ra
  ls_gp(sb cpu_t0, mmc5_irq_scanline)

WriteIRQ:
  jr ra
  ls_gp(sb cpu_t0, mmc5_irq_enabled)

WriteMult1:
  jr ra
  ls_gp(sb cpu_t0, mmc5_mult1)

WriteMult2:
  jr ra
  ls_gp(sb cpu_t0, mmc5_mult2)

ReadMultLow:
  ls_gp(lbu t0, mmc5_mult1)
  ls_gp(lbu t1, mmc5_mult2)
  mult t0, t1
  mflo cpu_t1
  jr ra
  andi cpu_t1, 0xff

ReadMultHigh:
  ls_gp(lbu t0, mmc5_mult1)
  ls_gp(lbu t1, mmc5_mult2)
  mult t0, t1
  mflo cpu_t1
  srl cpu_t1, 8
  jr ra
  andi cpu_t1, 0xff
}

begin_bss()
align(8)
mmc5_chr_a:; fill 16    // $5120-$5127
mmc5_chr_b:; fill 8     // $5128-$512B
mmc5_prg:; fill 8       // $5113-$5117
mmc5_pattern_map:; dw 0,0,0,0,0,0,0,0

mmc5_prgrom_vaddr:; dw 0

mmc5_mult1:; db 0
mmc5_mult2:; db 0

mmc5_prgrom_tlb_index:; db 0
mmc5_prg_mode:; db 0
mmc5_chr_mode:; db 0
mmc5_chr_high:; db 0
mmc5_last_set:; db 0    // 1 when the second set was written last
mmc5_fill_tile:; db 0
mmc5_fill_color:; db 0
mmc5_cur_scanline:; db 0
mmc5_irq_scanline:; db 0
mmc5_irq_enabled:; db 0
mmc5_in_frame:; db 0
mmc5_extended_ram_mode:; db 0
mmc5_extra_ram_bank_mask:; db 0

align(4)
end_bss()

if {defined LOG_MMC5} {
mmc5_msg:
  db "MMC5 write: ",0
mmc5_arrow_msg:
  db " -> ",0
}
