# vrc7_tables.py: writes src/extra_sound/vrc7_tables.asm
import math
rate=3579545/72/44160       # samples of the chip for one of ours
n=16*rate                   # and for each step of the envelopes
def rows(name,op,v,w):
    s=f'{name}:\n'
    for i in range(0,len(v),w): s+=f'  {op} '+', '.join(str(x) for x in v[i:i+w])+'\n'
    return s
def attack(r):
    h,l=r>>2,r&3
    if h==0: return 65535
    if h<12: f=(15/16)**(n*(4+l)*2**(h-14))
    elif h==15: f=0
    else:
        a,b={12:(1/16,1/8),13:(1/8,1/4),14:(1/4,1/2)}[h]
        f=((1-a)**(1-l/4)*(1-b)**(l/4))**n
    return round(65535*f)
out='// Made by tools/vrc7_tables.py\nalign(4)\n'
out+='// A quarter of a sine wave\n'+rows('quarter_sine','dh',[round(32767*math.sin((i+.5)*math.pi/512)) for i in range(256)],16)
out+='// What is left of the attenuation after 16 samples of the attack, for each rate\n'+rows('attack_table','dh',[attack(r) for r in range(64)],8)
out+='// Volume for 16 steps of 0.375 dB\n'+rows('volume_table','dh',[round(32752*2**(-i/16)) for i in range(16)],8)
out+='// Steps of 0.375 dB / 2^20 that rate 0 to 3 add in 16 samples\n'+rows('decay_table','dh',[round((4+l)*2**-16*2**20*n) for l in range(4)],4)
out+='align(4)\n'
open('src/extra_sound/vrc7_tables.asm','w',newline='').write(out)
