//define LOG_PPU_DATA()
//define LOG_VRAM_ADDR()
//define LOG_SPRITES()
//define DUMP_RGB_PALETTE()
//define DUMP_VRAM()

begin_low_page()

align_dcache()

// 0x0000-0x4000 in 0x400 (1K, >>10) pages
ppu_map:;     fill 4*16

align(8)
ppu_bg32_pat_lines:;  dd 0,0
ppu_bg32_atr_lines:;  dd 0
ppu_bg_x_lines:; dd 0
ppu_sp_pri:;  dd 0
ppu_sp0_cycle:; dd 0      // sprite 0 may hit from this time on, -1 for never
ppu_vblank_cycle:; dd 0   // start of the current or next vertical blank
data_read_time:; dd 0     // last read of $2007

ppu_catchup_cb:; dw 0
ppu_sprite_size_cb:; dw 0  // for a mapper that watches the size of the sprites
ppu_a12_mask:; dh 0  // 0x1000 on cartridges that watch address line 12
align(4)

ppu_scroll:;  dh 0

ppu_fine_x_scroll:; db 0
ppu_scroll_latch:; db 0
ppu_read_buffer:; db 0
ppu_ctrl:;    db 0
ppu_mask:;    db 0
ppu_status:;  db 0
ppu_vblank_suppressed:; db 0
align(2)
ppu_open_bus:; db 0       // last value on the bus to the CPU
ppu_open_bus_frames:; db 0  // until it fades
cur_scanline:;  db 0
odd_frame:;   db 0
oam_addr:;    db 0
are_sprites_evaled:;  db 0
chosen_fine_x_scroll:; db 0

align(4)

end_low_page()

begin_bss()
align(32)
ppu_ram:; fill 0x800

oam:; fill 0x100

align(64)
working_rgb_palette:; fill 32*2
palette_ram:; fill 32

align(8)
num_sprites_line:; fill 248    // line 240 is searched but not drawn
align(8)
sprites_line:; fill 8*248

align(8)
ppu_catchup_current_cycle:; dd 0
ppu_catchup_ra:; dw 0

align(4)
conv_pos:;      dw 0
bg_pat_pos:;    dw 0
sp_pat_pos:;    dw 0

bg_atr_pos:;    dw 0
sp_atr_pos:;    dw 0
sp_x_pos:;      dw 0

ppu_frame_count:; dw 0

conv_write_cached:; db 0

align(4)

end_bss()

constant idle_pixels(1)
constant tile_pixels(8)
constant sprite_fetch_pixels(tile_pixels*8)
constant bg_prefetch_tiles(2)
constant bg_prefetch_pixels(tile_pixels*bg_prefetch_tiles)
constant bg_fetch_tiles(34)
constant bg_dummy_nt_pixels(4)
constant visible_pixels(256)
constant hblank_pixels(sprite_fetch_pixels+bg_prefetch_pixels+bg_dummy_nt_pixels)
constant nmi_delay(2)
constant nmi_cancel_time(3 * ppu_div)  // reading the flag this soon after vertical blank stops the NMI
constant scanline_pixels(idle_pixels+visible_pixels+hblank_pixels)
constant vblank_delay(1)

