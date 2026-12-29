// Mapper 19: Namco 129/163

constant namco163_prgrom_page_shift(13) // 8K
constant namco163_chrrom_page_shift(10) // 1K

scope Mapper19: {
Init:
  addi sp, 8
  sw ra, -8 (sp)

// Init TLB
// These 4 8K pages should be adjacent in virtual address and TLB index space,
// so only the first address and index is stored.

// 8K page for 0x8000-0xa000
  jal TLB.AllocateVaddr
  lli a0, 0x2000
  ls_gp(sw a0, namco163_prgrom_vaddr)
  ls_gp(sb a1, namco163_prgrom_tlb_index)

// 8K page for 0xa000-0xc000
  jal TLB.AllocateVaddr
  lli a0, 0x2000

// 8K page for 0xc000-0xe000
  jal TLB.AllocateVaddr
  lli a0, 0x2000

// 8K page for 0xe000-0x1'0000
  jal TLB.AllocateVaddr
  lli a0, 0x2000

// Map PRG
  ls_gp(lw t0, namco163_prgrom_vaddr)
  la_gp(t1, WriteCHRSelect) // Some of these will be overwritten below
  addi t0, -0x8000
  lli t2, 0
  lli t3, 0x80
-
  sw t0, cpu_read_map + 0x80 * 4 (t2)
  sw t1, cpu_write_map + 0x80 * 4 (t2)
  addi t3, -1
  bnez t3,-
  addi t2, 4

// Map other registers
  la_gp(t0, WriteIRQLow)
  la_gp(t1, WriteIRQHigh)
  la_gp(t2, WritePRG1)
  la_gp(t3, WritePRG2)
  la_gp(t4, WritePRG3)
  la_gp(a1, WriteSoundAddress)
  la v1, SoundN163.WriteData
  la a3, SoundN163.ReadData
  la_gp(a2, WriteNTSelect)
  lli a0, (8-1) * 4
-
  sw v1, cpu_write_map + 0x48 * 4 (a0)
  sw a3, cpu_read_map + 0x48 * 4 (a0)
  sw t0, cpu_write_map + 0x50 * 4 (a0)
  sw t1, cpu_write_map + 0x58 * 4 (a0)
  sw a2, cpu_write_map + 0xc0 * 4 (a0)
  sw a2, cpu_write_map + 0xc8 * 4 (a0)
  sw a2, cpu_write_map + 0xd0 * 4 (a0)
  sw a2, cpu_write_map + 0xd8 * 4 (a0)
  sw t2, cpu_write_map + 0xe0 * 4 (a0)
  sw t3, cpu_write_map + 0xe8 * 4 (a0)
  sw t4, cpu_write_map + 0xf0 * 4 (a0)
  sw a1, cpu_write_map + 0xf8 * 4 (a0)
  bnez a0,-
  addi a0, -4

  la_gp(t0, ReadIRQLow)
  la_gp(t1, ReadIRQHigh)
  lli a0, (8-1) * 4
-
  sw t0, cpu_read_map + 0x50 * 4 (a0)
  sw t1, cpu_read_map + 0x58 * 4 (a0)
  bnez a0,-
  addi a0, -4

  ls_gp(sh r0, namco163_irq_count)
  ls_gp(sb r0, namco163_e800)
  la_gp(t0, namco163_chr_banks)
  lli t1, 7
-
  add t2, t0, t1
  sb t1, 0 (t2)
  bnez t1,-
  addi t1, -1
  load_overlay_from_rom(extra_sound, n163)
  jal SoundN163.InitSound
  ls_gp(sb r0, namco163_sound_address)

// Map the fixed bank
  ls_gp(lbu a1, prgrom_page_count)
  sll a1, prgrom_page_shift - namco163_prgrom_page_shift // 16K pages to 8K pages
  subi a1, 1
  jal SetPRGBank
  lli a0, 3

  lw ra, -8 (sp)
  jr ra
  addi sp, -8

// The counter goes up by one per CPU cycle while bit 15 is set, stops at $7FFF and raises an interrupt there.
// Out: v1: all 16 bits as they are now. clobbers t0, t1
CurrentCount:
  ls_gp(lhu v1, namco163_irq_count)
  andi t0, v1, 0x8000
  beqz t0, count_done
  ld t0, task_times + mapper_irq_task * 8 (r0)
  bltz t0, count_done
  ori v1, 0x7fff            // arrived
  ld t1, target_cycle (r0)
  daddu t1, cycle_balance
  dsubu t0, t1
  lli t1, cpu_div
  ddivu t0, t1
  mflo t0
  subu v1, t0
count_done:
  jr ra
  nop

ReadIRQLow:
  addi sp, 8
  sw ra, -8 (sp)
  jal CurrentCount
  nop
  lw ra, -8 (sp)
  addi sp, -8
  jr ra
  andi cpu_t1, v1, 0xff

ReadIRQHigh:
  addi sp, 8
  sw ra, -8 (sp)
  jal CurrentCount
  nop
  lw ra, -8 (sp)
  addi sp, -8
  jr ra
  srl cpu_t1, v1, 8

WriteIRQLow:
  addi sp, 8
  sw ra, -8 (sp)
  jal CurrentCount
  nop
  andi v1, 0xff00
  j SetCount
  or v1, cpu_t0

WriteIRQHigh:
  addi sp, 8
  sw ra, -8 (sp)
  jal CurrentCount
  nop
  andi v1, 0xff
  sll t0, cpu_t0, 8
  or v1, t0

SetCount:
  lw ra, -8 (sp)
  addi sp, -8
  ls_gp(sh v1, namco163_irq_count)
// ack interrupt
  irq_clear(intMapper, t0, t1)

  andi t0, v1, 0x8000
  beqz t0, stop_count
  andi a0, v1, 0x7fff
  xori a0, 0x7fff           // cycles left
  beqz a0, stop_count
  nop
  cpu_mul(a0, t0)

  la_gp(a1, IRQCallback)
  j Scheduler.ScheduleTaskFromNow // tail call
  lli a2, mapper_irq_task

stop_count:
  daddi t0, r0, -1 // never
  jr ra
  sd t0, task_times + mapper_irq_task * 8 (r0)

IRQCallback:
  irq_raise(intMapper, t0, t1)
  j Scheduler.FinishTask
  nop

WritePRG1:
// cpu_t0: value
// cpu_t1: address
  addi sp, 8
  sw ra, -8 (sp)
  jal SoundN163.WriteSwitch
  nop
  lw ra, -8 (sp)
  addi sp, -8
  andi a1, cpu_t0, 0b11'1111
  j SetPRGBank // tail call
  lli a0, 0

WritePRG2:
  catch_up()
  ls_gp(lbu t0, namco163_e800)
  ls_gp(sb cpu_t0, namco163_e800)
  xor t0, cpu_t0
  andi t0, 0b1100'0000
  beqz t0, chr_unchanged
  nop
// One of the pattern tables now has nametable RAM where it had ROM, or the other way round
  addi sp, 8
  sw ra, -8 (sp)
  lli a1, 7
-
  la_gp(t0, namco163_chr_banks)
  add t0, a1
  lbu a0, 0 (t0)
  jal MapCHR
  move t1, a1
  bnez a1,-
  addi a1, -1
  lw ra, -8 (sp)
  addi sp, -8
chr_unchanged:
  andi a1, cpu_t0, 0b11'1111
  j SetPRGBank
  lli a0, 1

WritePRG3:
  andi a1, cpu_t0, 0b11'1111
  lli a0, 2

// fallthrough

SetPRGBank:
// a0: page index
// a1: bank index to load
  ls_gp(lbu t3, namco163_prgrom_tlb_index)
  ls_gp(lwu t1, prgrom_mask)
  add t3, a0
  ls_gp(lw t0, namco163_prgrom_vaddr)
  sll t2, a1, namco163_prgrom_page_shift
  ls_gp(lw a1, prgrom_start_phys)
  and t1, t2
  add a1, t1

  sll a0, namco163_prgrom_page_shift
  add a0, t0

// Tail call
  j TLB.Map8K
  mtc0 t3, Index

WriteCHRSelect:
// cpu_t0: value
// cpu_t1: address
  catch_up_tiles()
  srl t1, cpu_t1, 11
  subi t1, 0x10
  la_gp(t0, namco163_chr_banks)
  add t0, t1
  sb cpu_t0, 0 (t0)
  move a0, cpu_t0

// a0: bank
// t1: which 1K page of the pattern tables
// clobbers t0-t4
MapCHR:
  subi t3, a0, 0xe0
  ls_gp(lw t2, chrrom_mask)
  sll t0, a0, namco163_chrrom_page_shift
  and t0, t2
  bltz t3,+
  ls_gp(lw t2, chrrom_start)

// Check if CHR-RAM is enabled for this pattern table
  ls_gp(lbu t3, namco163_e800)
  srl t3, 6
  srl t4, t1, 2 // 4 1K pages per PT
  srlv t3, t4
  andi t3, 1
  bnez t3,+
  nop
// Use internal NT RAM as CHR-RAM
  andi t0, a0, 1 // bit 0 indicates which NT
  sll t0, 10 // 1K, NT size
  la_gp(t2, ppu_ram)
+
  add t0, t2
  sll t2, t1, 10 // PPU page size
  sub t0, t2

  sll t1, 2
  jr ra
  sw t0, ppu_map (t1)

WriteNTSelect:
// cpu_t0: value
// cpu_t1: address
  catch_up()
  andi t2, cpu_t0, 1 // bit 0 indicates which NT
  sll t2, 10 // 1K, NT size
  la_gp(t0, ppu_ram)
  subi t1, cpu_t0, 0xe0
  bgez t1,+
  add t0, t2
// The nametable is a page of the CHR ROM
  ls_gp(lw t1, chrrom_mask)
  sll t0, cpu_t0, namco163_chrrom_page_shift
  and t0, t1
  ls_gp(lw t1, chrrom_start)
  add t0, t1
+
  srl t1, cpu_t1, 11
  subi t1, 0x10
  sll t2, t1, 10 // PPU page size
  sub t0, t2

  sll t1, 2
  jr ra
  sw t0, ppu_map (t1)

// Also protects the cartridge RAM, which is not done here
WriteSoundAddress:
  jr ra
  ls_gp(sb cpu_t0, namco163_sound_address)

}

begin_bss()
align(8)
namco163_prgrom_vaddr:; dw 0
namco163_irq_count:; dh 0

namco163_prgrom_tlb_index:; db 0
namco163_e800:; db 0
namco163_sound_address:; db 0
namco163_chr_banks:; fill 8
align(4)
end_bss()
