// Serial EEPROM on two lines, 24C02 with 256 bytes or X24C01 with 128 bytes
//
// The memory is at the start of the cartridge RAM, so it gets saved with it.

constant eeprom_idle(0)
constant eeprom_select(1)     // the first byte selects the chip, on the X24C01 the address
constant eeprom_address(2)
constant eeprom_write(3)
constant eeprom_read(4)

// a0: clock 0 or 1, a1: data 0 or 1. clobbers t0-t4
WriteEeprom:
  ls_gp(lbu t0, eeprom_clock)
  ls_gp(lbu t1, eeprom_data)
  ls_gp(sb a0, eeprom_clock)
  ls_gp(sb a1, eeprom_data)
  ls_gp(lbu t2, eeprom_state)
  ls_gp(lbu t3, eeprom_bits)
  beq t0, a0, eeprom_same_clock
  lli t4, eeprom_read
  beqz a0, eeprom_falling
  nop

// Rising clock: take a bit
  slti t0, t3, 8
  addi t1, t3, 1
  beqz t0, eeprom_take_answer
  ls_gp(sb t1, eeprom_bits)
  beq t2, t4, eeprom_done
  ls_gp(lbu t0, eeprom_shift)
  sll t0, 1
  or t0, a1
  jr ra
  ls_gp(sb t0, eeprom_shift)
eeprom_take_answer:
  jr ra
  ls_gp(sb a1, eeprom_answer)

// Data that changes while the clock is high is the start or the end
eeprom_same_clock:
  beqz a0, eeprom_done
  nop
  beq t1, a1, eeprom_done
  lli t0, 1
  ls_gp(sb t0, eeprom_out)
  ls_gp(sb r0, eeprom_bits)
  bnez a1,+
  lli t0, eeprom_idle
  lli t0, eeprom_select
+
  jr ra
  ls_gp(sb t0, eeprom_state)

// Falling clock: change what is on the data line
eeprom_falling:
  beqz t2, eeprom_done
  addi t0, t3, -8
  bltz t0, eeprom_next_bit
  nop
  beqz t0, eeprom_byte
  nop

// The next byte
  ls_gp(sb r0, eeprom_bits)
  beq t2, t4, eeprom_read_next
  lli t0, 1
  ls_gp(lbu t2, eeprom_next)
  ls_gp(sb t2, eeprom_state)
  bne t2, t4, eeprom_done
  ls_gp(sb t0, eeprom_out)
eeprom_load:
  ls_gp(lbu t0, eeprom_place)
  la t1, nes_extra_ram
  addu t1, t0
  lbu t0, 0 (t1)
  ls_gp(sb t0, eeprom_shift)
  srl t0, 7
  jr ra
  ls_gp(sb t0, eeprom_out)

eeprom_read_next:
  ls_gp(lbu t0, eeprom_answer)
  bnez t0, eeprom_stop
  ls_gp(lbu t0, eeprom_place)
  addi t0, 1
  ls_gp(lbu t1, eeprom_mask)
  and t0, t1
  j eeprom_load
  ls_gp(sb t0, eeprom_place)

eeprom_next_bit:
  bne t2, t4, eeprom_done
  ls_gp(lbu t0, eeprom_shift)
  sllv t0, t3
  srl t0, 7
  andi t0, 1
  jr ra
  ls_gp(sb t0, eeprom_out)

// 8 bits are complete, answer with 0
eeprom_byte:
  beq t2, t4, eeprom_release
  lli t0, 1
  ls_gp(sb r0, eeprom_out)
  ls_gp(lbu t0, eeprom_shift)
  lli t1, eeprom_select
  beq t2, t1, eeprom_selected
  lli t1, eeprom_address
  bne t2, t1,+
  ls_gp(lbu t3, eeprom_place)
  ls_gp(lbu t1, eeprom_mask)
  and t0, t1
  ls_gp(sb t0, eeprom_place)
  lli t0, eeprom_write
  jr ra
  ls_gp(sb t0, eeprom_next)
+
// Write a byte. The address goes round within a small page.
  la t1, nes_extra_ram
  addu t1, t3
  sb t0, 0 (t1)
  ls_gp(lbu t1, eeprom_page)
  addi t0, t3, 1
  and t0, t1
  nor t1, r0
  and t3, t1
  or t0, t3
  jr ra
  ls_gp(sb t0, eeprom_place)

eeprom_selected:
  andi t1, t0, 1
  lli t2, eeprom_read
  bnez t1,+
  ls_gp(lbu t3, eeprom_mask)
  lli t2, eeprom_address
+
  andi t1, t3, 0x80
  bnez t1, eeprom_24c02
  srl t1, t0, 1
// X24C01
  ls_gp(sb t1, eeprom_place)
  lli t1, eeprom_address
  bne t2, t1,+
  nop
  lli t2, eeprom_write
+
  jr ra
  ls_gp(sb t2, eeprom_next)

eeprom_24c02:
  andi t1, t0, 0xf0
  lli t3, 0xa0
  bne t1, t3, eeprom_stop
  nop
  jr ra
  ls_gp(sb t2, eeprom_next)

eeprom_stop:
  ls_gp(sb r0, eeprom_state)
  lli t0, 1
eeprom_release:
  ls_gp(sb t0, eeprom_out)
eeprom_done:
  jr ra
  nop
