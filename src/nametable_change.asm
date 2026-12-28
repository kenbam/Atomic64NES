// Another nametable while the background is being fetched. The PPU reads the number of a tile first,
// so a tile that has begun keeps the old nametable. If the same write changes a tile bank,
// the bank has to be set before.
// In: t0-t3: the four entries of ppu_map. t8, t9 and s8 get lost.
MirroringInLine:
  lw at, ppu_map + 8*4 (r0)
  bne at, t0,+
  lw at, ppu_map + 9*4 (r0)
  bne at, t1,+
  lw at, ppu_map + 10*4 (r0)
  bne at, t2,+
  lw at, ppu_map + 11*4 (r0)
  bne at, t3,+
  nop
  jr ra
  nop
+
  addi sp, 48
  sw ra, -48 (sp)
  sw t0, -44 (sp)
  sw t1, -40 (sp)
  sw t2, -36 (sp)
  sw t3, -32 (sp)
  sw a0, -28 (sp)
  sw a1, -24 (sp)
  sw a2, -20 (sp)
  sw a3, -16 (sp)
  sw v1, -12 (sp)
  lw t0, ppu_catchup_cb (r0)
  jalr t0
  sd t4, -8 (sp)
  lw ra, -48 (sp)
  lw t0, -44 (sp)
  lw t1, -40 (sp)
  lw t2, -36 (sp)
  lw t3, -32 (sp)
  lw a0, -28 (sp)
  lw a1, -24 (sp)
  lw a2, -20 (sp)
  lw a3, -16 (sp)
  lw v1, -12 (sp)
  ld t4, -8 (sp)
  j set_mirroring
  addi sp, -48
