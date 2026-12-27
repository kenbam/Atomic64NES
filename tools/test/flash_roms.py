# flash_roms.py OUT: a ROM for UNROM 512 and one for GTROM that saves in its own flash. It shows eight
# bytes from the flash, writes eight new ones, each start one higher, and shows those. A save works
# when the first line is the second line of the run before.
import os,sys
out=sys.argv[1]; os.makedirs(out,exist_ok=True)
lda=lambda a,v: bytes([0xa9,v,0x8d,a&255,a>>8])
glyphs='75557 26227 71747 71717 55711 74717 74757 71222 75757 75717 75755 65656 74447 65556 74647 74644'.split()
def rom(name,mapper,bank,window,bankreg,cmd5,cmd2):
    # The bank to write to, then the value
    def w(b,a,v=None,zp=None):
        s=lda(bankreg,b) if bankreg==0xc000 else b''
        return s+(bytes([0xa9,v]) if zp is None else bytes([0xa5,zp]))+bytes([0x8d,a&255,a>>8])
    steps=[w(1,cmd5,0xaa),w(0,cmd2,0x55)]
    ram=b''.join(steps)+w(1,cmd5,0x80)+b''.join(steps)+w(bank,window,0x30)
    ram+=bytes([0xad,window&255,window>>8,0xc9,0xff,0xd0,0xf9])                          # until it is erased
    for i in range(8): ram+=b''.join(steps)+w(1,cmd5,0xa0)+w(bank,window+i,zp=0x40+i)
    ram+=b'\x60'; assert len(ram)<0x300,len(ram)
    code=bytes([0x78,0xd8,0xa2,0xff,0x9a])+lda(0x2000,0)+lda(0x2001,0)+b'\x2c\x02\x20\x10\xfb'*2
    org=0xe000
    def addr(a): return b'\x2c\x02\x20'+lda(0x2006,a>>8)+lda(0x2006,a&255)
    def copy(src,dst,pages):
        b=b'\xa2\x00'
        for p in range(pages):
            s=src+p*256; d=dst if dst>=0x2000 else dst+p*256
            b+=bytes([0xbd,s&255,s>>8,0x8d if dst>=0x2000 else 0x9d,d&255,d>>8,0xe8,0xd0,0xf7])
        return b
    font=0xf000; code+=addr(0)+copy(font,0x2007,1)+addr(0x100)+bytes([0xa9,0,0xa8,0xa2,0x0f,0x8d,7,0x20,0xc8,0xd0,0xfa,0xca,0xd0,0xf7])
    code+=addr(0x2000)+bytes([0xa9,16,0xa0,0,0xa2,4,0x8d,7,0x20,0xc8,0xd0,0xfa,0xca,0xd0,0xf7])+addr(0x23c0)+bytes([0xa9,0,0xa2,64,0x8d,7,0x20,0xca,0xd0,0xfa])
    code+=addr(0x3f00)+lda(0x2007,0x0f)+lda(0x2007,0x30)*3+copy(0xf100,0x200,3)
    def read(zp): return lda(bankreg,bank)+bytes([0xa2,7,0xbd,window&255,window>>8,0x95,zp,0xca,0x10,0xf8])
    code+=read(0x30)
    for i in range(8): code+=bytes([0xa5,0x30,0x18,0x69,1+i*17,0x85,0x40+i])
    def show(zp,a):
        b=addr(a)
        for i in range(8): b+=bytes([0xa5,zp+i,0x4a,0x4a,0x4a,0x4a,0x8d,7,0x20,0xa5,zp+i,0x29,15,0x8d,7,0x20])+lda(0x2007,16)
        return b
    code+=show(0x30,0x2084)+b'\x20\x00\x02'+read(0x50)+show(0x50,0x20c4)+addr(0)+lda(0x2005,0)*2+b'\x2c\x02\x20\x10\xfb'+lda(0x2001,0x0a)
    loop=org+len(code); code+=bytes([0x4c,loop&255,loop>>8]); assert len(code)<0x1000
    last=bytearray(0x2000); last[:len(code)]=code
    for d,g in enumerate(glyphs):
        for y,r in enumerate(g): last[0x1000+d*16+y+1]=int(r,8)<<4
    last[0x1100:0x1100+len(ram)]=ram; last[0x1ff0]=0x40; last[0x1ffa:]=bytes([0xf0,0xff,0,0xe0,0xf0,0xff])
    prg=bytearray(b'\xff'*0x80000); prg[-0x2000:]=last
    if mapper==111:                             # it switches everything, so each bank needs the code
        for b in range(16): prg[b*0x8000+0x6000:b*0x8000+0x8000]=last
    h=bytes([0x4e,0x45,0x53,0x1a,32,0,(mapper&15)<<4|3,mapper&0xf0|8,0,0,0,9,0,0,0,0])
    open(f'{out}/{name}.nes','wb').write(h+prg)
rom('flash-unrom512',30,30,0xb000,0xc000,0x9555,0xaaaa)
rom('flash-gtrom',111,14,0x9000,0x5000,0xd555,0xaaaa)
