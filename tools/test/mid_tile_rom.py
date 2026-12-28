# mid_tile_rom.py OUT: ROMs that change what the background is read from inside a line, one pixel later
# on every line, so that the change hits every step of the fetch of a tile. Compare the picture with
# another emulator.
import os,sys,zlib
out=sys.argv[1]; os.makedirs(out,exist_ok=True)
def store(a,v): return bytes([0xa9,v,0x8d,a&255,a>>8])
def copy(src,pages):                        # to $2007
    b=b'\xa2\x00'
    for p in range(pages):
        s=src+p*256
        b+=bytes([0xbd,s&255,s>>8,0x8d,7,0x20,0xe8,0xd0,0xf7])
    return b
def addr(a): return b'\x2c\x02\x20'+store(0x2006,a>>8)+store(0x2006,a&255)
vblank=b'\x2c\x02\x20\x10\xfb'
def noise(seed,n): return b''.join(zlib.crc32(b'%d %d'%(seed,i)).to_bytes(4,'big') for i in range(n//4))
COLORS=(0x0f,0x16,0x2a,0x30,0x0f,0x12,0x27,0x31,0x0f,0x05,0x19,0x36,0x0f,0x14,0x38,0x3c)
def rom(name,mapper,line,setup=b'',fine=0):
    """line: list of code and numbers, a number is that many cycles to wait"""
    code=bytes([0x78,0xd8,0xa2,0xff,0x9a])+store(0x2000,0)+store(0x2001,0)+setup+vblank*2+addr(0x3f00)
    for v in COLORS: code+=store(0x2007,v)
    code+=addr(0x2000)+copy(0x8000,4)+addr(0x2800)
    if mapper==152: code+=store(0xf080,0x80)        # the other nametable
    code+=copy(0x8400,4)
    if mapper==152: code+=store(0xf000,0)
    frame=0xc000+len(code)
    code+=vblank+addr(0)+store(0x2005,fine)+store(0x2005,0)+store(0x2001,0x0a)
    # 20 lines of vertical blank and a few more
    code+=bytes([0xa0,5,0xa2,0,0xca,0xd0,0xfd,0x88,0xd0,0xf8])
    body=b''; used=5                        # each pass takes 114 cycles, 1/3 more than a line
    for x in line+[None]:
        if x is None: x=114-used; assert x==0 or x>1,(name,x)
        if isinstance(x,int):
            used+=x
            if x%2: body+=b'\x24\x00'; x-=3
            body+=b'\xea'*(x//2)
        else: body+=x[0]; used+=x[1]
    code+=bytes([0xa2,200]); loop=0xc000+len(code); code+=body+b'\xca'
    back=loop-(0xc000+len(code)+2); assert back>=-128
    code+=bytes([0xd0,back&255,0x4c,frame&255,frame>>8])
    prg=bytearray(0x8000); prg[:0x400]=noise(2,0x400); prg[0x400:0x800]=noise(3,0x400)
    prg[0x4000:0x4000+len(code)]=code; prg[0x7ff0]=0x40
    if mapper in (3,152): prg[0x7000:0x7100]=bytes(range(256))    # writes meet the same value in the ROM
    prg[0x7ffa:]=bytes([0xf0,0xff,0,0xc0,0xf0,0xff])
    chr=noise(1,0x2000)+(noise(4,0x2000) if mapper in (3,152) else b'')
    open(f'{out}/mid-{name}.nes','wb').write(bytes([0x4e,0x45,0x53,0x1a,2,len(chr)>>13,mapper<<4&0xf0,mapper&0xf0])+bytes(8)+bytes(prg)+chr)
def w(a,v): return (store(a,v),6)
half=0x7000|0x8000
rom('table',0,[20,w(0x2000,0x10),20,w(0x2000,0)])
rom('bank',3,[20,w(half+1,1),20,w(half,0)])
# one nametable or the other, alone and together with the bank
rom('names',152,[20,w(0xf080,0x80),20,w(0xf000,0)])
rom('names-bank',152,[20,w(0xf081,0x81),20,w(0xf000,0)])
# the second write to $2006 moves the address of the picture at once
rom('address',0,[(b'\x2c\x02\x20',4),w(0x2006,0x18),20,w(0x2006,0x45),20,w(0x2000,0)])
rom('address-page',0,[(b'\x2c\x02\x20',4),w(0x2006,0x2b),20,w(0x2006,0xef),20,w(0x2000,0)])
# the background goes off and on
rom('off',0,[20,w(0x2001,0),40,w(0x2001,0x0a)])
rom('off-shifted',0,[20,w(0x2001,0),40,w(0x2001,0x0a)],fine=5)
