// Display list for a frame whose colors change between lines
//
// Every 16-line block of the picture is drawn once for each palette in it, limited to the lines of
// that palette. Works like RenderDlist in dlist.asm, whose start it copies.

arch n64.rdp
align(8)
scope SplitCommand: {
SyncPipe:;        Sync_Pipe
SyncLoad:;        Sync_Load
SyncFull:;        Sync_Full
FillMode:;        Set_Other_Modes CYCLE_TYPE_FILL
CopyMode:;        Set_Other_Modes EN_TLUT|CVG_DEST_ZAP|ALPHA_COMPARE_EN|CYCLE_TYPE_COPY
FullScissor:;     Set_Scissor 0<<2,0<<2, 0,0, (width-1)<<2,(height-1)<<2
PictureScissor:;  Set_Scissor margin<<2,0<<2, 0,0, (margin+256-1)<<2,(240-1)<<2
FillColor:;       Set_Fill_Color 0
FillLines:;       Fill_Rectangle (width-1)<<2,0<<2, 0<<2,0<<2
PaletteImage:;    Set_Texture_Image IMAGE_DATA_FORMAT_RGBA,SIZE_OF_PIXEL_16B,0, 0
BlankImage:;      Set_Texture_Image IMAGE_DATA_FORMAT_RGBA,SIZE_OF_PIXEL_16B,0, blank_palette0&0x7f'ffff
LoadBack:;        Load_Tlut 0<<2,0<<2, 0, 31<<2,0<<2
LoadFront:;       Load_Tlut 0<<2,0<<2, 5, 31<<2,0<<2
TileImage:;       Set_Texture_Image IMAGE_DATA_FORMAT_COLOR_INDX,SIZE_OF_PIXEL_8B,0, 0
LoadSprites:;     Load_Block 0, 0, 2, 256*8-1, 2048/(256/8)
LoadBackground:;  Load_Block 0, 0, 1, 128*16-1, 2048/(256/2/8)
DrawSprites:;     Texture_Rectangle (margin+256-1)<<2,0<<2, 4, margin<<2,0<<2, 0<<5,0<<5, 4<<10,1<<10
DrawBackground:;  Texture_Rectangle (margin+256-1)<<2,0<<2, 3, margin<<2,0<<2, 0<<5,0<<5, 4<<10,1<<10
}
arch n64.cpu

begin_bss()
align(4)
split_bg_buffer:;   dw 0
split_sp_buffer:;   dw 0
split_record:;      dw 0  // palette in use
split_line:;        dw 0  // entry of palette_lines in use
split_left:;        db 0  // records after this one
align(8)
end_bss()

