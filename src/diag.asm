// Screen for a build that looks for a hang
DiagScreen:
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
  lli a1, 0xa0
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
diag_saved:; fill 32+0xa0
end_bss()
macro diag_place(from, to, name) {
  dw {from}, {to}, {name}
}
diag_places:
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
  dw 0xa404'0010, diag_saved + 16, diag_saved + 20, diag_saved + 24
  dw diag_saved + 32 + dmem_conv_buf_read - dmem_bss, diag_saved + 32 + dmem_conv_buf_write - dmem_bss, diag_saved + 32 + dmem_running_task - dmem_bss, diag_saved + 32 + dmem_completion_vector - dmem_bss
  dw diag_saved + 32 + dmem_task_ras - dmem_bss, diag_saved + 32 + dmem_alist_read - dmem_bss, diag_saved + 32 + dmem_alist_write - dmem_bss, diag_saved + 32 + dmem_alist_entry - dmem_bss
  dw diag_saved + 32 + dmem_abuf_read - dmem_bss, diag_saved + 32 + dmem_abuf_write - dmem_bss, diag_saved + 32 + dmem_abuf_pos - dmem_bss, (alist_buffer&0x1fff'ffff)|0xa000'0000
  dw (alist_buffer&0x1fff'ffff)|0x8000'0000, 0xa410'000c, 0xa450'000c, 0xa400'0f80 + 4
  dw 0xa400'0f80 + 8, 0xa400'0f80 + 12, 0xa400'0f80 + 16, 0xa400'0f80 + 20
  dw 0xa400'0f80 + 24, 0xa400'0f80 + 28, 0xa400'0f80 + 32, 0xa400'0f80 + 36
  dw 0xa400'0f80 + 40, 0xa400'0f80 + 44, 0xa400'0f80 + 48, 0xa400'0f80 + 52
  dw 0xa400'0f80 + 56, 0xa400'0f80 + 60, 0xa400'0f80 + 64, 0xa400'0f80 + 68
  dw 0xa400'0f80 + 72, 0xa400'0f80 + 76, 0xa400'0f80 + 80, 0xa400'0f80 + 84
  dw 0xa400'0f80 + 88, 0xa400'0f80 + 92, 0xa400'0f80 + 96, 0xa400'0f80 + 100
  dw 0xa400'0f80 + 104, 0xa400'0f80 + 108, 0xa400'0f80 + 112, 0xa400'0f80 + 116
  dw 0xa400'0f80 + 120, 0xa400'0f80 + 124
diag_n1:; db "\nWAIT 1: QUEUE A LIST",0
diag_n2:; db "\nWAIT 2: OLD LIST DONE",0
diag_n3:; db "\nWAIT 3: FRAMEBUFFER",0
diag_n4:; db "\nWAIT 4: RSP START",0
diag_n5:; db "\nWAIT 5: CARTRIDGE DMA",0
diag_n6:; db "\nWAIT 6: AUDIO START",0
diag_n7:; db "\nWAIT 7: SAVE CODE",0
diag_n8:; db "\nWAIT 8: OTHER",0
diag_text:
  db "\nAT ",1," C ",1,"\nPIC ",1," SP ",1,"\nNOW ",1," PC ",1,"\nPC2 ",1," SAME ",1
  db "\nCONV ",1," ",1,"\nTASK ",1," ",1,"\nRAS ",1,"\nAL ",1," ",1,"\nENTRY ",1,"\nAB ",1," ",1,"\nPOS ",1
  db "\nRAM ",1," ",1,"\nDP ",1," AI ",1
  db "\n",1,1,1,"\n",1,1,1,"\n",1,1,1,"\n",1,1,1,"\n",1,1,1,"\n",1,1,1,"\n",1,1,1,"\n",1,1,1,"\n",1,1,1,"\n",1,1,1,"\n",1,0
align(4)
