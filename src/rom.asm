// TODO This is only used on ROM load so could be swapped out.

constant small_rom_size(0x10'0000)      // up to this in the second MB
constant expansion_rom(0x8040'0000)     // larger ones need the Expansion Pak
constant os_mem_size(0x8000'0318)       // written by the boot code
constant prgrom_page_shift(14)  // 16K
constant chrrom_page_shift(13)  // 8K

LoadROM:
  addi sp, 8
  sw ra, -8(sp)

// Read ROM header at emulation standard address
  la a0, rom_cart_addr + 0x20'0000
  jal LoadNESHeader
  la_gp(a3,+)

// Read ROM header at end of checksummed region
  la a0, rom_cart_addr + 0x10'1000
  jal LoadNESHeader
  la_gp(a3,+)

if {defined ERR_EMBED1} && {defined ERR_EMBED2} {
scope {
// No ROM found, display error message in a menu atop an embedded ROM
  jal Menu.StartBuild
  nop

  la_gp(t0, MissingHeaderHeader)
  ls_gp(sw t0, menu_header_proc)

  jal Menu.AddItem
  la_gp(a0, ok_menu_item)

  la_gp(t0, MissingHeaderFooter)
  ls_gp(sw t0, menu_footer_proc)

  jal Menu.FinishBuild
  nop

// Randomly choose a ROM, 3/4 chance of #1
  mfc0 t0, Count
  andi t0, 0b11
  la a0, err_embed_rom1
  bnez t0, _3_4
  la_gp(ra, still_fail)
  la a0, err_embed_rom2
_3_4:
  j LoadNESHeader
  la_gp(a3, yes_indeed)
yes_indeed:
  lli t0, 1
  j +
  ls_gp(sb t0, menu_enabled)

MissingHeaderHeader:
// Tail call
  j PrintStr0
  la_gp(a0, missing_header)

MissingHeaderFooter:
// Tail call
  j PrintHeaderInfo
  nop

still_fail:
}
}

  jal PrintStr0
  la_gp(a0, missing_header)

  j DisplayDebugAndHalt
  nop
+
  addi a0, 16
  ls_gp(lbu t0, flags6)
  andi t0, 0b100            // skip a trainer
  beqz t0,+
  nop
  addi a0, 512
+
  ls_gp(sw a0, nes_rom_cart_addr)

// Check for NES 2.0 header
  ls_gp(lbu t0, flags7)
  andi t0, 0b1100
  lli t1, 0b1000
  beq t0, t1, nes2
// Old tools wrote their name over the end of the header. The upper half of the mapper number is
// not to be trusted then.
  ls_gp(lw t1, nes_header + 12)
  or t0, t1
  beqz t0, after_nes2
  nop
  j after_nes2
  ls_gp(sb r0, flags7)

unsupported_high_mapper:
  ls_gp(lbu t0, flags6)
  ls_gp(lbu t1, flags7)
  srl t0, 4
  andi t1, 0xf0
  or a0, t0
  j unsupported
  or t0, a0, t1

nes2:
// NES 2.0 header detected
// TODO: submapper, CHRRAM size
  jal SmallROM.CheckHeader
  nop
  bnez a0, unsupported_high_mapper
  sll a0, 8

if {defined NTSC_NES} {
// Check if we should switch to PAL mode from default NTSC mode
// TODO Probably shouldn't do this if we were manually switched back to NTSC mode
  ls_gp(lbu t0, nes_header + 12)
  lli t1, 1 // PAL
  andi t0, 0b11
  beq t0, t1, SwitchModel
  nop
}

after_nes2:

  ls_gp(lbu t0, prgrom_page_count)
  ls_gp(lbu t1, chrrom_page_count)
  sll t0, prgrom_page_shift
  sll t1, chrrom_page_shift
  addu t0, t1
  ls_gp(sw t0, rom_size)
  la t1, small_rom_size
  sltu t1, t0
  la t2, nes_rom
  beqz t1, rom_fits
  lui t3, expansion_rom >> 16
  lui t1, os_mem_size >> 16
  lw t1, os_mem_size & 0xffff (t1)
  lui t2, 0x80'0000 >> 16
  sltu t1, t2
  lui t2, 0x40'0000 >> 16
  sltu t2, t0
  or t1, t2
  beqz t1, rom_fits
  move t2, t3

  jal PrintStr0
  la_gp(a0, rom_too_large)
  j DisplayDebugAndHalt
  nop
rom_fits:
  ls_gp(sw t2, rom_base)

// Save start of PRG ROM (physical, for TLB)
  lui t0, 0x1fff
  ori t0, 0xffff
  and t0, t2
  ls_gp(sw t0, prgrom_start_phys)

// Save last page of PRG ROM
  ls_gp(lbu a0, prgrom_page_count)
  sll t1, a0, prgrom_page_shift
  add t0, t1
  addi t0, -0x4000  // 16K
  ls_gp(sw t0, prgrom_last_page_phys)

// Save start of CHR ROM
  ls_gp(lw t0, prgrom_start_phys)
  lui t2, tlb_ro_rdram >> 16
  add t0, t2
  add t0, t1

// Init address masks
// If the page count is not 2^k, this will map junk onto some pages,
// but this seems unlikely to matter (or even happen at all).
  jal RoundUpPowerOf2
  ls_gp(sw t0, chrrom_start)

  sll a0, prgrom_page_shift
  addi a0, -1
  ls_gp(sw a0, prgrom_mask)

  ls_gp(lbu a0, chrrom_page_count)
  bnez a0,+
  nop
// default to 8K CHR RAM
  la t0, chrram
  lli a0, 0x2000-1
  j ++
  ls_gp(sw t0, chrrom_start)
+
  jal RoundUpPowerOf2
  nop
  sll a0, chrrom_page_shift
  addi a0, -1
+
  ls_gp(sw a0, chrrom_mask)

// Default CHR ROM/RAM mapping 0x0000-0x2000 (8K)
  ls_gp(lw t0, chrrom_start)
  lli t1, 8
  lli t2, 0
-
  sw t0, ppu_map (t2)
  addi t1, -1
  bnez t1,-
  addi t2, 4

// Default mirroring from header
  la_gp(a0, ppu_ram + 0)
  ls_gp(lbu t3, flags6)
  la_gp(a1, ppu_ram + 0x400)
  andi t2, t3, 0b1000
  beqz t2,+
  andi t3, 1
  la a2, four_screen_ram
  addi a3, a2, 0x400
  jal FourScreenMirroring
  la_gp(ra,++)
+
  bnez t3, VerticalMirroring
  la_gp(ra,+)

  jal HorizontalMirroring
  nop
+

// Set up persistent memory
  ls_gp(lbu t0, flags6)
  andi t0, 0b10 // persistent memory present
  beqz t0,+
  lli t0, 0
// default is the 8K extra RAM, may be overridden by the mapper
  la t0, nes_extra_ram
+
  ls_gp(sw t0, save_ram_8k_addr)


// Handle mapper
  ls_gp(sw r0, save_loaded_cb)
  ls_gp(lbu t0, flags6)
  ls_gp(lbu t1, flags7)

  srl t0, 4 // low mapper
  andi t1, 0xf0 // high mapper
  or t0, t1

// Defaults are tailored to mapper 0, just set up TLB
  beqz t0, MapPrgRom16_32
  la_gp(ra, mapper_ok)

macro consider_mapper(id) {
  lli t2, {id}
  bne t0, t2,+
  nop
  load_overlay_from_rom(mapper_overlay, {id})
  j Mapper{id}.Init
  la_gp(ra, mapper_ok)
+
}

  lli t2, 155               // MMC1 whose RAM can't be switched off
  bnel t0, t2,+
  lli t2, 1
  lli t0, 1
  lli t2, 1
+
  bne t0, t2, not_mmc1
  nop
  ls_gp(lbu t0, prgrom_page_count)
  lli t1, 512/16
  bne t0, t1,+
  nop
  load_overlay_from_rom(mapper_overlay, 1_SUROM)
  j Mapper1_MMC1_SUROM.Init
  la_gp(ra, mapper_ok)
+
  load_overlay_from_rom(mapper_overlay, 1_base)
  j Mapper1_MMC1_base.Init
  la_gp(ra, mapper_ok)

not_mmc1:
  consider_mapper(2)
  consider_mapper(3)

  lli t2, 4
  bne t0, t2, not_mmc3_base
  nop
  load_overlay_from_rom(mapper_overlay, 4_base)
  j Mapper4_MMC3_base.Init
  la_gp(ra, mapper_ok)
not_mmc3_base:

  consider_mapper(5)
  consider_mapper(7)
  consider_mapper(9)
  consider_mapper(10)
  consider_mapper(11)
  consider_mapper(19)
  consider_mapper(30)
  consider_mapper(31)
// consider mapper 34 only with zero CHR ROM pages (BNROM)
// when NINA-001 is supported this can be replaced with `consider_mapper(34)`
  lli t2, 34
  bne t0, t2,+
  nop
  ls_gp(lbu t2, chrrom_page_count)
  bgtz t2,+
  nop
  load_overlay_from_rom(mapper_overlay, 34)
  j Mapper34.Init
  la_gp(ra, mapper_ok)
+
  consider_mapper(64)
  consider_mapper(66)
  consider_mapper(69)
  consider_mapper(71)
  lli t2, 118
  bne t0, t2,+
  nop
  load_overlay_from_rom(mapper_overlay, 4_txsrom)
  j Mapper4_MMC3_TxSROM.Init
  la_gp(ra, mapper_ok)
+
  lli t2, 119
  bne t0, t2,+
  nop
  load_overlay_from_rom(mapper_overlay, 4_tqrom)
  j Mapper4_MMC3_TQROM.Init
  la_gp(ra, mapper_ok)
+
// MMC3 with RAM behind some CHR bank numbers
  la_gp(t1, chrram_boards)
-
  lbu t2, 0 (t1)
  beqz t2, not_chrram_board
  addi t1, 4
  bne t0, t2,-
  lbu t2, -3 (t1)
  lbu t3, -2 (t1)
  ls_gp(sb t2, mmc3_ram_mask)
  ls_gp(sb t3, mmc3_ram_value)
  load_overlay_from_rom(mapper_overlay, 4_chrram)
  j Mapper4_MMC3_CHRRAM.Init
  la_gp(ra, mapper_ok)
not_chrram_board:
  ls_gp(sh t0, mapper_number)
  la_gp(t1, board_regs)
  lli t2, 32
-
  addi t2, -8
  addu t3, t1, t2
  bnez t2,-
  sd r0, 0 (t3)

// Mapper numbers of the boards that share code: first and last number, overlay, start
  la_gp(t1, shared_boards)
-
  lbu t2, 0 (t1)
  beqz t2, unsupported
  lbu t3, 1 (t1)
  slt t2, t0, t2
  bnez t2,+
  slt t3, t3, t0
  bnez t3,+
  nop
  lhu a0, 2 (t1)
  lw t2, 4 (t1)
  addi sp, 8
  jal LoadOverlay
  sw t2, -8 (sp)
  lw t2, -8 (sp)
  la_gp(ra, mapper_ok)
  jr t2
  addi sp, -8
+
  j -
  addi t1, 8

macro shared_board(evaluate first, evaluate last, overlay_label, init) {
  db {first}, {last}
  dh {OVL_INDEX_mapper_overlay_{overlay_label}}
  dw {init}
}
align(4)
// Mapper, mask and value of the CHR bank numbers in RAM
chrram_boards:
  db 74, 0b1111'1110, 8, 0
  db 191, 0x80, 0x80, 0
  db 192, 0b1111'1100, 8, 0
  db 194, 0b1111'1110, 0, 0
  db 195, 0b1111'1100, 0, 0
  db 0, 0, 0, 0

macro mmc3_outer_board(evaluate number) {
  shared_board({number}, {number}, 4_outer, Mapper4_MMC3_OUTER.Init)
}
macro sachen_boards(evaluate first, evaluate last) {
  shared_board({first}, {last}, sachen, MapperSachen.Init)
}
macro multicart_boards(evaluate first, evaluate last) {
  shared_board({first}, {last}, multicart, MapperMulticart.Init)
}
shared_boards:
  mmc3_outer_board(37)
  mmc3_outer_board(45)
  mmc3_outer_board(47)
  mmc3_outer_board(115)
  mmc3_outer_board(189)
  mmc3_outer_board(224)
  sachen_boards(36, 36)
  sachen_boards(132, 132)
  sachen_boards(136, 139)
  sachen_boards(141, 141)
  sachen_boards(147, 147)
  sachen_boards(150, 150)
  sachen_boards(172, 173)
  sachen_boards(243, 243)
  multicart_boards(58, 58)
  multicart_boards(225, 228)
  multicart_boards(255, 255)
  shared_board(112, 112, asder, MapperAsder.Init)
  shared_board(162, 162, chinese, MapperChinese.Init)
  shared_board(16, 16, bandai, MapperBandai.Init)
  shared_board(18, 18, jaleco18, Mapper18.Init)
  shared_board(21, 23, vrc4, MapperVRC4.Init)
  shared_board(24, 24, vrc6, MapperVRC6.Init)
  shared_board(25, 25, vrc4, MapperVRC4.Init)
  shared_board(26, 26, vrc6, MapperVRC6.Init)
  shared_board(28, 28, action53, MapperAction53.Init)
  shared_board(32, 32, irem, MapperIrem.Init)
  shared_board(33, 33, taito, MapperTaito.Init)
  shared_board(48, 48, taito, MapperTaito.Init)
  shared_board(65, 65, irem, MapperIrem.Init)
  shared_board(67, 68, sunsoft, MapperSunsoft.Init)
  shared_board(73, 73, vrc3, MapperVRC3.Init)
  shared_board(75, 75, vrc1, MapperVRC1.Init)
  shared_board(76, 76, namco, MapperNamco.Init)
  shared_board(80, 80, taito, MapperTaito.Init)
  shared_board(82, 82, taito, MapperTaito.Init)
  shared_board(85, 85, vrc7, MapperVRC7.Init)
  shared_board(88, 88, namco, MapperNamco.Init)
  shared_board(95, 95, namco, MapperNamco.Init)
  shared_board(153, 153, bandai, MapperBandai.Init)
  shared_board(154, 154, namco, MapperNamco.Init)
  shared_board(157, 157, bandai, MapperBandai.Init)
  shared_board(159, 159, bandai, MapperBandai.Init)
  shared_board(163, 163, chinese, MapperChinese.Init)
  shared_board(178, 178, chinese, MapperChinese.Init)
  shared_board(206, 206, namco, MapperNamco.Init)
  shared_board(207, 207, taito, MapperTaito.Init)
  shared_board(210, 210, namco, MapperNamco.Init)
macro latch_boards(evaluate first, evaluate last) {
  shared_board({first}, {last}, latches, MapperLatches.Init)
}
  latch_boards(13, 13)
  latch_boards(34, 34)
  latch_boards(38, 38)
  latch_boards(70, 70)
  latch_boards(72, 72)
  latch_boards(78, 79)
  latch_boards(86, 87)
  latch_boards(89, 89)
  latch_boards(92, 94)
  latch_boards(97, 97)
  latch_boards(101, 101)
  latch_boards(107, 107)
  shared_board(111, 111, gtrom, MapperGTROM.Init)
  latch_boards(113, 113)
  latch_boards(133, 133)
  latch_boards(140, 140)
  latch_boards(145, 146)
  latch_boards(148, 149)
  latch_boards(152, 152)
  latch_boards(177, 177)
  latch_boards(180, 180)
  latch_boards(184, 185)
  latch_boards(232, 232)
  latch_boards(240, 242)
  db 0, 0
align(4)

unsupported:
// Unsupported mapper
  addi sp, 8
  sw t0, -8(sp)

  jal PrintStr0
  la_gp(a0, unsupported_mapper)

  lw a0, -8(sp)
  jal PrintDec
  addi sp, -8

  j DisplayDebugAndHalt
  nop
// fallthrough

mapper_ok:

// Invalidate data cache
// TODO it'd be much faster to just index invalidate all of dcache
  ls_gp(lw t2, rom_base)
  ls_gp(lw t1, rom_size)
  srl t1, 4
-;cache data_hit_invalidate, 0(t2)
  addi t1, -1
  bnez t1,-
  addi t2, DCACHE_LINE

// TODO layout to avoid cache aliasing with hot data
  ls_gp(lw a0, nes_rom_cart_addr)
  ls_gp(lw a1, rom_base)
  jal SmallROM.Read
  ls_gp(lw a2, rom_size)

// Load persistent memory
  ls_gp(lbu t0, flags6)
  andi t0, 0b10 // persistent memory present
  ls_gp(lw t1, save_ram_8k_addr)
  beqz t0,+
  nop
  beqz t1,+                 // the mapper has no memory that can be saved
  nop
  jal LoadExtraRAMFromSRAM
  nop
  ls_gp(lw t0, save_loaded_cb)
  beqz t0,+
  nop
  jalr t0
  nop
+
  jal AutoSave.Init
  ls_gp(sb r0, reset_requested)
  
  lw ra, -8(sp)
  jr ra
  addi sp, -8

// a0: cart ROM address
// a3: success return vector (ra for failure)
LoadNESHeader:
  addi sp, 8
  sw ra, -8(sp)

  la_gp(a1, nes_header)
  cache data_hit_invalidate, 0(a1)
  jal PI.ReadSync
  lli a2, 16

// Check magic
  ls_gp(lwu t3, iNES)
  lwu t1, 0(a1)
  bne t1, t3,+
  lw ra, -8(sp)
  move ra, a3
+
  jr ra
  addi sp, -8

// a0 = pointer
SingleScreenMirroring:
  addi t0, a0, -0x2000
  addi t1, a0, -0x2400
  addi t2, a0, -0x2800
  j finish_mirroring
  addi t3, a0, -0x2c00

// a0 = page 0
// a1 = page 1
// a2 = page 2
// a3 = page 3
FourScreenMirroring:
  addi t0, a0, -0x2000
  addi t1, a1, -0x2400
  addi t2, a2, -0x2800
  j finish_mirroring
  addi t3, a3, -0x2c00

// a0 = low page pointer
// a1 = high page pointer
HorizontalMirroring:
  addi t0, a0, -0x2000
  addi t1, a0, -0x2400
  addi t2, a1, -0x2800
  j finish_mirroring
  addi t3, a1, -0x2c00

// a0 = low page pointer
// a1 = high page pointer
VerticalMirroring:
  addi t0, a0, -0x2000
  addi t1, a1, -0x2400
  addi t2, a0, -0x2800
  addi t3, a1, -0x2c00
finish_mirroring:
  lw at, ppu_catchup_cb (r0)
  beqz at, set_mirroring
  nop
  j MirroringInLine                // nametable_change.asm
  nop
set_mirroring:
  sw t0, ppu_map + 8*4 (r0)
  sw t1, ppu_map + 9*4 (r0)
  sw t2, ppu_map + 10*4 (r0)
  sw t3, ppu_map + 11*4 (r0)

// Mirror to 0x3000-0x4000 (some of this will be shadowed by palette RAM)
  addi t0, -0x1000
  addi t1, -0x1000
  addi t2, -0x1000
  addi t3, -0x1000
  sw t0, ppu_map + 12*4 (r0)
  sw t1, ppu_map + 13*4 (r0)
  sw t2, ppu_map + 14*4 (r0)
  jr ra
  sw t3, ppu_map + 15*4 (r0)

// In a0: value to round (> 0)
// Out a0: rounded to lowest power of 2 at least as large
RoundUpPowerOf2:
  lli t0, 1

-
  sub t1, a0, t0
  bgtz t1,-
  sll t0, 1

  jr ra
  srl a0, t0, 1

scope MapPrgRom16_32: {
  addi sp, 8
  sw ra, -8(sp)

// 1 or 2 16kb PRG ROM pages
  ls_gp(lbu t0, prgrom_page_count)

  beqz t0, bad_page_count
  subi t1, t0, 2
  bgtz t1, bad_page_count
  nop

  beqz t1, prg32
  nop

// 1x16k, mirrored
// TODO: couldn't this just be TLB.Map16K_2?

  jal TLB.AllocateVaddr
  lli a0, 0x8000  // align 32K to leave a 32K guard unmapped

// 0x8000-0xc000 and 0xc000-0x1'0000
  addiu t0, a0, -0x8000
  addiu t1, t0, -0x4000
  lli t2, 0
  lli t3, 0x40

-
  sw t0, cpu_read_map + 0x80 * 4 (t2)
  sw t1, cpu_read_map + 0xc0 * 4 (t2)
  addi t3, -1
  bnez t3,-
  addi t2, 4

  ls_gp(lw a1, prgrom_start_phys)
  j TLB.Map16K
  la_gp(ra, end)

prg32:
// 1x32K
  jal TLB.AllocateVaddr
  lui a0, 0x1'0000 >> 16  // align 64k to leave a 32k guard page unmapped

// 0x8000-0x1'0000
  addiu t0, a0, -0x8000
  lli t2, 0
  lli t3, 0x80

-
  sw t0, cpu_read_map + 0x80 * 4 (t2)
  addi t3, -1
  bnez t3,-
  addi t2, 4

  jal TLB.Map32K
  ls_gp(lw a1, prgrom_start_phys)

end:
  lw ra, -8(sp)
  jr ra
  addi sp, -8


bad_page_count:
  jal PrintStr0
  la_gp(a0, mapper_limits)

  jal PrintDec
  ls_gp(lbu a0, prgrom_page_count)

  j DisplayDebugAndHalt
  nop

mapper_limits:
  db "Wrong PRG-ROM page count: ",0

align(4)
}

// Shared with 2, 30, 71
// a0: write handler
InitUxPRGROM:
  addi sp, 16
  sw a0, -8 (sp)
  sw ra, -16 (sp)

  ls_gp(sb r0, uxrom_prgrom_bank)

// 2x16K
  jal TLB.AllocateVaddr
  lui a0, 0x1'0000 >> 16  // align 64k to leave a 32k guard page unmapped

  ls_gp(sw a0, uxrom_prgrom_vaddr)
  ls_gp(sb a1, uxrom_prgrom_tlb_index)

// 0x8000-0x1'0000
  addi t0, a0, -0x8000
  lw t1, -8 (sp)
  lli t2, 0
  lli t3, 0x80

-
  sw t0, cpu_read_map + 0x80 * 4 (t2)
  sw t1, cpu_write_map + 0x80 * 4 (t2)
  addi t3, -1
  bnez t3,-
  addi t2, 4

  lw ra, -16 (sp)
  jr ra
  addi sp, -16

begin_bss()
align_dcache()
nes_header:; fill 4
prgrom_page_count:; db 0
chrrom_page_count:; db 0
flags6:; db 0
flags7:; db 0
  fill 8
align_dcache()

nes_rom_cart_addr:; dw 0
rom_base:; dw 0
rom_size:; dw 0
prgrom_start_phys:; dw 0
prgrom_last_page_phys:; dw 0
chrrom_start:; dw 0
prgrom_mask:; dw 0
chrrom_mask:; dw 0
save_ram_8k_addr:; dw 0
save_loaded_cb:; dw 0     // for a mapper that keeps something else than RAM in the save

uxrom_prgrom_vaddr:;  dw 0
uxrom_prgrom_bank:; db 0
uxrom_prgrom_tlb_index:; db 0

align(4)

end_bss()

iNES:
  db "NES",0x1a
missing_header:
  db "NES header not found\n",0
rom_too_large:
  db "Games over 1 MB need the Expansion Pak,\nand 4 MB is the limit.\n",0
unsupported_mapper:
  db "Unsupported mapper: ",0

align(4)
