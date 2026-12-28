// Screen for a build that looks for a hang
DiagScreen:
  la t0, diag_saved
  lw t1, 4 (t0)
  la t2, DiagButtons
  subu t1, t2
  sltiu t1, t1, 8
  bnez t1,+
  nop
  jal PrintStr0
  la_gp(a0, hang_msg)
+
// The name of the wait loop
  la t0, diag_saved
  lw t1, 4 (t0)
  la t0, diag_places
-
  lw t2, 0 (t0)
  lw t3, 4 (t0)
  sltu t4, t1, t2
  bnez t4, diag_next
  sltu t4, t1, t3
  bnez t4,+
diag_next:
  lw a0, 8 (t0)
  j -
  addi t0, 12
+
  jal PrintStr0
  lw a0, 8 (t0)

// Stop the RSP, then its PC is right, and let it write its registers to the end of its data memory
  lui t0, SP_BASE
  lui t1, SP_PC_BASE
  la t2, diag_saved
  lw t3, SP_STATUS (t0)
  sw t3, 12 (t2)
  lw t3, SP_PC (t1)
  sw t3, 16 (t2)
  lli t3, SET_HLT|CLR_IOB
  sw t3, SP_STATUS (t0)
  la t4, 100000
-
  lw t3, SP_STATUS (t0)
  andi t3, RSP_HLT
  bnez t3,+
  addi t4, -1
  bnez t4,-
  nop
+
  lw t3, SP_PC (t1)
  sw t3, 20 (t2)
// Is its program still the same?
  la t3, 0xa400'1000
  la a1, Ucode|0xa000'0000
  lli t4, 0
  lli a3, 0xe90
-
  add a2, t3, t4
  lw a2, 0 (a2)
  add v1, a1, t4
  lw v1, 0 (v1)
  bne a2, v1,+
  addi t4, 4
  bne t4, a3,-
  nop
+
  sw t4, 24 (t2)
// Its data as it was
  la t4, 0xa400'0000 + dmem_bss
  lli a1, 0xc0
  addi a2, t2, 32
-
  lw a3, 0 (t4)
  sw a3, 0 (a2)
  addi t4, 4
  addi a1, -4
  bnez a1,-
  addi a2, 4
// sw of each register, then break
  la t4, 0xac00'0f80
  la a1, 0x0001'0004
  lli a2, 32
-
  sw t4, 0 (t3)
  add t4, a1
  addi a2, -1
  bnez a2,-
  addi t3, 4
  lli t4, 0xd
  sw t4, 0 (t3)
  sw r0, 4 (t3)
  sw r0, 8 (t3)
  sw r0, SP_PC (t1)
  lli t3, CLR_HLT|CLR_BRK|CLR_IOB
  sw t3, SP_STATUS (t0)
  la t4, 100000
-
  addi t4, -1
  bnez t4,-
  nop

  lui t0, MI_BASE
  lw t1, MI_INTR_MASK (t0)
  la t2, diag_mask
  sw t1, 0 (t2)
  la t0, diag_saved
  lw t1, 32 + dmem_alist_read - dmem_bss (t0)
  sltiu t3, t1, num_alists
  bnez t3,+
  sll t1, alist_entry_size_shift
  lli t1, 0
+
  la t3, alist_buffer & 0x7f'ffff
  add t1, t3
  lui t3, 0xa000
  or t3, t1
  lw t3, 0 (t3)
  la t2, diag_ram
  sw t3, 0 (t2)
  lui t3, 0x8000
  or t3, t1
  lw t3, 0 (t3)
  sw t3, 4 (t2)

// Text with a 1 in place of each number
  la s8, diag_text
  la v1, diag_values
diag_loop:
  lbu t0, 0 (s8)
  beqz t0, diag_done
  addi s8, 1
  lli t1, 1
  bne t0, t1, diag_char
  lw t2, 0 (v1)
  addi v1, 4
  lw a0, 0 (t2)
  jal PrintHex
  lli a1, 8
  j diag_loop
  nop
