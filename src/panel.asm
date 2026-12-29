// The panel of Atomic64Menu, which opens in the running game when R, Z and Start are held.
//
// The menu puts it into the cartridge and leaves a mark. For N64 games the menu changes the boot code,
// which it can't do here. The addresses are those of src/suspend/resident/layout.h in Atomic64Menu.

constant panel_mark_cart_addr(0xb3f0'7008)
constant panel_mark(0x5041'4e4c)
constant panel_kept(0xffff'ffff)        // words that stay as they are

scope Panel: {
macro panel_copy(evaluate from, evaluate to, evaluate size) {
  la a0, {from}
  la a1, {to}
  jal copy
  lli a2, {size}
}

// Clobbers a0-a2, t0-t3. No cartridge transfer may be running.
Install:
  la t0, panel_mark_cart_addr
  lw t0, 0 (t0)
  la t1, panel_mark
  beq t0, t1,+
  nop
  jr ra
  nop
+
  addi sp, 8
  sw ra, -8 (sp)
  mfc0 t3, Status
  mtc0 r0, Status
  nop
  nop
  nop

  panel_copy(0xb3f0'0390, 0x8000'0090, 0x70)
  panel_copy(0xb3f0'0400, 0x8000'0190, 0x170)
  panel_copy(0xb3f0'0300, 0x8000'0360, 0x90)

// Its exception handler comes first, and goes on at the moved vector
  panel_copy(0xa000'0180, 0x8000'0120, 8)
  la t0, 0xa000'0180
  la t1, 0x0800'0000 | ((0x8000'01a8 & 0x0fff'ffff) >> 2)
  sw t1, 0 (t0)
  la t0, 0x8000'0180
  cache data_hit_invalidate, 0 (t0)
  cache inst_hit_invalidate, 0 (t0)

  mtc0 t3, Status
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

// a2 bytes from a0 (uncached) to a1
copy:
  lui t2, 0x2000
  lw t0, 0 (a0)
  addi a0, 4
  addi a2, -4
  la t1, panel_kept
  beq t0, t1,+
  cache data_hit_write_back_invalidate, 0 (a1)
  addu t2, a1
  sw t0, 0 (t2)
+
  cache inst_hit_invalidate, 0 (a1)
  bnez a2, copy
  addi a1, 4
  jr ra
  nop
}
