/* RSP programs of the test ROM. Each starts at its own place, works on DMEM parameters and breaks.
   DMEM: 000 parameters and results, 100 buffers. All loops have a limit. */
        .set noreorder
        .set noat
        .section .rsp, "ax"
#define DMA_MEM $0
#define DMA_RAM $1
#define DMA_RD $2
#define DMA_WR $3
#define FULL $5
#define BUSY $6
#define STATUS $4
#define P(n) ((n)*4)($0)
#define FAULT_EVERY 1023

/* 1: DMA, wait with method P2, check first and last word at once.
   P0 rounds, P1 table in RDRAM (16 blocks), P2 method, P3 bytes per DMA, P4 fault on
   results: P8 bad, P9 first poll said ready, P10 longest wait after a bad one, P11 never came, P12 longest wait */
        .globl rsp_dma
rsp_dma:
        lw $8, P(0)
        lw $9, P(1)
        lw $10, P(2)
        lw $11, P(3)
        addiu $12, $11, 0x200-4       /* last word */
        li $13, 0                     /* round */
1:      andi $14, $13, 15
        li $15, 0                     /* block address = table + index * size */
        move $16, $14
2:      beqz $16, 3f
        nop
        addu $15, $15, $11
        b 2b
        addiu $16, $16, -1
3:      addu $15, $15, $9
        sll $17, $14, 16
        lui $18, 0xa500
        or $17, $17, $18              /* expected first word: a5iioooo */
        addiu $18, $11, -4
        or $18, $17, $18              /* expected last word */
        lui $19, 0xdead
        sw $19, 0x200($0)
        sw $19, 0($12)
        li $20, 0x200
        addiu $21, $11, -1
        lw $22, P(4)
        beqz $22, 4f
        andi $22, $13, FAULT_EVERY
        beqz $22, check               /* injected fault: look before the DMA */
        nop
4:      bnez $10, method1
        mtc0 $20, DMA_MEM
        mtc0 $15, DMA_RAM
        mtc0 $21, DMA_RD
/* 0: like the core, poll BUSY */
        mfc0 $23, BUSY
        bnez $23, 5f
        li $24, 0
        lw $25, P(9)
        addiu $25, $25, 1
        sw $25, P(9)
5:      bnez $23, 5b
        mfc0 $23, BUSY
        b check
        nop
method1:
        mtc0 $15, DMA_RAM
        mtc0 $21, DMA_RD
        li $24, 1
        beq $10, $24, 6f
        nop
/* 2: poll the length register until it is back at ff8 */
        li $25, 0x4000
        li $26, 0xff8
7:      mfc0 $23, DMA_RD
        andi $23, $23, 0xff8
        beq $23, $26, check
        addiu $25, $25, -1
        bnez $25, 7b
        nop
        b check
        nop
/* 1: poll the busy and full bits of the status */
6:      mfc0 $23, STATUS
        andi $23, $23, 0x0c
        bnez $23, 6b
        nop
check:
        lw $23, 0x200($0)
        lw $24, 0($12)
        bne $23, $17, bad
        nop
        beq $24, $18, good
        nop
bad:    lw $25, P(8)
        addiu $25, $25, 1
        sw $25, P(8)
        lw $22, P(4)
        beqz $22, 8f
        li $26, 0
        mtc0 $20, DMA_MEM
        mtc0 $15, DMA_RAM
        mtc0 $21, DMA_RD
8:      lw $23, 0x200($0)             /* does it still come? */
        lw $24, 0($12)
        bne $23, $17, 9f
        addiu $26, $26, 1
        beq $24, $18, came
        nop
9:      sltiu $25, $26, 0x4000
        bnez $25, 8b
        nop
        lw $25, P(11)
        addiu $25, $25, 1
        sw $25, P(11)
came:   lw $25, P(10)
        sltu $25, $25, $26
        beqz $25, good
        nop
        sw $26, P(10)
good:   lw $23, P(5)                  /* injected fault: never ends */
        bnez $23, good
        nop
gone:   mfc0 $23, BUSY
        bnez $23, gone
        nop
        addiu $13, $13, 1
        bne $13, $8, 1b
        sw $13, P(13)
        break
        nop

/* 1c: two DMAs, the second queued while the first runs. Results P8 bad first, P9 bad second, P10 second was really queued */
        .globl rsp_queue
rsp_queue:
        lw $8, P(0)
        lw $9, P(1)
        li $13, 0
1:      andi $14, $13, 7
        sll $15, $14, 6               /* two blocks of 32 bytes: table + n * 64 */
        addu $15, $15, $9
        sll $17, $14, 17
        lui $18, 0xa500
        or $17, $17, $18
        lui $18, 1
        or $18, $17, $18
        lui $19, 0xdead
        sw $19, 0x21c($0)
        sw $19, 0x25c($0)
        li $20, 0x200
        li $21, 0x240
        addiu $22, $15, 32
        li $23, 31
2:      mfc0 $24, FULL
        bnez $24, 2b
        nop
        mtc0 $20, DMA_MEM
        mtc0 $15, DMA_RAM
        mtc0 $23, DMA_RD
