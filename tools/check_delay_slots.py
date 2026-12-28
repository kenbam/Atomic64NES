# check_delay_slots.py DIR: refuses `la` and `li` after a branch or a jump. They are two instructions, and only the first one
# sits in the delay slot, so the place that is jumped to gets half an address.
# Where that place doesn't use the register, write `// half after the jump` behind the instruction.
# Also refuses to save ra after a call: the call has already replaced it.
import pathlib,re,sys
JUMP=re.compile(r'\s*(b(eq|ne|lez|gtz|ltz|gez)(z|l|al|zl|all)*|j|jal|jr|jalr)\s')
CALL=re.compile(r'\s*(jal|jalr|b\w*al)\s')
SAVE=re.compile(r'\s*s[wd]\s+ra\s*,')
LOAD=re.compile(r'\s*(la|li)\s+\w+\s*,')
bad=0
for path in sorted(pathlib.Path(sys.argv[1]).rglob('*.asm')):
    jump=''
    for number,line in enumerate(path.read_text(encoding='utf-8',errors='replace').split('\n'),1):
        code=line.split('//')[0].lstrip('-;+').rstrip()
        if not code.strip(): continue
        if jump and LOAD.match(' '+code) and 'half after the jump' not in line:
            print(f'{path}:{number}: `{code.strip()}` is cut in half by `{jump.strip()}`'); bad=1
        if jump and CALL.match(' '+jump+' ') and SAVE.match(' '+code):
            print(f'{path}:{number}: `{code.strip()}` saves the address of the call before it'); bad=1
        jump=code if JUMP.match(' '+code+' ') else ''
sys.exit(bad)
