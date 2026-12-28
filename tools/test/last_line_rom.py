# last_line_rom.py OUT: two ROMs that change colors only in the second half of line 239, once per frame.
# `mask` changes the emphasis bits and grayscale while the picture is on, `color` the background color
# while it is off. The next frame has to start with the new color. NTSC only.
import os,sys,zlib
out=sys.argv[1]; os.makedirs(out,exist_ok=True)
def lda(a,v): return bytes([0xa9,v,0x8d,a&255,a>>8])
def addr(a): return b'\x2c\x02\x20'+lda(0x2006,a>>8)+lda(0x2006,a&255)
vblank=b'\x2c\x02\x20\x10\xfb'
def noise(seed,n): return b''.join(zlib.crc32(b'%d %d'%(seed,i)).to_bytes(4,'big') for i in range(n//4))
def rom(name,register,values,mask,start):
    """start: code for each vertical blank, not longer than 60 cycles"""
    code=bytes([0x78,0xd8,0xa2,0xff,0x9a])+lda(0x2000,0)+lda(0x2001,0)+vblank*2+addr(0x3f00)
    for v in (0x21,0x16,0x2a,0x30)*4: code+=lda(0x2007,v)
    code+=addr(0x2000)+bytes([0xa2,0])
    for p in range(4): code+=bytes([0xbd,0,0x80+p,0x8d,7,0x20,0xe8,0xd0,0xf7])
    code+=addr(0)+lda(0x2005,0)+lda(0x2005,0)+bytes([0xa9,0,0x85,0])+vblank+lda(0x2001,mask)
    frame=0xc000+len(code)
    code+=vblank                            # 29617 cycles to line 239, about dot 190
    body=start+bytes([0xe6,0,0xa5,0,0x29,3,0xaa,0xbd,0,0x90])   # INC 0, LDA 0, AND #3, TAX, LDA $9000,X
    used=6+cycles(start)+5+3+2+2+4
    wait=29617-used-3
    n=(wait-20)//1286; wait-=n*1286+1       # LDY #n; LDX #0; DEX; BNE; DEY; BNE
    code+=body+bytes([0xa0,n,0xa2,0,0xca,0xd0,0xfd,0x88,0xd0,0xf8])
    while wait>10: k=min((wait-1)//5,200); code+=bytes([0xa2,k,0xca,0xd0,0xfd]); wait-=5*k+1
    code+=b'\xea'*(wait//2)
    code+=bytes([0x8d,register&255,register>>8,0x4c,frame&255,frame>>8])
    prg=bytearray(0x8000); prg[:0x400]=noise(2,0x400); prg[0x1000:0x1004]=bytes(values); prg[0x4000:0x4000+len(code)]=code; prg[0x7ff0]=0x40
    prg[0x7ffa:]=bytes([0xf0,0xff,0,0xc0,0xf0,0xff])
    open(f'{out}/last-line-{name}.nes','wb').write(bytes([0x4e,0x45,0x53,0x1a,2,1,0,0])+bytes(8)+bytes(prg)+noise(1,0x2000))
def cycles(code): return {0:0,13:16}[len(code)]
rom('mask',0x2001,(0x0a,0x2a,0x4b,0x8a),0x0a,b'')
rom('color',0x2007,(0x21,0x16,0x2a,0x30),0,addr(0x3f00))
