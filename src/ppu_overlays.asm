// The part of the PPU that runs for each line. Some mappers need their own.

begin_overlay_region(ppu_overlay)
begin_overlay(base)
scope ppu_base {
include "ppu_task.asm"
}

begin_overlay(mmc2)
scope ppu_mmc2 {
define PPU_MMC2()
include "ppu_task.asm"
}

begin_overlay(mmc3)
scope ppu_mmc3 {
define PPU_MMC3()
include "ppu_task.asm"
}

begin_overlay(mmc4)
scope ppu_mmc4 {
define PPU_MMC4()
include "ppu_task.asm"
}

begin_overlay(mmc5)
scope ppu_mmc5 {
define PPU_MMC5()
include "ppu_task.asm"
}

begin_overlay(rambo)
scope ppu_rambo {
define PPU_RAMBO()
include "ppu_task.asm"
}

// Calls line_handler before each line
begin_overlay(lines)
scope ppu_lines {
define PPU_LINES()
include "ppu_task.asm"
}

end_overlay_region()
