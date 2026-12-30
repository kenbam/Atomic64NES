// All memory with a fixed address, for tools/check_memory.py. A constant with an address in RDRAM that
// is missing here fails the build. Variables between begin_bss and end_bss and the code of overlays
// get into the list by themselves.

memory(resident_code, alone, 0x8000'0400, pc() - 0x8000'0400)

// Backwards from the end of the first MB
memory(four_screen_ram, alone, four_screen_ram, 0x800)
memory(chrram, alone, chrram, 0x8000)
memory(nes_mmc5_ram7, mmc5_ram/mmc5, nes_mmc5_ram7, nes_extra_ram_size * 7)
// The boards with a flash don't have the RAM of the MMC5
memory(flash_image, mmc5_ram/flash, flash_image, flash_image_max)
memory(flash_sectors, mmc5_ram/flash, flash_sectors, flash_told + 1 - flash_sectors)
memory(flash_verify, mmc5_ram/flash, flash_verify, nes_extra_ram_save_verify - flash_verify)
// save_busy keeps the two kinds of saves apart
memory(flash_verify_end, save_busy/flash, nes_extra_ram_save_verify, flash_verify + flash_image_max - nes_extra_ram_save_verify)
memory(nes_extra_ram_save_verify, save_busy/small, nes_extra_ram_save_verify, nes_extra_ram_size)
memory(nes_extra_ram_save_copy, save_copy/small, nes_extra_ram_save_copy, nes_extra_ram_size)
memory(nes_extra_ram, extra_ram/small, nes_extra_ram, nes_extra_ram_size)
// Games with 16K or 32K have it at large_ram
memory(large_ram, mmc5_ram/large, large_ram, large_ram_size)
memory(large_copy, mmc5_ram/large, large_copy, nes_extra_ram_save_verify - large_copy)
memory(large_copy_end, save_busy/large, nes_extra_ram_save_verify, nes_extra_ram_size)
memory(large_verify, save_copy/large, large_verify, large_verify_size)
memory(large_table, extra_ram/large, nes_extra_ram, large_end - nes_extra_ram)
memory(low_page, alone, 0x8000'0000 + low_page_ram_base, low_page_pc - low_page_base)

// Between the overlays
memory(sound_log, alone, sound_log, sound_log_size * 8)
memory(sound_mix, alone, sound_mix, 0x400)
memory(sound_saved_regs, alone, sound_saved_regs, 14 * 8)
memory(noise_cells, alone, Sound5B.noise_cells, 0x400)
memory(envelope_cells, alone, Sound5B.envelope_cells, 0x400)
memory(autosave_table, alone, autosave_table - autosave_blocks, autosave_blocks * 17)
memory(tiles, alone, FineScroll.tiles, 33 * 2)
memory(moved, alone, FineScroll.moved, 33 * 2)
memory(starts, alone, FineScroll.starts, (FineScroll.max_changes + 2) * 2)
memory(amounts, alone, FineScroll.amounts, FineScroll.max_changes + 1)
memory(debug_buffer, alone, debug_buffer, debug_buffer_size)

// Buffers above the first MB
memory(nes_rom, alone, nes_rom, 0x10'0000)
memory(framebuffer0, alone, framebuffer0, width * height * 2)
memory(trace_record, alone, trace_step, 0x20)         // only test builds use it
memory(framebuffer1, alone, framebuffer1, width * height * 2)
memory(audiobuffer, alone, audiobuffer, two_end - audiobuffer)
memory(rgb_palette0, alone, rgb_palette0, (three_end & 0x1fff'ffff) - (rgb_palette0 & 0x1fff'ffff))
memory(palette_records, alone, palette_records, palette_buffers * 256 * 64)
memory(palette_lines, alone, palette_lines, palette_buffers * 256)
memory(palette_lut_memory, alone, palette_lut_memory, 8 * 64 * 2)
memory(split_dlist0, alone, split_dlist0, 0x1'0000)
memory(split_dlist1, alone, split_dlist1, 0x1'0000)
memory(expansion_rom, alone, expansion_rom, 0x20'0000)
if {defined LAB} {
memory(lab_block_4mb, alone, lab_block_4mb, LAB_SIZE_4MB)
memory(lab_block_8mb, alone, LAB_ADDRESS_8MB, lab_block_size)
}
