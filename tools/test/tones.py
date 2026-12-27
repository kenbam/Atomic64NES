# tones.py OUT: small ROMs that write some sound registers and stop. The names say which board and
# what plays. Compare the level with `...-apu`, a pulse wave of the NES at volume 15 and 440 Hz.
import os,sys
out=sys.argv[1]; os.makedirs(out,exist_ok=True)
def rom(name,mapper,writes,sub=0,prg=2):
    code=bytes([0x78,0xd8,0xa2,0xff,0x9a])
    for a,v in writes: code+=bytes([0xa9,v,0x8d,a&255,a>>8])
    code+=b'\xea'; loop=0xe000+len(code); code+=bytes([0x4c,loop&255,loop>>8])
    bank=bytearray(0x2000); bank[:len(code)]=code; bank[0x1ff0]=0x40
    bank[0x1ffa:]=bytes([0xf0,0xff,0,0xe0,0xf0,0xff])
    body=bytes(0x4000*prg-0x2000)+bytes(bank)
    h=bytes([0x4e,0x45,0x53,0x1a,prg,1,(mapper&15)<<4,(mapper&0xf0)|8,sub<<4,0,0,0,0,0,0,0])
    open(f'{out}/{name}.nes','wb').write(h+body+bytes(0x2000))
apu=[(0x4015,1),(0x4000,0xbf),(0x4001,8),(0x4002,0xfd),(0x4003,0)]  # 440 Hz, volume 15
quiet=[(0x4015,0)]
sets={
 'vrc6':(24,{'apu':apu,'pulse':quiet+[(0x9003,0),(0x9000,0x7f),(0x9001,0xfd),(0x9002,0x80)],
             'saw':quiet+[(0x9003,0),(0xb000,42),(0xb001,0x21),(0xb002,0x81)]}),
 'n163':(19,{'apu':apu}),
 '5b':(69,{'apu':apu}),
 'mmc5':(5,{'apu':apu,'pulse':quiet+[(0x5015,1),(0x5000,0xbf),(0x5002,0xfd),(0x5003,0)],'pcm':quiet+[(0x5010,0),(0x5011,255)]}),
}
def n163(ch,vol=15):
    w=[(0xe000,0),(0xf800,0x80)]+[(0x4800,0xff if i<8 else 0) for i in range(16)]+[(0xf800,0xc0)]
    for c in range(8):
        on=c>=8-ch
        f=int(440*15*ch*65536*32/1789773) if on else 0
        w+=[(0x4800,x) for x in (f&255,0,f>>8&255,0,0xe0|(f>>16&3),0,0,(vol if on else 0)|((ch-1)<<4 if c==7 else 0))]
    return quiet+w
for c in (1,4,8): sets['n163'][1][f'ch{c}']=n163(c)
def s5b(v,r): return quiet+[x for k,d in r+[(8,v)] for x in ((0xc000,k),(0xe000,d))]
t=[(0,0x7f),(1,0),(7,0x3e)]
for v in (15,12,8): sets['5b'][1][f'vol{v}']=s5b(v,t)
sets['5b'][1]['noise']=s5b(12,[(6,8),(7,0x37)]); sets['5b'][1]['env']=s5b(16,[(7,0x3f),(11,0),(12,1),(13,14)])
# Instrument, volume (0 is loud), instrument 0 from the first 8 values, octave, extra bits like sustain
def vrc7(inst,vol=0,own=(),fnum=290,octave=4):
    w=quiet+[(0xe000,0)]
    for r,v in list(enumerate(own))+[(0x10,fnum&255),(0x30,inst<<4|vol),(0x20,0x10|octave<<1|fnum>>8)]: w+=[(0x9010,r),(0x9030,v)]
    return w
sets['vrc7']=(85,{'apu':apu})
for i in range(1,16): sets['vrc7'][1][f'inst{i:02}']=vrc7(i)
sine=(0x20,0x20,0x3f,0,0,0xf0,0,0)          # the carrier alone
sets['vrc7'][1]['sine']=vrc7(0,0,sine); sets['vrc7'][1]['sine-vol4']=vrc7(0,4,sine)
sets['vrc7'][1]['half']=vrc7(0,0,(0x20,0x20,0x3f,0x10,0,0xf0,0,0))
sets['vrc7'][1]['feedback']=vrc7(0,0,(0x20,0x20,0x10,7,0xf0,0xf0,0,0))
for k in range(4): sets['vrc7'][1][f'ksl{k}']=vrc7(0,0,(0x20,0x20,0x3f,k<<6,0,0xf0,0,0),145,5)
for c,(m,d) in sets.items():
    for n,w in d.items():
        rom(f'{c}-{n}',m,w)
for s in (3,4,5): rom(f'n163-ch1-sub{s}',19,n163(1),s)
