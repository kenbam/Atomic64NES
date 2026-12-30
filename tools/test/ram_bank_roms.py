# ram_bank_roms.py OUT: ROMs for boards with 16K or 32K of RAM: SOROM, SXROM and EWROM. Each shows one byte
# from every bank, counts them up by 1, 2, 3 and 4, writes them back and shows them again. The banks work when
# the bytes stay apart, and saving works when the first line is the second line of the run before.
import os,sys
out=sys.argv[1]; os.makedirs(out,exist_ok=True)
lda=lambda a,v: bytes([0xa9,v,0x8d,a&255,a>>8])
glyphs='75557 26227 71747 71717 55711 74717 74757 71222 75757 75717 75755 65656 74447 65556 74647 74644'.split()
def serial(a,v): return b''.join(lda(a,v>>i&1) for i in range(5))      # a register of the MMC1
def rom(name,mapper,size,switch,banks,start=b''):
    org=0xe000; code=bytes([0x78,0xd8,0xa2,0xff,0x9a])+lda(0x2000,0)+lda(0x2001,0)+start+b'\x2c\x02\x20\x10\xfb'*2
    def addr(a): return b'\x2c\x02\x20'+lda(0x2006,a>>8)+lda(0x2006,a&255)
    code+=addr(0)+b'\xa2\x00\xbd\x00\xf0\x8d\x07\x20\xe8\xd0\xf7'+addr(0x100)+bytes([0xa9,0,0xa8,0xa2,0x0f,0x8d,7,0x20,0xc8,0xd0,0xfa,0xca,0xd0,0xf7])
    code+=addr(0x2000)+bytes([0xa9,16,0xa0,0,0xa2,4,0x8d,7,0x20,0xc8,0xd0,0xfa,0xca,0xd0,0xf7])+addr(0x23c0)+bytes([0xa9,0,0xa2,64,0x8d,7,0x20,0xca,0xd0,0xfa])
    code+=addr(0x3f00)+lda(0x2007,0x0f)+lda(0x2007,0x30)*3
    def read(zp): return b''.join(switch(b)+bytes([0xad,0x23,0x71,0x85,zp+b]) for b in range(banks))
    code+=read(0x30)+b''.join(switch(b)+bytes([0xa5,0x30+b,0x18,0x69,b+1,0x8d,0x23,0x71]) for b in range(banks))+read(0x50)
    def show(zp,a):
        return addr(a)+b''.join(bytes([0xa5,zp+i,0x4a,0x4a,0x4a,0x4a,0x8d,7,0x20,0xa5,zp+i,0x29,15,0x8d,7,0x20])+lda(0x2007,16) for i in range(banks))
    code+=show(0x30,0x2084)+show(0x50,0x20c4)+addr(0)+lda(0x2005,0)*2+b'\x2c\x02\x20\x10\xfb'+lda(0x2001,0x0a)
    loop=org+len(code); code+=bytes([0x4c,loop&255,loop>>8]); assert len(code)<0x1000
    last=bytearray(0x2000); last[:len(code)]=code
    for d,g in enumerate(glyphs):
        for y,r in enumerate(g): last[0x1000+d*16+y+1]=int(r,8)<<4
    last[0x1ff0]=0x40; last[0x1ffa:]=bytes([0xf0,0xff,0,0xe0,0xf0,0xff])
    prg=bytearray(b'\xff'*(size*1024))
    for end in range(0x40000,len(prg)+1,0x40000): prg[end-0x2000:end]=last   # 512K switch with the RAM
    h=bytes([0x4e,0x45,0x53,0x1a,size//16,0,(mapper&15)<<4|2,mapper&0xf0|8,0,0,{2:0x77,4:0x90}[banks],7,0,0,0,0])
    open(f'{out}/{name}.nes','wb').write(h+prg)
mmc1=lda(0x8000,0x80)+serial(0x8000,0x0e)
rom('ram-sorom',1,256,lambda b: serial(0xa000,b<<3),2,mmc1)
rom('ram-sxrom',1,512,lambda b: serial(0xa000,b<<2),4,mmc1)
rom('ram-sxrom-4k',1,256,lambda b: serial(0xa000,b<<2)+serial(0xc000,b<<2),4,lda(0x8000,0x80)+serial(0x8000,0x1e))
rom('ram-ewrom',5,256,lambda b: lda(0x5113,b),4,lda(0x5102,2)+lda(0x5103,1)+lda(0x5117,0xff))
