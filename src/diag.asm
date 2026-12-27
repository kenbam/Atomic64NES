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
diag_saved:; fill 12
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
  dw diag_saved + 4, diag_saved + 8, diag_saved, frames_finished
  dw 0xa410'000c, 0xa410'0008, 0xa410'0000, 0xa410'0004
  dw 0xa430'0008, 0xa430'000c, 0xa404'0010, 0xa408'0000
  dw 0xa408'0000, 0xa408'0000, 0xa404'0018, 0xa404'0014
  dw 0xa400'0000 + dmem_conv_buf_read, 0xa400'0000 + dmem_conv_buf_write
  dw 0xa400'0000 + (dmem_running_task & 0xffc), 0xa400'0000 + dmem_completion_vector
  dw 0xa400'0000 + (dmem_task_ras & 0xffc), 0xa400'0000 + dmem_alist_read, 0xa400'0000 + dmem_alist_write
  dw 0xa400'0000 + dmem_abuf_read, 0xa400'0000 + dmem_abuf_write, 0xa450'0004
  dw 0xa460'0010, 0xa450'000c, 0xa440'0010, 0xa480'0018
  dw running_dlist_idx & 0xffff'fffc, dlists, dlists + 8, dlists + 16
  dw active_framebuffer, finished_framebuffer, dlist_sent, rdp_refused
diag_n1:; db "\nWAIT 1: QUEUE A LIST",0
diag_n2:; db "\nWAIT 2: OLD LIST DONE",0
diag_n3:; db "\nWAIT 3: FRAMEBUFFER",0
diag_n4:; db "\nWAIT 4: RSP START",0
diag_n5:; db "\nWAIT 5: CARTRIDGE DMA",0
diag_n6:; db "\nWAIT 6: AUDIO START",0
diag_n7:; db "\nWAIT 7: SAVE CODE",0
diag_n8:; db "\nWAIT 8: OTHER",0
diag_text:
  db "\nAT ",1," RA ",1,"\nCOUNT ",1," PIC ",1
  db "\nDP ",1," ",1,"\n   ",1," ",1,"\nMI ",1," ",1,"\nSP ",1," ",1
  db "\nPC ",1," ",1,"\nDMA ",1," ",1,"\nCONV ",1," ",1,"\nTASK ",1," ",1,"\nRAS ",1
  db "\nAL ",1," ",1,"\nAB ",1," ",1," ",1
  db "\nPI ",1," AI ",1,"\nVI ",1," SI ",1
  db "\nRUN ",1,"\nL ",1," ",1," ",1,"\nFB ",1," ",1,"\nSENT ",1," REF ",1,0
align(4)
