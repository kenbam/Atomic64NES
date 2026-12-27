// Starts a list when the RDP is done with everything before it. After a SYNC_FULL the BUSY flag goes off
// before the pipeline is empty, and commands that come then can hang the RDP until power off.
// The interrupt of the SYNC_FULL comes late enough, so this normally looks at the status once.
// If the RDP doesn't get ready, nothing is sent. When that happens many times in a row, the flags mean
// nothing on this machine, and the lists go out without looking at them.

constant max_refused(16)

macro wait_for_rdp(base, status, tries, not_ready) {
  la {base}, rdp_refused
  lw {tries}, 0 ({base})
  subi {tries}, max_refused
  beqz {tries},++
  lui {base}, DPC_BASE
  lli {tries}, 0x400                // well below a millisecond, interrupts are off
-
  lw {status}, DPC_STATUS ({base})
  andi {status}, RDP_PLB|RDP_CMB
  beqz {status},+
  addi {tries}, -1
  bnez {tries},-
  nop
  j {not_ready}
  nop
+
  la {tries}, rdp_refused
  sw r0, 0 ({tries})
+
}

// The first list, from VI.QueueDlist
// a0: start, a1: end
StartDlist:
  ls_gp(sd t0, exception_regs + t0*8)
  wait_for_rdp(k0, v1, t0, dlist_not_ready)
send_dlist:
  sw a0, DPC_START (k0)
  sw a1, DPC_END (k0)
  la t0, dlist_sent
  sw t0, 0 (t0)
  lli v1, 1
queue_dlist_done:
  j VI.QueueDlist.done
  ls_gp(ld t0, exception_regs + t0*8)

// Without a SYNC_FULL the pipeline stays busy for good. That can be so until the first list ends.
dlist_not_ready:
  la t0, dlist_sent
  lw t0, 0 (t0)
  beqz t0, send_dlist
  nop
  la t0, rdp_refused
  lw v1, 0 (t0)
  addi v1, 1
  sw v1, 0 (t0)
// The caller tries again
  lli t0, -1
  ls_gp(sb t0, running_dlist_idx)
  j queue_dlist_done
  lli v1, 0

// The next one, from VI.DP_Interrupt
// t2: start, t0: end
StartNextDlist:
  ls_gp(sd a0, exception_regs + a0*8)
  wait_for_rdp(t1, k0, a0, next_not_started)
  sw t2, DPC_START (t1)
  sw t0, DPC_END (t1)
dp_interrupt_done:
  j VI.DP_Interrupt.done
  ls_gp(ld a0, exception_regs + a0*8)

// This picture is lost. Its frame buffer stays active and gets the next one.
next_not_started:
  ls_gp(lbu t0, running_dlist_idx)
  sll t0, 3
  add t0, gp
  sw r0, dlists + 0 - gp_base (t0)
  la t0, rdp_refused
  lw k0, 0 (t0)
  addi k0, 1
  sw k0, 0 (t0)
  lli t0, -1
  j dp_interrupt_done
  ls_gp(sb t0, running_dlist_idx)

dlist_sent:; dw 0
rdp_refused:; dw 0       // times in a row that the RDP did not get ready
