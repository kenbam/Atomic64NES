# check_memory.py LIST SYMBOLS DIR: refuses a build in which two blocks of memory overlap. LIST is the output of the assembler with
# the lines from the macro memory() (src/lib/bss.inc), SYMBOLS its symbol file, DIR the source.
# A use "region/part" may overlap other parts of the same region, because only one part is loaded at a time. "alone" may not
# overlap anything. "region/all" is the room kept free for all parts.
import pathlib,re,sys
blocks=[]
for line in pathlib.Path(sys.argv[1]).read_text(errors='replace').split('\n'):
    word=line.split()
    if word[:1]==['memory']:
        name,use,start,size=word[1:]; start=int(start)&0x1fffffff
        if int(size): blocks.append((start,start+int(size),name,use))
if not blocks: sys.exit('check_memory: no list of memory')
symbols=[]
for line in pathlib.Path(sys.argv[2]).read_text(errors='replace').split('\n'):
    found=re.match(r'([0-9a-fA-F]{8}) (\S+)',line)
    if found: symbols.append((int(found[1],16)&0x1fffffff,found[2]))
def inside(low,high):
    names=[n for a,n in symbols if low<=a<high]
    return ', '.join(names[:12]) or 'no labels'
bad=0
# The room for overlays lies inside the resident code
rooms=sorted(b for b in blocks if b[2]=='room')
for whole in [b for b in blocks if b[2]=='resident_code']:
    blocks.remove(whole); start,end,name,use=whole
    for r in rooms:
        if start<=r[0]<end: blocks.append((start,r[0],name,use)); start=r[1]
    blocks.append((start,end,name,use))
lab=any(b[2]=='lab_block_8mb' for b in blocks)
blocks.sort()
for i,(start,end,name,use) in enumerate(blocks):
    for start2,end2,name2,use2 in blocks[i+1:]:
        if start2>=end: break
        region,_,part=use.partition('/'); region2,_,part2=use2.partition('/')
        if part and region==region2 and part!=part2: continue
        low,high=start2,min(end,end2)
        print(f'{0x80000000+low:x}-{0x80000000+high-1:x}: {name} ({use}) and {name2} ({use2}) share memory: {inside(low,high)}'); bad=1
FIXED=re.compile(r"(?:constant\s+(\w+)\(|\bbase\s+)(0x[8a]0[0-7][0-9a-f]'?[0-9a-f]{4})\b",re.I)
for path in sorted(pathlib.Path(sys.argv[3]).rglob('*')):
    if path.suffix not in ('.asm','.inc') or path.name=='lab_block.inc': continue
    for number,line in enumerate(path.read_text(encoding='utf-8',errors='replace').split('\n'),1):
        for found in FIXED.finditer(line.split('//')[0]):
            address=int(found[2].replace("'",''),16)&0x1fffffff
            if address>=0x400 and (lab or 'only in lab builds' not in line) and not any(a<=address<b for a,b,_,_ in blocks):
                print(f'{path}:{number}: {found[1] or "base"} is not in src/memory_list.asm'); bad=1
sys.exit(bad)
