// For a test build: how far the start came. The CPU alone draws a colored border and blocks into the
// first framebuffer. The color is the part of the start, the number of blocks the last step in it that is
// done. The step is also kept in memory, behind the framebuffer.
constant trace_step(0xa022'6000)      // part << 4 | blocks
constant trace_pictures(0xa022'6008)  // finished pictures at the last video interrupt
constant trace_waited(0xa022'600c)    // video interrupts since then
constant trace_dmem(0xa022'6010)      // writes of the CPU to the RSP's memory that did not arrive
constant trace_beats(0xa022'6014)     // video interrupts of the core
constant trace_frames(0xa022'6018)    // finished pictures
constant trace_tlb_misses(0xa022'6020) // misses of the same fetch since the last video interrupt
constant trace_page(0xa022'6024)      // 1: the page has begun
constant trace_reason(0xa022'6028)    // text of a page with its own reason
constant trace_waits(0xa022'6040)     // waits in RSP.Run: all, over 1, 10 and 100 us, longest. 0x20 further: with interrupts off
constant trace_dead(0xa022'6080)      // what the RSP looked like when it did not halt
constant trace_limit(120)
if !{defined BEAT_END} {
define BEAT_END(900)
}
constant beat_end({BEAT_END})         // pictures until the results are written

// The code for the steps is in the loader, at this place. The core has no room for it.
constant TraceStep(0x8000'0c00)
constant TraceBeat(0x8000'0d40)
if {defined TRACE} || {defined BEAT} {
define STEPS(1)
}
