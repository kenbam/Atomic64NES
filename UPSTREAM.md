# Where this core comes from

The base of Atomic64 NES is [Neon64 2.0](https://github.com/hcs64/neon64v2) by Adam Gashlin (hcs), ISC license, at commit `a0d110fe473f8d2a18741658a2b9fddc03259fa9` (January 5, 2025). The full history is kept. The license stays ISC, so no GPL code goes into the core.

Pull requests that upstream had already merged: mapper 11 by sp1187, mapper 34 by ddp34.

## Forks read

| Fork | What it adds | Taken |
| --- | --- | --- |
| forkymcforkface, `e90c9599f8d3` | Return to the flashcart menu from a button combination | Not yet. The idea is good, and the code depends on addresses of one menu |
| DigiDwrf | Windows builds of the tools | No, prebuilt programs |
| Laggamer2005, `patch-1` | A change in the checksum tool | No, not needed |
| Killertamagotchi, `phosphoros-igr` | Return to another menu | No |

## Other sources

| Project | Author | License | Version | Used for |
| --- | --- | --- | --- | --- |
| [emu2413](https://github.com/digital-sound-antiques/emu2413) | Mitsutaka Okazaki | MIT, in `docs/licenses/emu2413.txt` | 1.7.1, `cfcf0386c8bc1eba283cd032c5e27e75ee10d94d` | How the FM sound of the VRC7 works, and its instruments, which Nuke.YKT read out of the chip. The code here is new |

## Tools for the build only

Neither ends up in the ROM.

| Tool | Author | License | Version |
| --- | --- | --- | --- |
| bass | byuu, fork by ARM9 | GPLv3 | `1d8cb37f40e6c9ffad4a11b2eab68852092226ae` |
| chksum64.c | Andreas Sterbenz, GPLv2 or later | in `tools/` |

The unchanged base builds to the same file every time: `d05add254f0aff018abd6a45c4c1bdd0eaef0b7e57f65372f905eac02f1e965c`.

## Tests

`tools/test/matrix.py` runs the ROMs of [nes-test-roms](https://github.com/christopherpow/nes-test-roms), commit `95d8f621ae55cee0d09b91519a8989ae0e64753b`. That collection states no license, so its files are not part of this repository.
