// For a test build: how far the start came. The CPU alone draws a colored border and blocks into the
// first framebuffer. The color is the part of the start, the number of blocks the last step in it that is
// done. The step is also kept in memory, behind the framebuffer.
constant trace_step(0xa022'6000)      // part << 4 | blocks
constant trace_late(0xa022'6004)      // waits of the loader that ran out of time, one bit each
constant trace_pictures(0xa022'6008)  // finished pictures at the last video interrupt
constant trace_waited(0xa022'600c)    // video interrupts since then
constant trace_dmem(0xa022'6010)      // writes of the CPU to the RSP's memory that did not arrive
constant trace_beats(0xa022'6014)     // video interrupts of the core
constant trace_frames(0xa022'6018)    // finished pictures
constant trace_limit(120)
constant beat_end(900)                // pictures until the results are written

// The code for the steps is in the loader, at this place. The core has no room for it.
constant TraceStep(0x8000'0c00)
constant TraceBeat(0x8000'0d80)
if {defined TRACE} || {defined BEAT} {
define STEPS(1)
}