// a0: 0 or 1, the pair of conversion buffers with the picture
// a1: palette buffer
// Returns the start of the list in a0 and its end in a1.
// clobbers t0-t4, t8, t9, a2, a3, v1
scope SplitDlist: {
macro put(command) {
  ls_gp(ld t0, SplitCommand.{command})
  sd t0, 0 (a3)
  addi a3, 8
}
// The second command word gets {reg}
macro put_low(command, evaluate reg) {
  ls_gp(ld t0, SplitCommand.{command})
  or t0, {reg}
  sd t0, 0 (a3)
  addi a3, 8
}

  addi sp, 8
  sw ra, -8 (sp)

  la a3, split_dlist0
  la t1, RenderDlist0
  la t2, conv_dst_bg_buffer0 & 0x7f'ffff
  beqz a0,+
  la t3, conv_dst_sp_buffer0 & 0x7f'ffff
  la a3, split_dlist1
  la t1, RenderDlist1
  la t2, conv_dst_bg_buffer1 & 0x7f'ffff
  la t3, conv_dst_sp_buffer1 & 0x7f'ffff
+
  ls_gp(sw t2, split_bg_buffer)
  ls_gp(sw t3, split_sp_buffer)

// The setup is the same
  lui t0, 0xa000
  or t1, t0
  addi t2, t1, RenderDlist0.Blocks - RenderDlist0
-
  ld t0, 0 (t1)
  addi t1, 8
  sd t0, 0 (a3)
  bne t1, t2,-
  addi a3, 8

  lbu t0, palette_count (a1)
  addi t0, -1
  ls_gp(sb t0, split_left)
  sll t0, a1, 8
  la t1, palette_lines
  add t1, t0
  ls_gp(sw t1, split_line)
  sll t0, 6
  la t1, palette_records & 0x7f'ffff
  add t1, t0
  ls_gp(sw t1, split_record)

// a1: first line, a2: line after the last one of this palette
  j first_record
  lli a1, 0

record_loop:
// Lines below get the background color of this palette
  put(SyncPipe)
  put(FillMode)
  put(FullScissor)
  ls_gp(lw t1, split_record)
  lui t2, 0xa000
  or t1, t2
  lhu t1, 0 (t1)
  sll t2, t1, 16
  or t1, t2
  dsll32 t1, 0
  dsrl32 t1, 0
  put_low(FillColor, t1)
  addi t1, a2, -1
  dsll32 t1, 2
  sll t2, a1, 2
  or t1, t2
  put_low(FillLines, t1)
  put(SyncPipe)
  put(CopyMode)
  put(PictureScissor)
  j part_loop
  nop

first_record:
  jal next_line
  nop

// t9: line after the last one of this part, which is within one block
part_loop:
  addi t9, a1, 16
  andi t9, 0xf0
  subu t0, a2, t9
  bgez t0,+
  nop
  move t9, a2
+
  ls_gp(lwu t8, split_record)
  put(SyncLoad)
  put_low(PaletteImage, t8)
  put(LoadBack)
  put(SyncLoad)
  put(BlankImage)
  put(LoadFront)
  jal draw_sprites
  nop

  srl t1, a1, 4
  sll t1, 11              // two of conv_dst_bg_size
  ls_gp(lw t2, split_bg_buffer)
  add t1, t2
  put(SyncLoad)
  put_low(TileImage, t1)
  put(LoadBackground)
  andi t3, a1, 0xf
  move t1, a1
  move t2, t9
  jal draw_rectangle
  ls_gp(ld t0, SplitCommand.DrawBackground)
  ls_gp(ld t0, SplitCommand.DrawBackground + 8)
  or t0, t3
  sd t0, 0 (a3)
  addi a3, 8

  put(SyncLoad)
  put(BlankImage)
  put(LoadBack)
  put(SyncLoad)
  put_low(PaletteImage, t8)
  put(LoadFront)
  jal draw_sprites
  nop

  bne t9, a2, part_loop
  move a1, t9

  lli t0, 240
  beq a1, t0, end
  nop
  ls_gp(lw t1, split_record)
  addi t1, 64
  ls_gp(sw t1, split_record)
  jal next_line
  nop
  j record_loop
  nop

end:
  put(SyncFull)
  move a1, a3
  la t0, 0x7f'ffff
  and a1, t0
  la a0, split_dlist0 & 0x7f'ffff
  la t1, split_dlist1 & 0x7f'ffff
  subu t2, a1, t1
  blez t2,+
  nop
  move a0, t1
+
  lw ra, -8 (sp)
  jr ra
  addi sp, -8

// Sets a2 to the line where the next record starts, or 240.
next_line:
  ls_gp(lbu t0, split_left)
  beqz t0,+
  lli a2, 240
  addi t0, -1
  ls_gp(sb t0, split_left)
  ls_gp(lw t1, split_line)
  addi t1, 1
  ls_gp(sw t1, split_line)
  lbu a2, 0 (t1)
+
  jr ra
  nop

// Puts the first half of a rectangle.
// t0: command, t1: first line, t2: line after the last one, t3: first line in the texture
// Returns the texture position in t3.
draw_rectangle:
  addi t2, -1
  dsll32 t2, 2
  sll t1, 2
  or t0, t1
  or t0, t2
  sd t0, 0 (a3)
  addi a3, 8
  dsll32 t3, 5
  jr ra
  nop

// Sprites are in textures of 8 lines
draw_sprites:
  move v1, ra
  srl t4, a1, 3
sprite_loop:
  ls_gp(lw t2, split_sp_buffer)
  sll t1, t4, 11          // conv_dst_sp_size
  add t1, t2
  put(SyncLoad)
  put_low(TileImage, t1)
  put(LoadSprites)
  sll t3, t4, 3
  subu t0, a1, t3
  blez t0,+
  move t1, t3
  move t1, a1
+
  addi t2, t3, 8
  subu t0, t9, t2
  bgez t0,+
  subu t3, t1, t3
  move t2, t9
+
  jal draw_rectangle
  ls_gp(ld t0, SplitCommand.DrawSprites)
  ls_gp(ld t0, SplitCommand.DrawSprites + 8)
  or t0, t3
  sd t0, 0 (a3)
  addi a3, 8
  addi t4, 1
  sll t1, t4, 3
  subu t1, t9
  bltz t1, sprite_loop
  nop
  jr v1
  nop
}
