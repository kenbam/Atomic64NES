// The RSP may have been halted between a branch and its delay slot, by whatever ran before or by the
// reset button. The next start could then still take that branch, into the middle of a new program.
// Once through a program of nothing but break, that branch is over, wherever it leads.
//
// Call with the RSP halted or about to halt. Leaves it halted with the PC at 0.
// clobbers t0-t3, all waits have a limit
scope EndRSPBranch: {
constant limit(0x1'0000)
  lui t0, SP_BASE
  la t2, limit
wait_halt:
  lw t1, SP_STATUS (t0)
  andi t1, RSP_HLT
  bnez t1, halted
  addi t2, -1
  bnez t2, wait_halt
  nop
halted:
  la t2, limit
wait_dma:
  lw t1, SP_DMA_BUSY (t0)
  beqz t1, fill_imem
  addi t2, -1
  bnez t2, wait_dma
  nop

fill_imem:
  la t1, 0xa400'1000
  lli t2, 0x1000
  lli t3, 0xd           // break
-
  sw t3, 0 (t1)
  addi t2, -4
  bnez t2,-
  addi t1, 4

  lui t1, SP_PC_BASE
  sw r0, SP_PC (t1)
  lli t2, CLR_HLT|CLR_BRK|CLR_IOB
  sw t2, SP_STATUS (t0)
// The halt from before could still show at first
  lli t2, 1000
-
  bnez t2,-
  addi t2, -1
  lli t2, SET_HLT|CLR_BRK
  sw t2, SP_STATUS (t0)
  jr ra
  sw r0, SP_PC (t1)
}
