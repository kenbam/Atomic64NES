# Does the RSP get its sound entries?

The core hands each sound entry to the RSP through RDRAM, and the RSP fetches it with a DMA. This program checks every step of that by itself. A build with `TEST_AT` starts it before the game, and A on its page starts the game.

Each line shows the number of tries, how many of them were wrong, the longest wait until the right data came after a wrong try (in polls), and a verdict:

- `ok`: every try was right.
- `BAD`: some were wrong, but the data came later.
- `NEVER`: at least once the data did not come at all.
- `time limit`: the check did not end by itself. The next one goes on.
- `NONE`: no try was made.
- `info`: some were wrong, as on the original N64. Only 06 can say this. The core does not wait that way.

What the lines check:

1. 01 to 04: is the data there as soon as `DMA_BUSY` is 0? Alone, while the CPU reads RDRAM, while it reads DMEM, and with large blocks.
2. 05 and 06: the same with the busy bits of the status register, and with the length register. The length register says too early that the DMA is over: on the original N64, 79,000 of 100,000 tries looked too soon, and the data was there one poll later. 06 is only there to compare consoles.
3. 07: a second DMA queued while the first runs.
4. 08 to 10: an entry from the CPU, written like the core does it, while the RSP runs, with a new start for each entry, and written without the cache.
5. 11 and 12: is a line in RDRAM right after the write-back of the cache, with and without `create dirty exclusive`?
6. 13: the CPU and the RSP use DMEM at the same time.
7. 14: a DMA with length -1. Below it: how many bytes it wrote, and up to where. Wrong means that program code of the RSP got into RDRAM.

`READY AT ONCE` counts for 01 to 04 how often the first poll already said that the DMA was over. `REALLY QUEUED` counts the DMAs in 07 that had to wait for the one before, and `LATE` the entries in 08 to 10 that arrived without a second DMA. When a wait for the hardware takes longer than a second, the program stops with `STOPPED: WAIT IN LINE` and the line in `main.c`.

In the game, L + R + Z shows the counters of the check in the core, in hexadecimal: `ENTRIES` is all sound entries, `LATE` the ones that arrived a moment later, `AGAIN` the ones that needed another DMA, `LOST` the ones that never came, `ZERO` the ones without samples, and `TRIES` the most tries for one entry.