diag_char:
  ls_gp(lw t1, debug_buffer_cursor)
  sb t0, 0 (t1)
  addi t1, 1
  j diag_loop
  ls_gp(sw t1, debug_buffer_cursor)
diag_done:
  j exception_show
  nop
begin_bss()
align(4)
diag_saved:; fill 32+0xc0
diag_ram:; dw 0,0    // first word of the next sound entry, in RDRAM and as the CPU sees it
diag_mask:; dw 0
end_bss()
macro diag_place(from, to, name) {
  dw {from}, {to}, {name}
}
diag_places:
  diag_place(DiagButtons, DiagButtons + 8, diag_n0)
  diag_place(FinishFrame, FinishFrame_End, diag_n1)
  diag_place(VI.WaitForDlist, VI.QueueDlist, diag_n2)
  diag_place(VI.GetFramebuffer, VI.StopDP, diag_n3)
  diag_place(RSP.Init, RSP.RunPriority, diag_n4)
  diag_place(PI.ReadSyncInvalidateIDCache, PI.SetSRAMTiming, diag_n5)
  diag_place(AI.Init, AI.PlayBufferFromSP, diag_n6)
  diag_place(0x8007'0000, 0x8008'0000, diag_n7)
  diag_place(0, 0xffff'ffff, diag_n8)
diag_values:
  dw diag_saved + 4, diag_saved, frames_finished, diag_saved + 12
  dw diag_saved + 20, diag_saved + 24, diag_saved + 32 + dmem_alist_seq - dmem_bss, diag_saved + 32 + dmem_guard_late - dmem_bss, diag_saved + 32 + dmem_guard_again - dmem_bss
  dw diag_saved + 32 + dmem_guard_lost - dmem_bss, diag_saved + 32 + dmem_guard_zero - dmem_bss, diag_saved + 32 + dmem_guard_most - dmem_bss, diag_saved + 32 + dmem_guard_word - dmem_bss
  dw diag_saved + 32 + dmem_conv_buf_read - dmem_bss, diag_saved + 32 + dmem_conv_buf_write - dmem_bss, diag_saved + 32 + dmem_alist_read - dmem_bss, diag_saved + 32 + dmem_alist_write - dmem_bss
  dw diag_saved + 32 + dmem_alist_entry - dmem_bss, diag_ram, diag_ram + 4
  dw trace_late, trace_dmem, 0xa440'0000, 0xa460'0010, 0xa430'0008, diag_mask, 0xa410'000c, 0xa450'000c
  dw 0xa400'0f80 + 8, 0xa400'0f80 + 12, 0xa400'0f80 + 16, 0xa400'0f80 + 20
  dw 0xa400'0f80 + 80, 0xa400'0f80 + 84
diag_n0:; db "COUNTERS, NO HANG",0
diag_n1:; db "\nWAIT 1: QUEUE A LIST",0
diag_n2:; db "\nWAIT 2: OLD LIST DONE",0
diag_n3:; db "\nWAIT 3: FRAMEBUFFER",0
diag_n4:; db "\nWAIT 4: RSP START",0
diag_n5:; db "\nWAIT 5: CARTRIDGE DMA",0
diag_n6:; db "\nWAIT 6: AUDIO START",0
diag_n7:; db "\nWAIT 7: SAVE CODE",0
diag_n8:; db "\nWAIT 8: OTHER",0
diag_text:
  db "\nAT ",1," C ",1,"\nPIC ",1," SP ",1,"\nPC ",1," SAME ",1
  db "\nENTRIES ",1,"\n      LATE ",1,"\n     AGAIN ",1,"\n      LOST ",1,"\n      ZERO ",1,"\n     TRIES ",1,"\n      WORD ",1
  db "\nCONV ",1," ",1,"\nAL ",1," ",1,"\nENTRY ",1,"\nRAM ",1," ",1
  db "\nLATE ",1," DMEM ",1,"\nVI ",1," PI ",1,"\nMI ",1," ",1
  db "\nDP ",1," AI ",1,"\n",1,1,1,"\n",1,1,1,0
align(4)

// L, R and Z: wait here until the check for a hang shows the page
DiagButtons:
  j DiagButtons
  nop
