// ROMs with 8K of PRG, like Galaxian. NES 2.0 writes this size as a power of two. They get 16K here,
// with the same 8K twice.

scope SmallROM: {
constant size_power(0xf)          // in the size bits of the header: byte 4 is a power of two
constant size_8k(13 << 2)

// Returns the third digit of the mapper number in a0
CheckHeader:
  ls_gp(lbu t0, nes_header + 9)
  ls_gp(lbu t1, prgrom_page_count)
  andi t0, 0b1111
  addi t0, -size_power
  bnez t0,+
  addi t1, -size_8k
  bnez t1,+
  lli t0, 1
  ls_gp(sb t0, prgrom_page_count)
+
  ls_gp(lbu a0, nes_header + 8)
  jr ra
  andi a0, 0b1111

// a0: cart address, a1: destination, a2: size
Read:
  addi sp, 16
  sw ra, -8 (sp)
  jal PI.ReadSync
  sw a1, -16 (sp)
  ls_gp(lbu t0, nes_header + 9)
  ls_gp(lbu t1, flags7)
  andi t0, 0b1111
  addi t0, -size_power
  bnez t0, read_done
  andi t1, 0b1100
  addi t1, -0b1000
  bnez t1, read_done
// Not through the cache, because the game sees this at other addresses
  lw a1, -16 (sp)
  lui t0, 0x2000
  or a1, t0
  jal copy_8k
  addi a0, a1, 0x4000       // CHR
  jal copy_8k
  addi a0, a1, 0x2000       // PRG
read_done:
  lw ra, -8 (sp)
  jr ra
  addi sp, -16

// The 8K before a0 go to a0. a1 stays.
copy_8k:
  lli t1, 0x2000 / 8
-
  ld t0, -0x2000 (a0)
  addi t1, -1
  sd t0, 0 (a0)
  bnez t1,-
  addi a0, 8
  jr ra
  nop
}
