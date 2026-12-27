include "mappers/lib/variables.asm"

begin_overlay_region(mapper_overlay)

constant MMC1_base(1)
constant MMC1_SUROM(2)

define MMC1_VARIANT(MMC1_base)
begin_overlay(1_base)
include "mappers/mapper1.asm"

define MMC1_VARIANT(MMC1_SUROM)
begin_overlay(1_SUROM)
include "mappers/mapper1.asm"

define MMC1_VARIANT()

begin_overlay(2)
include "mappers/mapper2.asm"
begin_overlay(3)
include "mappers/mapper3.asm"

constant MMC3_base(1)
constant MMC3_TQROM(2)
constant MMC3_TxSROM(3)
constant MMC3_CHRRAM(4)
constant MMC3_OUTER(5)

define MMC3_VARIANT(MMC3_base)
begin_overlay(4_base)
include "mappers/mapper4.asm"

define MMC3_VARIANT(MMC3_TQROM)
begin_overlay(4_tqrom)
include "mappers/mapper4.asm"

define MMC3_VARIANT(MMC3_TxSROM)
begin_overlay(4_txsrom)
include "mappers/mapper4.asm"

define MMC3_VARIANT(MMC3_CHRRAM)
begin_overlay(4_chrram)
include "mappers/mapper4.asm"

define MMC3_VARIANT(MMC3_OUTER)
begin_overlay(4_outer)
include "mappers/mapper4.asm"

begin_overlay(5)
include "mappers/mapper5.asm"
begin_overlay(7)
include "mappers/mapper7.asm"
begin_overlay(9)
include "mappers/mapper9.asm"
begin_overlay(10)
include "mappers/mapper10.asm"
begin_overlay(11)
include "mappers/mapper11.asm"
begin_overlay(19)
include "mappers/mapper19.asm"
begin_overlay(30)
include "mappers/mapper30.asm"
begin_overlay(31)
include "mappers/mapper31.asm"
begin_overlay(34)
include "mappers/mapper34.asm"
begin_overlay(64)
include "mappers/mapper64.asm"
begin_overlay(66)
include "mappers/mapper66.asm"
begin_overlay(69)
include "mappers/mapper69.asm"
begin_overlay(71)
include "mappers/mapper71.asm"
begin_overlay(vrc4)
include "mappers/vrc4.asm"
begin_overlay(vrc6)
include "mappers/vrc6.asm"
begin_overlay(vrc7)
include "mappers/vrc7.asm"
begin_overlay(vrc1)
include "mappers/vrc1.asm"
begin_overlay(vrc3)
include "mappers/vrc3.asm"
begin_overlay(bandai)
include "mappers/bandai.asm"
begin_overlay(jaleco18)
include "mappers/jaleco18.asm"
begin_overlay(taito)
include "mappers/taito.asm"
begin_overlay(sunsoft)
include "mappers/sunsoft.asm"
begin_overlay(irem)
include "mappers/irem.asm"
begin_overlay(namco)
include "mappers/namco.asm"
begin_overlay(latches)
include "mappers/latches.asm"
begin_overlay(gtrom)
include "mappers/gtrom.asm"
begin_overlay(action53)
include "mappers/action53.asm"
begin_overlay(chinese)
include "mappers/chinese.asm"
begin_overlay(sachen)
include "mappers/sachen.asm"
begin_overlay(multicart)
include "mappers/multicart.asm"
begin_overlay(asder)
include "mappers/asder.asm"
end_overlay_region()
