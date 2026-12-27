// Save data
//
// The save is written twice. The second copy is complete before the first one is touched and is only
// used when writing the first one was interrupted. Earlier versions know only the first one. If they
// save in between, the first copy has neither the hash from before nor the one of the second copy, and
// it is taken.
// Flashcarts write a save to the SD card about a second after the last change. A pause between the
// steps makes sure that switching off can damage only one of the copies there.

constant sram_save_cart_addr(sram_cart_addr + 0x8000 + 0x8000)
constant sram_save_header_size(8)
constant sram_save_footer_size(8)
constant sram_save_header_cart_addr(sram_save_cart_addr)
constant sram_save_data_cart_addr(sram_save_cart_addr + sram_save_header_size)
constant sram_save_footer_cart_addr(sram_save_data_cart_addr + nes_extra_ram_size)

constant second_save_cart_addr(sram_save_cart_addr + 0x4000)
constant second_save_state_cart_addr(second_save_cart_addr + nes_extra_ram_size)
constant second_save_state_size(24)
constant second_save_in_use(0x4e36'3453)  // the first copy may be incomplete

constant save_step_pause(180)  // frames

begin_bss()
align_dcache()
second_save_hash:;  dd 0
second_save_state:; dd 0
first_save_hash:;   dd 0  // what the first copy had before
align_dcache()
save_next_step:; dw 0   // what to do when save_step_wait frames have passed
save_show:;   db 0  // the player asked for this save
save_busy:;   db 0
save_again:;  db 0  // asked for while the last one was running
save_failed:; db 0
save_recovered:; db 0  // the second copy was loaded and the first one is not good
save_step_wait:; db 0
save_first_good:; db 0
align(4)
end_bss()

// Hash of {dwords} * 8 bytes at a0. Returns it in v1 and the end in a0.
// clobbers t0-t4, a1
macro save_hash(evaluate bytes) {
  lli a1, {bytes} / 32
  save_hash_blocks()
}

// The same of a1 * 32 bytes
macro save_hash_blocks() {
  daddu v1, r0, r0
  daddu t4, r0, r0
save_hash_loop{#}:
  ld t0, 0 (a0)
  ld t1, 8 (a0)
  ld t2, 16 (a0)
  ld t3, 24 (a0)
  daddu v1, t0
  daddu t4, v1
  daddu v1, t1
  daddu t4, v1
  daddu v1, t2
  daddu t4, v1
  daddu v1, t3
  daddu t4, v1
  addi a1, -1
  bnez a1, save_hash_loop{#}
  addi a0, 32
  dsll t0, t4, 23
  xor v1, t0
  dsrl32 t0, t4, 41 - 32
  xor v1, t0
}

// This header/footer format follows Visor's "Neon64 with Savestates" 0.3c,
// though savestates themselves are not yet supported.
align_dcache()
sram_save_header:
  dw 0x79783B4A, 0x985626E0
sram_save_footer:
  dw 0x0BDFD303, 0x4579BC39
align_dcache()

constant autosave_block(256)
constant autosave_blocks(nes_extra_ram_size / autosave_block)
constant autosave_restless(60)  // passes, 32 seconds
constant autosave_pause(300)    // frames between two saves

begin_bss()
align(8)
autosave_wait:;  dh 0
autosave_next:;  db 0
autosave_want:;  db 0
align(4)
end_bss()

// Out of reach of gp, because the room there is short
constant autosave_seen(0x8007'f000)                                // hash of each block in the last pass
constant autosave_saved(autosave_seen + autosave_blocks * 8)       // and in the save
constant autosave_changes(autosave_saved + autosave_blocks * 8)    // passes in which it changed without a rest
