// The lab block: tells a test program outside which frame the core is on and where its memory is.
// Only in lab builds, see docs/lab.md. The offsets come from lib/lab_block.inc.

include "lib/lab_block.inc"

constant lab_block_4mb(0x8038'0000)  // only in lab builds. LAB_ADDRESS_4MB holds the stack here
constant lab_block_size(0x4'0000)
constant lab_memories(LAB_HEADER_SIZE)
constant lab_inputs(0x400)
constant lab_frame_ring(0x2000)
constant lab_frame_ring_size(4096)
constant lab_picture_ring(lab_frame_ring + lab_frame_ring_size * LAB_RING_ENTRY)
constant lab_picture_ring_size(4096)
constant lab_cart(0xb000'0000)
constant lab_card(0xbfff'0000)
constant lab_card_data0(0x4)
constant lab_card_data1(0x8)
constant lab_card_key(0x10)

align(16)
lab_mark:
  dw LAB_MARK_1, LAB_MARK_2
  dw LAB_ADDRESS_8MB, lab_block_size
  dw lab_block_4mb, lab_block_size

begin_bss()
align(16)
lab_cpu_record:;     fill 16
lab_picture_record:; fill 0x20
align(8)
lab_audio_regs:;     fill 0x18
align(8)
lab_block:;          dw 0  // uncached address
lab_end_frame:;      dw 0
lab_input_count:;    dw 0
lab_last_time:;      dw 0
lab_waited:;         dw 0
lab_poll_time:;      dw 0
lab_pictures:;       dw 0
lab_nmi:;            db 0
align(4)
end_bss()

align(4)
lab_commit:
insert "lab_commit.bin"
align(4)
