arch n64.cpu
endian msb

if !{defined LAB} {
define PROFILE_BARS()
}
//define PROFILE_RDP()

include "lib/mips.inc"
include "lib/n64.inc"
include "lib/n64_rsp.inc"
include "lib/n64_gfx.inc"
include "regs.inc"

if !({defined NTSC_NES} || {defined PAL_NES}) {
define NTSC_NES()
}

include "loader_mem.inc"
include "trace_data.inc"

if !{defined OUTPUT_FILE} {
define OUTPUT_FILE("neon64.n64")
}
output {OUTPUT_FILE}, create
macro close_output_file() {
  output "/dev/null"
}
macro reopen_output_file() {
  output {OUTPUT_FILE}
}

include "mem.asm"

constant width(320)
constant height(240)
constant hscale_width(284)
constant vscale_height(240)

constant samplerate(44'160)
constant abuf_samples(samplerate/60/8)
if abuf_samples != abuf_samples/2*2 {
error "buffer must be an even number of samples"
}
constant cycles_per_sample(clock_rate/samplerate)

base RESIDENT_BASE

if origin() != 0 {
  error "entrypoint must be at start of output"
}

// The Analogue 3D loses about 8 writes to the RSP's memory per second while the RSP runs, so each one is
// read back and repeated. Only for variables the RSP never writes. Uses {tmp}, and {base} has
// SP_MEM_BASE again at the end. A test build counts them.
macro check_dmem_write(evaluate value, evaluate offset, evaluate base, evaluate tmp) {
scope {#} {
look:
  lw {tmp}, {offset} ({base})
  beq {tmp}, {value}, arrived
  nop
if {defined TRACE} {
  lui {base}, trace_dmem >> 16
  lw {tmp}, trace_dmem & 0xffff ({base})
  addi {tmp}, 1
  sw {tmp}, trace_dmem & 0xffff ({base})
  lui {base}, SP_MEM_BASE
}
  j look
  sw {value}, {offset} ({base})
arrived:
}
}

// In a test build: shows and keeps how far the start came
macro trace(evaluate n) {
if {defined STEPS} {
  jal TraceStep
  lli a0, {n}
if {defined TRACE_STOP} {
if {TRACE_STOP} == {n} {
-
  j -
  nop
}
}
}
}

Entrypoint:
  gp_init()

  la sp, call_stack
  trace(0x21)

if {defined LAB} {
  ls_gp(sw r0, lab_block)
}

  ls_gp(sb r0, save_code_loaded)

// First, an exception prints through it
  jal InitDebug
  nop

  jal InitExceptions
  nop
  trace(0x22)

  jal TLB.Init
  nop
  trace(0x23)
  trace(0x24)

  jal LoadSaveCode
  nop
  trace(0x25)

// Load N64 header for debugging
// TODO convert this to use pi.asm?
  lui t0, PI_BASE

-;lw t1, PI_STATUS (t0)
  andi t1, %11 // busy
  bnez t1,-
  nop

  la t2, n64_header
  cache data_hit_invalidate, 0*DCACHE_LINE (t2)
  cache data_hit_invalidate, 1*DCACHE_LINE (t2)
  cache data_hit_invalidate, 2*DCACHE_LINE (t2)
  cache data_hit_invalidate, 3*DCACHE_LINE (t2)
  sw t2, PI_DRAM_ADDR (t0)
  la t1, rom_cart_addr
  sw t1, PI_CART_ADDR (t0)
  lli t1, 0x40-1
  sw t1, PI_WR_LEN (t0)

-;lw t1, PI_STATUS (t0)
  andi t1, %11 // busy
  bnez t1,-
  nop

  jal PrintStr0
  la_gp(a0, startup_message)

  jal FlushDebug
  nop

  trace(0x31)
  jal RSP.Init
  nop
  trace(0x32)

  jal VI.Init
  nop
  trace(0x41)

  jal AI.Init
  nop
  trace(0x42)

  jal Scheduler.Init
  nop

  jal InitIntCallbacks
  nop
  trace(0x43)

  jal PI.Init
  nop

  jal SI.Init
  nop
  trace(0x44)

  jal Menu.Init
  nop

  jal InitCPU
  nop
  trace(0x51)

  jal PPU.Init
  nop
  trace(0x52)

  jal APU.Init
  nop
  trace(0x53)

  jal Joy.Init
  nop

  jal LoadROM
  nop
  trace(0x61)

  jal ResetCPU
  nop
  trace(0x62)

if {defined LAB} {
  jal StartLab
  nop
}

  jal Scheduler.Run
  mtc0 r0, Count

  j Scheduler.NoTasks
  nop

SwitchModel:
  lli t0, 1
  ls_gp(sb t0, rsp_shutdown_requested)

// wait for halt
  lui t1, SP_BASE
-
  lw t0, SP_STATUS (t1)
  andi t0, RSP_HLT
  beqz t0,-
  nop

  mtc0 r0, Status

if {defined NTSC_NES} {
  j PAL_LOADER
  nop
} else if {defined PAL_NES} {
  j NTSC_LOADER
  nop
}



PrintHeaderInfo:
  addi sp, 8
  sw ra, -8 (sp)

  jal PrintStr0
  la_gp(a0, newline)

  la_gp(a0, n64_header + 0x20)
  jal PrintStr
  lli a1, 20

  jal PrintStr0
  la_gp(a0, checksum_message)

  ls_gp(lw a0, n64_header + 0x10)
  jal PrintHex
  lli a1, 8

  jal PrintStr0
  la_gp(a0, space)

  ls_gp(lw a0, n64_header + 0x14)
  jal PrintHex
  lli a1, 8

if {defined TRACE} {
  jal PrintStr0
  la_gp(a0, diag_test)
  la t0, trace_step
  lw a0, 0 (t0)
  jal PrintHex
  lli a1, 2
}

  jal PrintStr0
  la_gp(a0, newline)

  lw ra, -8(sp)
  jr ra
  addi sp, -8

DisplayDebugAndHalt:
  jal PrintHeaderInfo
  nop

// Wait until no framebuffer actively being drawn
-
  ls_gp(lw a0, active_framebuffer)
  beqz a0,+
// If no dlist is running the active framebuffer will never be finished, skip waiting
  ls_gp(lw a0, running_dlist_idx)
  bgez a0,-
  nop
+

  la a0, framebuffer0 + (16*width+22)*2
  jal VI.PrintDebugToScreen
  lli a1, 30

  jal NewlineAndFlushDebug
  nop

  la a0, framebuffer0
  ls_gp(sw r0, active_framebuffer)
  ls_gp(sw a0, finished_framebuffer)

// Stop audio
  lui t0, AI_BASE
  sw r0, AI_CONTROL (t0)

  jal DisableTimerInterrupt
  nop

-;j -;nop


include "exception.asm"
include "tlb.asm"
include "overlay.asm"
include "vi.asm"
include "ai.asm"
include "rsp.asm"
include "si.asm"
include "pi.asm"

// The instruction cache has 16 KB and holds one line for each place in them. The code that runs all
// the time comes first. What comes 16 KB after it must be code that rarely runs at the same time:
// the PPU registers share their places with the code for the end of a frame.
include "scheduler.asm"
include "intcb.asm"
include "frame.asm"
include "timing.asm"
include "interrupts.asm"
include "ppu_data.asm"
include "cpu.asm"
include "cpu_ppu.asm"
include "cpu_io.asm"
include "ppu_overlays.asm"

// Runs rarely, or is data
include "menu.asm"
include "save_data.asm"
begin_bss()
reset_requested:; db 0
save_code_loaded:; db 0
align(4)
end_bss()
include "lib/debug_print.asm"
if {defined TRACE} {
diag_test:
  db "\nTEST {TEST_ID} STEP ",0
}
startup_message:
  db "Welcome to Neon64!\n",0

checksum_message:
  db "\nSums ",0

copyright_message:
  db "\n\n"
  db "Copyright 2020-2024 \n"
  db "Adam Gashlin (hcs)  \n"
  db "\n",0
align(4)

include "ppu.asm"
include "ucode.asm"
include "apu.asm"
include "extra_sound/data.asm"
pushvar base
base extra_sound_base
begin_overlay_region(extra_sound)
begin_overlay(vrc6)
include "extra_sound/vrc6.asm"
begin_overlay(n163)
include "extra_sound/n163.asm"
begin_overlay(mmc5)
include "extra_sound/mmc5.asm"
begin_overlay(sunsoft5b)
include "extra_sound/sunsoft5b.asm"
begin_overlay(vrc7)
include "extra_sound/vrc7.asm"
end_overlay()
pullvar base
reserve_overlay_bss()

include "mapper_overlays.asm"
include "rom.asm"

// Code that runs rarely, loaded once
pushvar base
base 0x8007'0000
begin_overlay_region(save_overlay)
begin_overlay(save)
include "save.asm"
include "autosave.asm"
include "reset.asm"
include "register_dma.asm"
include "fine_scroll.asm"
include "small_rom.asm"
include "flash_save.asm"
include "data_access.asm"
include "bg_off.asm"
include "line_end.asm"
include "color_change.asm"
include "nametable_change.asm"
include "first_line.asm"
include "rdp_start.asm"
include "dmc_write.asm"
include "rsp_break.asm"
include "panel.asm"
if {defined TRAP_HANG} {
include "diag.asm"
}
include "license.asm"
include "large_save.asm"
end_overlay()
pullvar base
reserve_overlay_bss()

LoadSaveCode:
  addi sp, 8
  sw ra, -8 (sp)
  load_overlay_from_rom(save_overlay, save)
  lli t0, 1
  ls_gp(sb t0, save_code_loaded)
  lw ra, -8 (sp)
// Tail call
  j Panel.Install
  addi sp, -8

if {defined LAB} {
include "lab_data.asm"
pushvar base
base 0x8008'0000 // only in lab builds
begin_overlay_region(lab_overlay)
begin_overlay(lab)
include "lab.asm"
end_overlay()
pullvar base
reserve_overlay_bss()

StartLab:
  addi sp, 8
  sw ra, -8 (sp)
  load_overlay_from_rom(lab_overlay, lab)
  jal Lab.Init
  nop
  lw ra, -8 (sp)
  jr ra
  addi sp, -8
}

emit_overlay_index()

begin_bss()
align_dcache()
n64_header:
  fill 0x40
align_dcache()
end_bss()

align_icache()

print 0x8000'0000+16*0x400 - pc(), " bytes left in ICache\n"

include "dlist.asm"
include "split_dlist.asm"

align(8)
font:
insert "lib/font.bin"
rdpfont:
insert "lib/rdpfont.bin"

align(4)

if pc() > bss_base {
  error "overflow into bss"
}

if bss_pc > last_backfill {
  error "underflow into bss"
}
include "memory_list.asm"

align(8)

base pc() - base() + rom_cart_addr + ROM_OFFSET

if {defined ERR_EMBED1} {
align(8)
err_embed_rom1:
  insert "{ERR_EMBED1}"
}
if {defined ERR_EMBED2} {
align(8)
err_embed_rom2:
  insert "{ERR_EMBED2}"
}

emit_overlays()
