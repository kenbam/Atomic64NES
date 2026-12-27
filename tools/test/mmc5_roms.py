# mmc5_roms.py OUT: small ROMs for the CHR banks and the split screen of the MMC5. Compare the
# pictures with another emulator. mmc5-chr.nes prints which bank each read of $2007 came from.
import os,sys,zlib
out=sys.argv[1]; os.makedirs(out,exist_ok=True)
def lda(a,v): return bytes([0xa9,v,0x8d,a&255,a>>8])
def copy(src,dst,pages):                    # to a fixed register if dst is below $4000
    b=b'\xa2\x00'
    for p in range(pages):
        s=src+p*256; d=dst if dst<0x4000 else dst+p*256
        b+=bytes([0xbd,s&255,s>>8,0x8d if dst<0x4000 else 0x9d,d&255,d>>8,0xe8,0xd0,0xf7])
    return b
def addr(a): return b'\x2c\x02\x20'+lda(0x2006,a>>8)+lda(0x2006,a&255)
vblank=b'\x2c\x02\x20\x10\xfb'
start=bytes([0x78,0xd8,0xa2,0xff,0x9a])+lda(0x2000,0)+lda(0x2001,0)+vblank*2
for a,v in ((0x5100,3),(0x5101,3),(0x5102,2),(0x5103,1),(0x5104,2),(0x5105,0x44),(0x5113,0),(0x5114,0x80),(0x5115,0x81),(0x5116,0x82),(0x5130,0),(0x5200,0),(0x5204,0)):
    start+=lda(a,v)
start+=addr(0x3f00)
for v in (0x0f,0x16,0x2a,0x30,0x0f,0x12,0x27,0x31,0x0f,0x05,0x19,0x36,0x0f,0x14,0x38,0x3c): start+=lda(0x2007,v)
def rom(name,code,data,chrrom):
    code=start+code; loop=0xe000+len(code); code+=bytes([0x4c,loop&255,loop>>8])
    assert len(code)<0x1ff0
    last=bytearray(0x2000); last[:len(code)]=code; last[0x1ff0]=0x40
    last[0x1ffa:]=bytes([0xf0,0xff,0,0xe0,0xf0,0xff])
    h=bytes([0x4e,0x45,0x53,0x1a,2,len(chrrom)//0x2000,0x50,0x08,0,0,0x07,0,0,0,0,0])
    open(f'{out}/{name}.nes','wb').write(h+data.ljust(0x6000,b'\0')+bytes(last)+chrrom)
def noise(seed,n): return b''.join(zlib.crc32(b'%d %d'%(seed,i)).to_bytes(4,'big') for i in range(n//4))
def banks(first,last): return b''.join(lda(a,first+i) for i,a in enumerate(range(0x5120,0x5128))),b''.join(lda(a,last+i) for i,a in enumerate(range(0x5128,0x512c)))

# Digits as tiles 0 to 15, everything else blank. From bank $40 on each byte is the number of its bank.
# Five rows of three pixels for each digit
glyphs='75557 26227 71747 71717 55711 74717 74757 71222 75757 75717 75755 65656 74447 65556 74647 74644'.split()
font=bytearray(0x1000)
for d,g in enumerate(glyphs):
    for y,r in enumerate(g): font[d*16+y+1]=int(r,8)<<4
for t in range(16,256): font[t*16:t*16+16]=bytes(16)
chrrom=bytes(font)+bytes(0xf000)+b''.join(bytes([b])*0x400 for b in range(0x40,0x80))
A,B=banks(0x40,0x50); small=lda(0x2000,0); tall=lda(0x2000,0x20)
def read(n):                                # keeps $0010 and $1010 at $00+n
    b=b''
    for i,a in enumerate((0x0010,0x1010)): b+=addr(a)+b'\xad\x07\x20\xad\x07\x20'+bytes([0x85,n*2+i])
    return b
cases=[small+B+A,small+A+B,tall+B+A,tall+A+B,tall+A+B+small,tall+A+B+small+tall,small+A+B+tall,tall+B+A+small,tall+B+A+small+tall,small+B+A+tall]
code=b''.join(c+read(i) for i,c in enumerate(cases))
Z,Y=banks(0,0); code+=small+Y+Z+addr(0x2000)+copy(0x8000,0x2007,4)
for i in range(len(cases)):
    code+=addr(0x2082+i*0x40)
    for v in (2*i,2*i+1): code+=bytes([0xa5,v,0x4a,0x4a,0x4a,0x4a,0x8d,7,0x20,0xa5,v,0x29,15,0x8d,7,0x20])+lda(0x2007,16)
code+=addr(0)+lda(0x2005,0)+lda(0x2005,0)+vblank+lda(0x2001,0x0a)
rom('mmc5-chr',code,bytes([16])*0x3c0+bytes(64),chrrom)

# Which set the background uses, for each size of the sprites and each order of the writes
noisy=noise(1,0x20000); page=noise(2,0x400)
for size,sn in ((small,'small'),(tall,'tall')):
    for order,on in ((lambda a,b:b+a,'a'),(lambda a,b:a+b,'b')):
        rom(f'mmc5-bg-{sn}-{on}',size+order(*banks(0x20,0x30))+addr(0x2000)+copy(0x8000,0x2007,4)+lda(0x2005,0)*2+vblank+lda(0x2001,0x0a),page,noisy)

# The split: control, scroll, bank, mode of the extra RAM, horizontal and vertical scroll
def split(name,ctrl,scroll,bank,mode=0,x=0,y=0,more=b'',size=tall):
    code=size+b''.join(banks(0x20,0x30))+addr(0x2000)+copy(0x8000,0x2007,4)+addr(0x2400)+copy(0x8400,0x2007,4)+copy(0x8800,0x5c00,4)
    code+=vblank+lda(0x5104,mode)+lda(0x5200,ctrl)+lda(0x5201,scroll)+lda(0x5202,bank)+addr(0)+lda(0x2005,x)+lda(0x2005,y)+lda(0x2001,0x0a)+more
    rom('mmc5-split-'+name,code,page+noise(3,0x400)+noise(4,0x400),noisy)
split('left',0x88,0,5); split('right',0xd4,0,5); split('all',0xc0,0,6); split('none',0x80,0,6); split('wide',0x9f,0,6)
for s in (1,13,100,239,240,247,255): split(f'scroll{s}',0x8c,s,5)
split('fine',0x89,20,7,x=3); split('coarse',0xc9,20,7,x=77,y=33); split('ext',0x8b,50,7,mode=1,x=8); split('mode2',0x8b,50,7,mode=2)
split('small',0x8b,9,7,size=small); split('banks',0x8b,9,0x47)