// The MMC3 counter ticks when address line 12 rises after being low for a while. With background
// tiles at $0000 and sprites at $1000 that is at the first sprite tile, the other way around at the
// first background tile. It does not tick with both in the same half. Tall sprites use both.
// Bit n of each number is for bits 3 to 5 of PPUCTRL being n.
constant mmc3_sprites_high(0b0011'0010)
constant mmc3_bg_high(0b1100'0100)
constant mmc3_sprite_irq_delay(5)
constant mmc3_bg_irq_delay(5)
constant mmc3_first_bg_irq_delay(6)
macro mmc3_clock(evaluate modes, evaluate delay) {
scope {#} {
  lbu t0, ppu_mask (r0)
  lbu t1, ppu_ctrl (r0)
  andi t0, 0b0001'1000
  beqz t0, no_tick
  srl t1, 3
  andi t1, 0b111
  lli t0, {modes}
  srlv t0, t1
  andi t0, 1
  beqz t0, no_tick
  nop
  jal MMC3ScanlineCounter
  daddi cycle_balance, {delay} * ppu_div
  daddi cycle_balance, -{delay} * ppu_div
no_tick:
}
}

begin_overlay_region(ppu_overlay)
begin_overlay(base)
scope ppu_base {
include "ppu_task.asm"
}

begin_overlay(mmc2)
scope ppu_mmc2 {
define PPU_MMC2()
include "ppu_task.asm"
}

begin_overlay(mmc3)
scope ppu_mmc3 {
define PPU_MMC3()
include "ppu_task.asm"
}

begin_overlay(mmc4)
scope ppu_mmc4 {
define PPU_MMC4()
include "ppu_task.asm"
}

begin_overlay(mmc5)
scope ppu_mmc5 {
define PPU_MMC5()
include "ppu_task.asm"
}

begin_overlay(rambo)
scope ppu_rambo {
define PPU_RAMBO()
include "ppu_task.asm"
}

end_overlay_region()

include "palette.asm"
include "sprite0.asm"
include "sprite_overflow.asm"

scope PPU {
Init:
  addi sp, 8
  sw ra, -8(sp)

// Init vars
  lli ppu_vaddr, 0
  sw r0, ppu_catchup_cb (r0)
  sw r0, ppu_sprite_size_cb (r0)
  sh r0, ppu_a12_mask (r0)
  sh r0, ppu_scroll (r0)
  sb r0, ppu_fine_x_scroll (r0)
  sb r0, ppu_scroll_latch (r0)
  sb r0, ppu_read_buffer (r0)
  sb r0, ppu_ctrl (r0)
  sb r0, ppu_mask (r0)
  sb r0, ppu_status (r0)
  sb r0, ppu_vblank_suppressed (r0)
  sh r0, ppu_open_bus (r0)
  sb r0, cur_scanline (r0)
  sb r0, odd_frame (r0)
  sb r0, oam_addr (r0)
  la t0, rgb_palette0
  ls_gp(sb r0, conv_write_cached)
  ls_gp(sw r0, frames_finished)
  ls_gp(sw r0, ppu_frame_count)

// Clear VRAM
  lli t0, 0x800
  la t1, ppu_ram
-
  sd r0, 0 (t1)
  addi t0, -8
  bnez t0,-
  addi t1, 8

// Clear OAM
  lli t0, 0x100
  la t1, oam
-
  sd r0, 0 (t1)
  addi t0, -8
  bnez t0,-
  addi t1, 8

// Clear CHR RAM
  lli t0, 0x2000
  la t1, chrram
-
  sd r0, 0 (t1)
  addi t0, -8
  bnez t0,-
  addi t1, 8

// Clear palette RAM
  ls_gp(sd r0, palette_ram + 0)
  ls_gp(sd r0, palette_ram + 8)
  ls_gp(sd r0, palette_ram + 16)
  ls_gp(sd r0, palette_ram + 24)

// Clear RGB palette and blank palette
  la_gp(t4, working_rgb_palette)
  la t1, rgb_palette0
  sh r0, 0 (t1)
  sh r0, 0x20*2 (t1)
  sh r0, 0x20*4 (t1)
  sh r0, 0x20*6 (t1)
  sh r0, 0 (t4)

  lli t0, 0x0001
  lli t2, 31
-
  sh t0, 2 (t1)
  sh r0, 2 + 0x20*2 (t1)
  sh t0, 2 + 0x20*4 (t1)
  sh r0, 2 + 0x20*6 (t1)
  sh t0, 2 (t4)
  addi t4, 2
  addi t2, -1
  bnez t2,-
  addi t1, 2

  la t1, rgb_palette0
  la t0, 0x20*8/DCACHE_LINE
-
  cache data_hit_write_back, 0(t1)
  addi t0, -1
  bnez t0,-
  addi t1, DCACHE_LINE

  load_overlay_from_rom(ppu_overlay, base)

  la a0, 0
  la_gp(a1, ppu_base.FrameLoop)
  jal Scheduler.ScheduleTaskFromNow
  lli a2, ppu_task

  jal SetConvertPos
  lli a0, 0

  jal Palette.Init
  nop

  jal StartFrame
  ls_gp(sb r0, conv_dst_idx)

  lw ra, -8(sp)
  jr ra
  addi sp, -8

// a0 = 0 to reset, 1 to advance
SetConvertPos:
  lli t3, 0
  la t2, conv_src_buffer
  beqz a0,+
  ls_gp(lw t1, conv_pos)

  ls_gp(lbu t3, conv_write_cached)
  addi t3, 1
  lli t0, num_conv_buffers
  beq t3, t0, SetConvertPos
  lli a0, 0
  la t2, conv_src_size
  add t2, t1
+
  ls_gp(sb t3, conv_write_cached)
  lui t0, SP_MEM_BASE
  sw t3, SP_DMEM + dmem_conv_buf_write (t0)
  ls_gp(sw t2, conv_pos)

  addi t0, t2, src_bg_pat
  ls_gp(sw t0, bg_pat_pos)

  addi t0, t2, src_sp_pat
  ls_gp(sw t0, sp_pat_pos)

  addi t0, t2, src_bg_atr
  ls_gp(sw t0, bg_atr_pos)

  addi t0, t2, src_sp_atr
  ls_gp(sw t0, sp_atr_pos)

  addi t0, t2, src_sp_x
  ls_gp(sw t0, sp_x_pos)

  jr ra
  nop

WriteCtrl:
// In: cpu_t0
  lbu t0, ppu_ctrl (r0)

// Nametable select
  lhu t2, ppu_scroll (r0)
  andi t3, cpu_t0, 0b11
  andi t2, (0b11 << 10) ^ 0x7fff
  sll t3, 10
  or t2, t3
  sh t2, ppu_scroll (r0)

  xor t1, t0, cpu_t0
  andi t2, t1, 0b0010'0000 // sprite height
  beqz t2,+
  nop
  sb r0, are_sprites_evaled (r0)
  lw t2, ppu_sprite_size_cb (r0)
  beqz t2,+
  nop
  addi sp, 16
  sd t1, -8 (sp)
  sw ra, -16 (sp)
  jalr t2
  sb cpu_t0, ppu_ctrl (r0)
  ld t1, -8 (sp)
  lw ra, -16 (sp)
  addi sp, -16
+

// NMI
  andi t1, 0b1000'0000
  beqz t1,+
  sb cpu_t0, ppu_ctrl (r0)

// NMI flag changed, raise NMI if newly enabled during vblank
  lbu t1, ppu_status (r0)
  and t0, cpu_t0, t1
  andi t0, 0b1000'0000
  ld t1, target_cycle (r0)
  beqz t0,+
  dadd t1, cycle_balance
// The flag may still show in the moment it is cleared, but it raises no NMI any more
  ld t2, ppu_vblank_cycle (r0)
  la t3, vblank_lines * (scanline_pixels * ppu_div)
  dsub t2, t1, t2
  dsub t2, t3
  bgez t2,+
  nop
  sd t1, nmi_time (r0)
  jr ra
  sb t0, nmi_pending (r0)
+
// Turning it off can still stop an NMI that has just begun
  andi t2, cpu_t0, 0b1000'0000
  ld t0, ppu_vblank_cycle (r0)
  bnez t2,+
  dsub t0, t1, t0
  sltiu t0, nmi_cancel_time
  beqz t0,+
  nop
  sb r0, nmi_pending (r0)
+
  jr ra
  nop

WriteScroll:
// In: cpu_t0
  lbu t1, ppu_scroll_latch (r0)
  lhu t0, ppu_scroll (r0)
  xori t2, t1, 1
  bnez t1,+
  sb t2, ppu_scroll_latch (r0)

// First write, X
  andi t0, 0b111'1111'1110'0000
  srl t1, cpu_t0, 3
  or t0, t1
  sh t0, ppu_scroll (r0)

  andi t1, cpu_t0, 0b111
  jr ra
  sb t1, ppu_fine_x_scroll (r0)

+
// Second write, Y
  andi t0, 0b000'1100'0001'1111
  sll t1, cpu_t0, 2
  andi t1, 0b000'0011'1110'0000
  or t0, t1
  sll t1, cpu_t0, 12
  andi t1, 0b111'0000'0000'0000
  or t0, t1

  jr ra
  sh t0, ppu_scroll (r0)

WriteAddr:
// In: cpu_t0
  lbu t1, ppu_scroll_latch (r0)
  lhu t0, ppu_scroll (r0)
  xori t2, t1, 1
  bnez t1,+
  sb t2, ppu_scroll_latch (r0)

// First write, high
  andi t0, 0x00ff
  andi t1, cpu_t0, 0b111'1111
  sll t1, 8
  or t0, t1
  jr ra
  sh t0, ppu_scroll (r0)

+
// Second write, low
  andi t0, 0x7f00
  or t0, cpu_t0
  sh t0, ppu_scroll (r0)
  move t1, ppu_vaddr
  move ppu_vaddr, t0

// t1: old address. For cartridges that watch address line 12
AddressChanged:
  lhu t2, ppu_a12_mask (r0)
  xor t1, ppu_vaddr
  and t2, ppu_vaddr
  and t2, t1
  bnez t2, a12_rises
  nop
  jr ra
  nop

a12_rises:
// While the PPU draws, the address does not show on the bus
  lbu t2, ppu_mask (r0)
  ld t0, target_cycle (r0)
  andi t2, 0b0001'1000
  beqz t2,+
  ld t1, ppu_vblank_cycle (r0)
  dadd t0, cycle_balance
  dsub t0, t1
  la t1, vblank_lines * (scanline_pixels * ppu_div)
  dsub t0, t1
  bltz t0,+
  nop
  jr ra
  nop
+
  j MMC3ScanlineCounter
  nop

WriteData:
if {defined LOG_PPU_DATA} {
  addi sp, 8
  sw ra, -8 (sp)

  jal PrintStr0
  la_gp(a0, ppu_data_write_msg)

  move a0, cpu_t0
  jal PrintHex
  lli a1, 2

  jal PrintStr0
  la_gp(a0, ppu_data_arrow_msg)

  move a0, ppu_vaddr
  jal PrintHex
  lli a1, 4

  jal NewlineAndFlushDebug
  nop

  lw ra, -8 (sp)
  addi sp, -8
}

// In: cpu_t0
  lbu t1, ppu_ctrl (r0)
  move t0, ppu_vaddr
  andi t1, 0b0100 // increment
  beqz t1,+
  addi ppu_vaddr, 1
  addi ppu_vaddr, 31
+
  andi ppu_vaddr, 0x7fff

  andi t0, 0x3fff
  srl t1, t0, 10
  sll t1, 2
  lw t1, ppu_map (t1)
  addi t3, t0, -0x3f00
  bltz t3, done_write_data
  add t3, t1, t0
// Palette
// TODO do palette writes also go to the underlying nametable?

  andi t0, 0x1f
  ls_gp(lbu t2, palette_color_mask)
  ls_gp(lw t4, palette_lut)
  lli t3, 1
  sb t3, palette_changed (r0)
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

done_write_data:
  sb cpu_t0, 0 (t3)
  j AddressChanged
  move t1, t0

WriteOAM:
// In: cpu_t0
  lbu t2, oam_addr (r0)
  addi t3, gp, oam - gp_base
  addi t1, t2, 1
  andi t1, 0xff
  sb t1, oam_addr (r0)
  add t2, t3
  sb r0, are_sprites_evaled (r0)
  jr ra
  sb cpu_t0, 0 (t2)

ReadStatus:
// Out: cpu_t1

  ld a0, target_cycle (r0)
  ld t1, ppu_sp0_cycle (r0)
  dadd a0, cycle_balance
  bltz t1,+
  sb r0, ppu_scroll_latch (r0)
  dsub t0, a0, t1
  bltz t0,+
  lw t1, ppu_catchup_cb (r0)
// Sprite 0 may have hit by now
  beqz t1, read_status_fetched
  nop
  jalr t1
  nop
  ld a0, target_cycle (r0)
  dadd a0, cycle_balance
read_status_fetched:
  jal Sprite0.Check
  nop
+
  ld t1, ppu_overflow_cycle (r0)
  lbu cpu_t1, ppu_status (r0)
  bltz t1,+
  dsub t0, a0, t1
  bltz t0,+
  daddi t0, r0, -1
  ori cpu_t1, 0b0010'0000
  sd t0, ppu_overflow_cycle (r0)
+
  ld t1, ppu_vblank_cycle (r0)
  andi t0, cpu_t1, 0b0111'1111
  sb t0, ppu_status (r0)
  dsub t1, a0, t1       // time since vertical blank started
  beqz t1, read_status_suppress
  sltiu t2, t1, nmi_cancel_time
// A read in the first moments sees the flag but stops the NMI
  beqz t2, read_status_done
  nop
  sb r0, nmi_pending (r0)
read_status_done:
  lbu t0, ppu_open_bus (r0)
  andi cpu_t1, 0b1110'0000
  andi t0, 0b0001'1111
  or cpu_t1, t0
  j ppu_read_handler.done_restore_ra
  sb cpu_t1, ppu_open_bus (r0)

read_status_suppress:
// One pixel before, the flag won't be set at all
  lli t1, 1
  j read_status_done
  sb t1, ppu_vblank_suppressed (r0)

ReadData:
// Out: cpu_t1
// A DMA for the sample channel that stops the CPU at this read repeats it
  stopped_here(t0, t1, t2)
  ld t2, data_read_time (r0)
  sd t1, data_read_time (r0)
// The second of two reads in consecutive cycles does nothing
  daddi t2, cpu_div
  bne t2, t1,+
  nop
  jr ra
  lbu cpu_t1, ppu_open_bus (r0)
+
  bnez t0,+
  move a3, ra
  jal read_data_once
  nop
  jal read_data_once
  nop
  move ra, a3
+
read_data_once:
  lbu t1, ppu_ctrl (r0)
  move t0, ppu_vaddr
  andi t1, 0b0100 // increment
  beqz t1,+
  addi ppu_vaddr, 1
  addi ppu_vaddr, 31
+
  andi ppu_vaddr, 0x7fff

  andi t0, 0x3fff
  srl t1, t0, 10
  sll t1, 2
  lw t1, ppu_map (t1)

  lbu cpu_t1, ppu_read_buffer (r0)
  add t1, t0
  lbu t1, 0 (t1)

  addi t2, t0, -0x3f00
  bltz t2,+
  andi t3, t0, 0x1f
  add t3, gp

// The upper 2 bits come from the bus. Grayscale also changes what is read.
  lbu cpu_t1, palette_ram - gp_base (t3)
  lbu t2, ppu_mask (r0)
  lbu t0, ppu_open_bus (r0)
  andi t2, 1
  beqz t2, palette_read_color
  andi t0, 0b1100'0000
  andi cpu_t1, 0b11'0000
palette_read_color:
  andi cpu_t1, 0b11'1111
  or cpu_t1, t0
+
  sb cpu_t1, ppu_open_bus (r0)
  sb t1, ppu_read_buffer (r0)
  addi t1, ppu_vaddr, -1
  lbu t0, ppu_ctrl (r0)
  andi t0, 0b0100
  beqz t0, AddressChanged
  nop
  j AddressChanged
  addi t1, -31

ReadOAM:
// Out: cpu_t1
  lbu t0, oam_addr (r0)
  add t1, t0, gp
  lbu cpu_t1, oam - gp_base (t1)
  andi t0, 0b11
  xori t0, 2
  bnez t0,+
  nop
  andi cpu_t1, 0b1110'0011  // these attribute bits don't exist
+
  jr ra
  sb cpu_t1, ppu_open_bus (r0)

OAMDMA:
// In: cpu_t0
  sll t0, cpu_t0, 2
  lw t1, cpu_read_map (t0)
  sll t0, cpu_t0, 8
  add t0, t1

  lbu t2, oam_addr (r0)
  addi t3, gp, oam - gp_base

  move t1, t2
-
  lbu t4, 0 (t0)
  add t8, t1, t3
  andi t9, t1, 0b11
  xori t9, 2
  bnez t9,+
  nop
  andi t4, 0b1110'0011    // these attribute bits don't exist
+
  sb t4, 0 (t8)
  addi t1, 1
  andi t1, 0xff
  bne t1, t2,-
  addi t0, 1

  jr ra
  sb r0, are_sprites_evaled (r0)
}

include "ppu_tables.asm"

if {defined LOG_PPU_DATA} {
ppu_data_write_msg:
  db "PPUDATA ",0
ppu_data_arrow_msg:
  db " -> ",0
}
if {defined LOG_SPRITES} {
sprites_colon_msg:
  db ": ",0
}

align(4)