2:      mfc0 $24, FULL
        bnez $24, 2b
        nop
        lw $25, P(4)
        beqz $25, 3f
        andi $25, $13, FAULT_EVERY
        beqz $25, 4f
        nop
3:      mtc0 $21, DMA_MEM
        mtc0 $22, DMA_RAM
        mtc0 $23, DMA_RD
        mfc0 $24, FULL
        lw $25, P(10)
        beqz $24, 4f
        addiu $25, $25, 1
        sw $25, P(10)
4:      mfc0 $24, BUSY
        bnez $24, 4b
        nop
        lw $24, 0x21c($0)
        ori $25, $17, 0x1c
        beq $24, $25, 5f
        lw $26, P(8)
        addiu $26, $26, 1
        sw $26, P(8)
5:      lw $24, 0x25c($0)
        ori $25, $18, 0x1c
        beq $24, $25, 6f
        lw $26, P(9)
        addiu $26, $26, 1
        sw $26, P(9)
6:      li $24, 200                   /* let everything come to an end */
7:      bnez $24, 7b
        addiu $24, $24, -1
        addiu $13, $13, 1
        bne $13, $8, 1b
        sw $13, P(13)
        break
        nop

/* 2: takes entries like the sound task. P0 ring in RDRAM (16 entries of 32 bytes), P5 number of entries written by the CPU,
   P6 taken. Word 0 and word 7 of an entry hold its number. P7 idle loops before it stops.
   results: P8 bad, P10 longest wait in tries, P11 never came, P12 DMEM was late (right without a new DMA) */
        .globl rsp_take
rsp_take:
        lw $9, P(0)
        lw $13, P(6)
0:      lw $16, P(7)
1:      lw $14, P(5)
        bne $14, $13, 2f
        nop
        bnez $16, 1b
        addiu $16, $16, -1
        break
        nop
2:      addiu $13, $13, 1             /* number of the entry */
        andi $15, $13, 15
        sll $15, $15, 5
        addu $15, $15, $9
        li $20, 0x100
        li $21, 31
        mtc0 $15, DMA_RAM
        mtc0 $20, DMA_MEM
        mtc0 $21, DMA_RD
3:      mfc0 $22, BUSY
        bnez $22, 3b
        nop
        lw $23, 0x100($0)
        lw $24, 0x11c($0)
        bne $23, $13, 4f
        nop
        beq $24, $13, taken
        nop
4:      lw $25, P(8)
        addiu $25, $25, 1
        sw $25, P(8)
        li $26, 40                    /* first wait without a new DMA */
5:      bnez $26, 5b
        addiu $26, $26, -1
        lw $23, 0x100($0)
        lw $24, 0x11c($0)
        bne $23, $13, 6f
        li $26, 0
        bne $24, $13, 6f
        lw $25, P(12)
        addiu $25, $25, 1
        b taken
        sw $25, P(12)
6:      addiu $26, $26, 1
        mtc0 $20, DMA_MEM
        mtc0 $15, DMA_RAM
        mtc0 $21, DMA_RD
7:      mfc0 $22, BUSY
        bnez $22, 7b
        nop
        li $22, 20
7:      bnez $22, 7b
        addiu $22, $22, -1
        lw $23, 0x100($0)
        lw $24, 0x11c($0)
        bne $23, $13, 8f
        nop
        beq $24, $13, 9f
        nop
8:      sltiu $25, $26, 4000
        bnez $25, 6b
        nop
        lw $25, P(11)
        addiu $25, $25, 1
        sw $25, P(11)
9:      lw $25, P(10)
        sltu $25, $25, $26
        beqz $25, taken
        nop
        sw $26, P(10)
taken:  b 0b
        sw $13, P(6)

/* 4: works on its own words of DMEM while the CPU uses others. P0 rounds, P4 fault. result P8 bad */
        .globl rsp_mem
rsp_mem:
        lw $8, P(0)
        li $13, 0
1:      sw $13, 0x300($0)
        lw $14, 0x300($0)
        sh $13, 0x306($0)
        lhu $15, 0x306($0)
        andi $16, $13, 0xffff
        sb $13, 0x30b($0)
        lbu $17, 0x30b($0)
        andi $18, $13, 0xff
        lw $19, P(4)
        beqz $19, 2f
        andi $19, $13, FAULT_EVERY
        bnez $19, 2f
        nop
        addiu $14, $14, 1
2:      bne $14, $13, 3f
        nop
        bne $15, $16, 3f
        nop
        bne $17, $18, 3f
        nop
        lw $19, 0x300($0)
        beq $19, $13, 4f
        nop
3:      lw $20, P(8)
        addiu $20, $20, 1
        sw $20, P(8)
4:      addiu $13, $13, 1
        bne $13, $8, 1b
        sw $13, P(13)
        break
        nop

/* 5: one DMA to RDRAM with length -1, like the sound task after an entry with 0 samples. P0 address */
        .globl rsp_long
rsp_long:
        lw $15, P(0)
        li $20, 0x610
        li $21, -1
        mtc0 $20, DMA_MEM
        mtc0 $15, DMA_RAM
        mtc0 $21, DMA_WR
1:      mfc0 $22, BUSY
        bnez $22, 1b
        nop
        break
        nop
        .globl rsp_end
rsp_end:
