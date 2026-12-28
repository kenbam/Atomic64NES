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
ppu_mask_lines:; dd 0
ppu_sp0_cycle:; dd 0      // sprite 0 may hit from this time on, -1 for never
ppu_vblank_cycle:; dd 0   // start of the current or next vertical blank
data_read_time:; dd 0     // last read of $2007

ppu_catchup_cb:; dw 0
ppu_sprite_size_cb:; dw 0  // for a mapper that watches the size of the sprites
ppu_a12_mask:; dh 0  // 0x1000 on cartridges that watch address line 12
ppu_rendering:; db 0    // the bits of ppu_mask that turn the picture on
line_rendering:; db 0   // the same for the end of this line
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
chosen_fine_x_scroll:; db 0   // of the line that gets fetched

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

// Mapper handlers use this before they change banks or nametables, so that the part of the line
// that is already on the screen gets fetched with the old ones. cpu_t0-cpu_t2 stay the same.
// Not from code that runs inside of the fetch, and only while ra is the way back to the CPU.
macro catch_up() {
  lw t0, ppu_catchup_cb (r0)
  beqz t0, {#}done
  nop
  sw ra, cpu_rw_handler_ra (r0)
  jalr t0
  nop
  lw ra, cpu_rw_handler_ra (r0)
{#}done:
}

// The same for a change of the tiles. The PPU reads them in the second half of the 8 pixels that
// a tile takes. A bank that comes this many pixels after the start still counts for it.
constant tile_read_delay(5)
macro catch_up_tiles() {
  lw t0, ppu_catchup_cb (r0)
  beqz t0, {#}done
  nop
  sw ra, cpu_rw_handler_ra (r0)
  jalr t0
  daddi cycle_balance, -tile_read_delay * ppu_div
  daddi cycle_balance, tile_read_delay * ppu_div
  lw ra, cpu_rw_handler_ra (r0)
{#}done:
}
