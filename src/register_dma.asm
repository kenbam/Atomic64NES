// Sprite DMA from a page with registers instead of memory. Each of the 256 reads has the effects of
// a read by the CPU. No game needs it, so it lies away from the code that runs all the time.

// The state isn't on the stack, because a read can let other tasks run.
begin_bss()
align(4)
register_dma_ra:;      dw 0
register_dma_rw_ra:;   dw 0
register_dma_handler:; dw 0
register_dma_address:; dw 0
end_bss()

// cpu_t0: page, t1: read handler of the page
scope RegisterDMA: {
  ls_gp(sw ra, register_dma_ra)
  lw t0, cpu_rw_handler_ra (r0)  // the read handler needs it too
  ls_gp(sw t0, register_dma_rw_ra)
  ls_gp(sw t1, register_dma_handler)
  sll t0, cpu_t0, 8
  ls_gp(sw t0, register_dma_address)
-
  ls_gp(lw t0, register_dma_handler)
  ls_gp(lw cpu_t1, register_dma_address)
  jalr t0
  nop
  ls_gp(lw t0, register_dma_address)
  lbu t2, oam_addr (r0)
  andi t1, t0, 0xff
  add t2, t1
  andi t2, 0xff
  andi t1, t2, 0b11
  xori t1, 2
  bnez t1,+
  la_gp(t3, oam)
  andi cpu_t1, 0b1110'0011
+
  add t3, t2
  sb cpu_t1, 0 (t3)
  addi t0, 1
  andi t1, t0, 0xff
  bnez t1,-
  ls_gp(sw t0, register_dma_address)

  ls_gp(lw t0, register_dma_rw_ra)
  ls_gp(lw ra, register_dma_ra)
  sw t0, cpu_rw_handler_ra (r0)
  jr ra
  sb r0, are_sprites_evaled (r0)
}
