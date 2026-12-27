arch n64.cpu
endian msb

include "lib/mips.inc"
include "lib/n64.inc"
include "regs.inc"
include "loader_mem.inc"

// Pad for checksum
fill 0x10'1000
origin 0
N64_HEADER(NTSC_LOADER, "Neon64 2.0-WIP")
insert "lib/N64_BOOTCODE.BIN"

base NTSC_LOADER
  jal CommonInit
  nop
// Tail call
  j StartNTSC
  nop

fill PAL_LOADER - pc()
  jal CommonInit
  nop
// Tail call
  j StartPAL
  nop

CommonInit:
// PIF mumbo jumbo (disarm watchdog?)
// TODO is this supposed to be waiting for something first?
  lui a0, PIF_BASE
  lli t0, 8
  sw t0, PIF_RAM+$3C(a0)

  mtc0 r0, Status

if {defined TEST_AT} {
// The test program runs first. It comes back here with this mark.
  lui t0, 0xa000
  lw t1, 0x35c (t0)
  sw r0, 0x35c (t0)
  la t2, 0x4e45'5354
  beq t1, t2, tests_done
  nop
  lui t0, PI_BASE
-
  lw t1, PI_STATUS (t0)
  andi t1, 3
  bnez t1,-
  nop
  la t1, 0x30'0000
  sw t1, PI_DRAM_ADDR (t0)
  la t1, 0x1000'0000 + {TEST_AT}
  sw t1, PI_CART_ADDR (t0)
  lli t1, 0xffff
  sw t1, PI_WR_LEN (t0)
-
  lw t1, PI_STATUS (t0)
  andi t1, 3
  bnez t1,-
  nop
  la t0, 0x8000'0000
  lli t1, 0x4000
-
  cache 0, 0 (t0)
  addi t1, -32
  bgtz t1,-
  addi t0, 32
  la t0, 0x8000'0000
  lli t1, 0x2000
-
  cache 1, 0 (t0)
  addi t1, -16
  bgtz t1,-
  addi t0, 16
  la t0, 0x8030'0000
  jr t0
  nop
tests_done:
}
// The boot code or the menu may leave anything behind. All interrupts off, RSP and sound stopped.
  lui t0, MI_BASE
  lli t1, MI_MASK_CLR_SP|MI_MASK_CLR_SI|MI_MASK_CLR_AI|MI_MASK_CLR_VI|MI_MASK_CLR_PI|MI_MASK_CLR_DP
  sw t1, MI_INTR_MASK (t0)

  lui t0, SP_BASE
  la t1, 0x00aa'aaae                // halt, clear everything else
  sw t1, SP_STATUS (t0)
-
  lw t1, SP_STATUS (t0)
  andi t1, 1
  beqz t1,-
  nop
-
  lw t1, SP_DMA_BUSY (t0)
  bnez t1,-
  nop
  sw r0, SP_SEMAPHORE (t0)
  lui t1, SP_PC_BASE
  sw r0, SP_PC (t1)

  lui t0, DPC_BASE
  lli t1, 0x3d5                     // no XBUS, freeze or flush, counters at 0
  sw t1, DPC_STATUS (t0)

  lui t0, AI_BASE
  sw r0, AI_CONTROL (t0)
  sw r0, AI_LEN (t0)
  sw r0, AI_STATUS (t0)

  lui t0, MI_BASE
  lli t1, 0x800                     // clear the DP interrupt
  sw t1, 0 (t0)
  lui t0, 0xa480
  sw r0, 0x18 (t0)                  // SI interrupt
  lui t0, PI_BASE
  lli t1, 2
  sw t1, PI_STATUS (t0)
  lui t0, 0xa440
  sw r0, 0x10 (t0)                  // VI interrupt

// Memory behind the first MB, which the boot code has loaded
  la t0, 0xa010'0400
  la t1, 0xa040'0000
-
  sd r0, 0 (t0)
  addi t0, 8
  bne t0, t1,-
  nop


  jr ra
  nop

macro start_vector(model) {
Start{model}:
  la a0, rom_cart_addr + {model}_ROM_OFFSET
  la a1, RESIDENT_BASE
  la a2, {model}_length
  jal PI.ReadSyncInvalidateIDCache
  nop

  jr a1
  nop
}

start_vector(NTSC)
start_vector(PAL)

include "pi_basics.asm"

origin NTSC_ROM_OFFSET
base 0
insert "{NTSC_BIN}"
align_icache()
constant NTSC_length(pc())

origin PAL_ROM_OFFSET
base 0
insert "{PAL_BIN}"
align_icache()
constant PAL_length(pc())
