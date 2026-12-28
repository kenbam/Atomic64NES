#!/usr/bin/env python3
"""cpu_time_roms.py OUT: small ROMs that show when an NMI interrupts a field of instructions.
cpu_time_roms.py --read NAME=PICTURE.raw...: reads the numbers from pictures of 256x240, 16 bits.

The two tiles in the corner of the picture are the return address of the NMI, less the start of the field
and in bytes. More bytes mean that less time was taken from the program.

branch-*: an NMI during taken branches. Branches within a page are in the field, each to the next one.
    When the NMI comes in the last two cycles of such a branch, the core runs one more instruction before
    it. MesenCE doesn't: its number is 2 smaller in branch2-0, branch3-2 and branch4-2, and in mixed2-10,
    mixed3-9 and mixed4-9. This is on purpose. The 6502 doesn't look for interrupts in the cycle that a taken
    branch adds, as notes on Visual6502 show for the IRQ. Not proven for the NMI on an NES. Devil Man
    (Japan) counts turns of a loop and so shows the difference.

sample-*: samples play during 900 instructions, then the NMI comes. A DMA for the sample can't stop the
    CPU at a write, it waits and is then one cycle shorter.
"""
import os,struct,sys

def delay(n):
    for a in range(1,200):
        r=n-(7+(a-1)*1284)
        if r<0: break
        for rest in (0,2,3,4,5,6):
            b=r-rest
            if b>0 and b%5==0 and b//5<=256:
                o=bytes([0xa2,a,0xa0,(b//5)&255,0x88,0xd0,0xfd,0xca,0xd0,0xfa])     # ldx ldy dey bne dex bne
                if rest%2: o+=b'\x24\x10'; rest-=3
                return o+b'\xea'*(rest//2)
    raise ValueError(n)

def ppu(address,values):
    code=lda(0x2006,address>>8)+lda(0x2006,address&255)
    for v in values: code+=(b'\xa5'+bytes([v[0]]) if isinstance(v,tuple) else b'\xa9'+bytes([v]))+b'\x8d\x07\x20'
    return code

def lda(address,value): return bytes([0xa9,value,0x8d,address&255,address>>8])

NMI_ON=b'\xad\x02\x20'+lda(0x2000,0x80)

def rom(code,field):
    p=bytearray(code+NMI_ON); start=len(p); p+=field; handler=0x8000+len(p)
    p+=b'\x68\x68\x85\x00\x68\x85\x01'+lda(0x2000,0)            # drop the flags, keep the address
    p+=b'\x2c\x02\x20\x10\xfb'*2
    p+=ppu(0x3f00,[0x0f,0x30,0x30,0x30])+ppu(0x2000,[(0,),(1,)])
    p+=b'\xa9\x00\x8d\x06\x20\x8d\x06\x20\x8d\x05\x20\x8d\x05\x20'+lda(0x2001,0x0a)
    end=0x8000+len(p); p+=b'\x4c'+end.to_bytes(2,'little')
    assert len(p)<0x7ffa
    p+=bytes(0x7ffa-len(p))+handler.to_bytes(2,'little')+b'\x00\x80'+end.to_bytes(2,'little')
    tiles=bytearray(8192)
    for t in range(256):
        for row in range(8): tiles[t*16+row]=255 if t>>row&1 else 0
    return b'NES\x1a\x02\x01\x00'+bytes(9)+bytes(p)+bytes(tiles),start

def roms():
    for frame,cycle in ((2,57165),(3,86946),(4,116727)):
        for name,field,length in (('branch',b'\xd0\x00',3),('mixed',b'\xe6\x10\xc5\x10\xd0\x00',11)):
            for k in range(length):
                yield (f'{name}{frame}-{k}',)+rom(delay(cycle-6010+k),field*(7000//len(field)))
    for name,code,cycles in (('nop',b'\xea'*6,12),('sta',b'\x85\x10'*4,12),('pha',b'\x48\xea'*4,20),
                             ('inc',b'\xe6\x10'*3,15),('stax',b'\x9d\x00\x03'*3,15)):
        for k in range(4):
            play=lda(0x4010,0x4f)+lda(0x4012,0)+b'\x8d\x13\x40'+lda(0x4015,0x10)
            before=b'\x78'+lda(0x4017,0x40)+delay(33000+k)+play+code*900+lda(0x4015,0)
            yield (f'sample-{name}-{k}',)+rom(before+delay(57300-33000-cycles*900-400),b'\xea'*3500)

if sys.argv[1:2]==['--read']:
    starts={name:start for name,_,start in roms()}
    for a in sys.argv[2:]:
        name,path=a.split('=',1); b=open(path,'rb').read()[-122880:]; p=struct.unpack('>61440H',b)
        low,high=(sum((p[row*256+tile*8]!=p[-1])<<row for row in range(8)) for tile in (0,1))
        print(name,low+256*high-0x8000-starts[name])
elif len(sys.argv)==2:
    os.makedirs(sys.argv[1],exist_ok=True)
    for name,data,_ in roms(): open(os.path.join(sys.argv[1],name+'.nes'),'wb').write(data)
else: raise SystemExit(__doc__)
