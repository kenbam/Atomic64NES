// CPU interface with PPU (0x2000-0x2008)

//define LOG_PPU()
//define LOG_READ_PPU()

scope ppu_read_handler: {
// cpu_t1: address
// return value in cpu_t1

if {defined LOG_READ_PPU} {
  sw ra, cpu_rw_handler_ra (r0)

  jal PrintStr0
  la_gp(a0, ppu_read_msg)

  move a0, cpu_t1
  jal PrintHex
  lli a1, 4

  lw ra, cpu_rw_handler_ra (r0)
}
  andi t0, cpu_t1, 7
  sll t0, 2
  add t0, gp
  lw t0, jump_table - gp_base (t0)
  sw ra, cpu_rw_handler_ra (r0)
  jr t0
  la_gp(ra, done_restore_ra)

jump_table:
  dw reg0, reg1, PPU.ReadStatus, reg3
  dw PPU.ReadOAM, reg5, reg6, PPU.ReadData

reg0:
reg1:
reg3:
reg5:
reg6:
  j done
  lbu cpu_t1, ppu_open_bus (r0)

done_restore_ra:
  lw ra, cpu_rw_handler_ra (r0)
done:

if {defined LOG_READ_PPU} {
  sw ra, cpu_rw_handler_ra (r0)

  jal PrintStr0
  la_gp(a0, val_msg)

  move a0, cpu_t1
  jal PrintHex
  lli a1, 2

  jal PrintStr0
  la_gp(a0, cycle_msg)

  ld a0, target_cycle (r0)
  jal PrintDec
  daddu a0, cycle_balance

  jal NewlineAndFlushDebug
  nop

  lw ra, cpu_rw_handler_ra (r0)
}

  jr ra
  nop
}

constant ppu_open_bus_fade_frames(36)  // about 600 ms

scope ppu_write_handler: {
// cpu_t0: value
// cpu_t1: address

if {defined LOG_PPU} {
  sw ra, cpu_rw_handler_ra (r0)

  jal PrintStr0
  la_gp(a0, ppu_write_msg)

  move a0, cpu_t1
  jal PrintHex
  lli a1, 4

  jal PrintStr0
  la_gp(a0, val_msg)

  move a0, cpu_t0
  jal PrintHex
  lli a1, 2

  jal PrintStr0
  la_gp(a0, cycle_msg)

  ld a0, target_cycle (r0)
  jal PrintDec
  daddu a0, cycle_balance

  jal NewlineAndFlushDebug
  nop

  lw ra, cpu_rw_handler_ra (r0)
}

  sll t1, cpu_t0, 8
  ori t1, ppu_open_bus_fade_frames
  sh t1, ppu_open_bus (r0)
  lw t1, ppu_catchup_cb (r0)
  sw ra, cpu_rw_handler_ra (r0)
-
  andi t0, cpu_t1, 7
  beqz t1,+
  sll t0, 2

// Catch up the PPU (BG fetch) before changing anything
// TODO should really push this into the PPU to check if something actually changed
// TODO this will be accounted against the CPU, see if there's a way around that
  jalr t1
  nop
  j -
  lli t1, 0
+
  add t0, gp
  lw t0, jump_table - gp_base (t0)
  jr t0
  la_gp(ra, done_restore_ra)

jump_table:
  dw WriteCtrlAfterLine, WriteMask, reg2, reg3
  dw PPU.WriteOAM, WriteScrollAfterLine, WriteAddrAfterLine, PPU.WriteData

reg1:
  lbu t0, ppu_mask (r0)
  sb cpu_t0, ppu_mask (r0)
  andi t1, cpu_t0, 0b0001'1000
  bnez t1,+
  xor t0, cpu_t0
// Without rendering the search for sprites stops
  ld t1, target_cycle (r0)
  ld t2, ppu_overflow_cycle (r0)
  dadd t1, cycle_balance
  dsub t1, t2
  bgez t1,+
  daddi t1, r0, -1
  sd t1, ppu_overflow_cycle (r0)
+
  andi t0, 0b1110'0001
  beqz t0, done_restore_ra
  nop
  j Palette.ModeChanged
  nop

reg3:
  j done
  sb cpu_t0, oam_addr (r0)

// TODO
reg2:
  j done
  nop

done_restore_ra:
  lw ra, cpu_rw_handler_ra (r0)
done:

// TODO nothing implemented yet
  jr ra
  nop
}

if {defined LOG_PPU} {
ppu_write_msg:
  db "PPU write ", 0
}
if {defined LOG_READ_PPU} {
ppu_read_msg:
  db "PPU read  ", 0
}

align(4)
