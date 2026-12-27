// Variables and macros of the boards that share code

begin_bss()
align(8)
banks_vaddr:;       dw 0
line_handler:;      dw 0      // for the PPU overlay `lines`
mapper_number:;     dh 0
cycle_irq_latch:;   dh 0
cycle_irq_count:;   dh 0
banks_tlb_index:;   db 0
vrc_irq_latch:;     db 0
vrc_irq_control:;   db 0
mmc3_ram_mask:;     db 0      // CHR bank numbers that are in RAM: number & mask == value
mmc3_ram_value:;    db 0
align(8)
board_regs:;        fill 32   // zero at the start of a game
constant eeprom_clock(board_regs + 20)
constant eeprom_data(board_regs + 21)
constant eeprom_state(board_regs + 22)
constant eeprom_bits(board_regs + 23)
constant eeprom_shift(board_regs + 24)
constant eeprom_answer(board_regs + 25)
constant eeprom_out(board_regs + 26)
constant eeprom_next(board_regs + 27)
constant eeprom_place(board_regs + 28)
constant eeprom_mask(board_regs + 29)
constant eeprom_page(board_regs + 30)
end_bss()

// Jumps to entry {index} of a table of handlers
macro jump_table(evaluate index, evaluate tmp, label) {
  sll {tmp}, {index}, 2
  addu {tmp}, gp
  lw {tmp}, {label} - gp_base ({tmp})
  jr {tmp}
  nop
}
