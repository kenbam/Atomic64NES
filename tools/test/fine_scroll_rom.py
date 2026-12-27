# fine_scroll_rom.py OUT: a ROM that changes the fine scroll inside a line, once or more, at
# another pixel on every line. Compare the picture with another emulator.
import os,sys,zlib
out=sys.argv[1]; os.makedirs(out,exist_ok=True)
def lda(a,v): return bytes([0xa9,v,0x8d,a&255,a>>8])
def copy(src,pages):                        # to $2007
    b=b'\xa2\x00'
    for p in range(pages):
        s=src+p*256
        b+=bytes([0xbd,s&255,s>>8,0x8d,7,0x20,0xe8,0xd0,0xf7])
    return b
def addr(a): return b'\x2c\x02\x20'+lda(0x2006,a>>8)+lda(0x2006,a&255)
vblank=b'\x2c\x02\x20\x10\xfb'
def noise(seed,n): return b''.join(zlib.crc32(b'%d %d'%(seed,i)).to_bytes(4,'big') for i in range(n//4))
page=noise(2,0x400)
def rom(name,first,writes):
    """first: fine scroll at the start of a line; writes: (cycles to wait, fine scroll)"""
    code=bytes([0x78,0xd8,0xa2,0xff,0x9a])+lda(0x2000,0)+lda(0x2001,0)+vblank*2+addr(0x3f00)
    for v in (0x0f,0x16,0x2a,0x30,0x0f,0x12,0x27,0x31,0x0f,0x05,0x19,0x36,0x0f,0x14,0x38,0x3c): code+=lda(0x2007,v)
    code+=addr(0x2000)+copy(0x8000,4)+addr(0)
    frame=0xc000+len(code)
    code+=vblank+b'\x2c\x02\x20'+lda(0x2005,first)+lda(0x2005,0)+lda(0x2001,0x0a)
    # 20 lines of vertical blank and a few more
    code+=bytes([0xa0,5,0xa2,0,0xca,0xd0,0xfd,0x88,0xd0,0xf8])
    body=b'\x2c\x02\x20'                    # each pass takes 114 cycles or 1/3 more than a line
    used=4
    for wait,v in writes:
        assert wait>=0 and wait%2==0
        body+=b'\xea'*(wait//2)+bytes([0xa9,v,0x8d,5,0x20,0x8d,5,0x20]); used+=wait+10
    body+=bytes([0xa9,first,0x8d,5,0x20,0x8d,5,0x20]); used+=10
    rest=114-used-5; assert rest>=0 and rest%2==0 or rest>=3,rest
    if rest%2: body+=b'\x24\x00'; rest-=3
    body+=b'\xea'*(rest//2)
    code+=bytes([0xa2,200]); loop=0xc000+len(code)
    code+=body+b'\xca'; back=loop-(0xc000+len(code)+2)
    code+=bytes([0xd0,back&255]) if back>=-128 else None
    code+=bytes([0x4c,frame&255,frame>>8])
    prg=bytearray(0x8000); prg[:0x400]=page; prg[0x4000:0x4000+len(code)]=code; prg[0x7ff0]=0x40
    prg[0x7ffa:]=bytes([0xf0,0xff,0,0xc0,0xf0,0xff])
    open(f'{out}/fine-{name}.nes','wb').write(bytes([0x4e,0x45,0x53,0x1a,2,1,0,0])+bytes(8)+bytes(prg)+noise(1,0x2000))
rom('none',3,[])
rom('left',0,[(20,5)]); rom('right',6,[(20,1)]); rom('late',2,[(66,7)]); rom('early',7,[(4,0)])
rom('two',0,[(16,3),(20,6)]); rom('many',0,[(4,3),(2,7),(2,1),(2,4),(2,2)])
