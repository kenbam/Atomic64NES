# Where the NES state is while the core runs

For the lab. A lab build puts the addresses of everything below into the block's memory table, because they move with every build. Read the table, never a fixed address. All addresses in it are cached KSEG0 addresses, also for memory that the core itself reaches through the TLB.

| Id | Size | Form | Content |
|---|---|---|---|
| 1 work RAM | 0x800 | 0 | `$0000` to `$07FF` |
| 2 video memory | 0x800 | 0 | the two nametables inside the console, physical order. Mirroring is in the picture registers |
| 2 video memory | 0x800 | 0 | second entry, `extra` = 0x800: the memory on four-screen cartridges |
| 3 palette | 0x20 | 0 | `$3F00` to `$3F1F`. Entries 10, 14, 18 and 1C are copies of 00, 04, 08 and 0C |
| 4 sprite memory | 0x100 | 0 | the three unused bits of each attribute byte read as 0 |
| 5 picture registers | 0x20 | 1 | record below |
| 7 audio registers | 0x18 | 0 | last value written to `$4000` to `$4017` |
| 8 CPU registers | 0x10 | 1 | record below |
| 10 save memory | up to 0x10000 | 0 | `$6000` memory in the order of the banks, only when the header has a battery |
| 11 program ROM | from header | 0 | |
| 12 pattern RAM | from header | 0 | |

The core keeps flags, scroll and registers in a form of its own. The two records are written just before events 1, 2, 3 and 4, and are only right there.

## CPU record

| Offset | Size | Field |
|---|---|---|
| 0 | 2 | PC of the next instruction. At event 3 the instruction that strobes the controllers is still running, and PC is behind it |
| 2 | 1 | A |
| 3 | 1 | X |
| 4 | 1 | Y |
| 5 | 1 | S |
| 6 | 1 | P, bit 5 set and bit 4 clear |
| 7 | 1 | waiting interrupts: bit 0 frame counter, 1 cartridge, 2 sample channel, 3 NMI |
| 8 | 8 | CPU cycles since power-on |

Event 2 comes from the picture unit, in the middle of a CPU instruction in most cases. The registers may then be those before or during the instruction. Compare them at events 3 and 4 only.

## Picture record

| Offset | Size | Field |
|---|---|---|
| 0 | 1 | last write to `$2000` |
| 1 | 1 | last write to `$2001` |
| 2 | 1 | status as `$2002` would show it, bits 5 to 7 |
| 3 | 1 | sprite memory address, `$2003` |
| 4 | 2 | current video address (v), 15 bits |
| 6 | 2 | temporary address (t), 15 bits |
| 8 | 1 | fine X scroll |
| 9 | 1 | write toggle |
| A | 1 | `$2007` read buffer |
| B | 1 | 0 |
| C | 2 | scanline, 261 for the line before the picture |
| E | 2 | 0 |
| 10 | 4 | which kilobyte of video memory each nametable shows, one byte each: 0 and 1 inside the console, 2 and 3 on the cartridge, FF pattern ROM or fill mode |
| 14 | 12 | 0 |

## Picture of event 5

The framebuffer is 320 by 240 in 16 bits. The NES picture is 256 by 240, starting 16 pixels from the left. In a lab build a pixel is no color. Its bits 1 to 9 hold what the NES put out: `(emphasis << 6 | color) << 1 | 1`, where emphasis is bits 5 to 7 of `$2001` and color is 0 to 63 after the grayscale mask. The comparison is therefore exact and needs no palette.
