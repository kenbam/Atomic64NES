#!/usr/bin/env python3
"""matrix.py CORE.rom CORE.sym TESTS_DIR OUT_DIR LIST [-j N] [-k REGEX] [--part I/N]: runs NES test ROMs in the changed gopher64.

LIST has one test per line: file, region (ntsc or pal), frames, way to read the result.
Ways: auto (status byte at $6000, or words on the screen), look (only a picture and its hash),
reset (auto, and the reset button is pressed twice).
A fifth field is the hash of the right picture, for tests without a result of their own. They get "same" or "other".
Without a picture, or with a lab build, whose pictures have another hash, they get "UNCHECKED".
A picture goes in after emulab found the same one in a reference emulator, frame by frame.
Writes OUT_DIR/matrix.txt, one line per test, and a folder per test with log and picture.
"""
import argparse, concurrent.futures, hashlib, os, re, shutil, signal, subprocess, time

p = argparse.ArgumentParser()
p.add_argument('core'); p.add_argument('sym'); p.add_argument('tests'); p.add_argument('out'); p.add_argument('list')
p.add_argument('-j', type=int, default=2); p.add_argument('-k', default='')
p.add_argument('--part', default='1/1', help='every Nth test, starting with the Ith')
a = p.parse_args()

RUN = os.environ.get('RIG_RUN', os.path.expanduser('~/n64/suite/run.sh'))
symbols = {}
for line in open(a.sym):
    m = re.match(r'\s*([0-9A-Fa-f]{8})\s+(\S+)', line)
    if m: symbols[m[2]] = int(m[1], 16)
RAM = 0x800FE000                # $6000, one bank below the program ROM
NAMES = symbols['ppu_ram'] & 0xFFFFFFFF
DEBUG = symbols['debug_buffer'] & 0xFFFFFFFF
RESET = symbols.get('reset_requested', 0) & 0xFFFFFFFF
LAB = 'lab_mark' in symbols
core = open(a.core, 'rb').read()

def compose(nes, region, path):
    data = bytearray(open(nes, 'rb').read())
    if region == 'pal':         # the core takes the region from an NES 2.0 header
        data[7] = data[7] & 0xF0 | 8
        data[8:16] = bytes([0, 0, 0, 0, 1, 0, 0, 0])
    with open(path, 'wb') as f:
        f.write(core.ljust(0x200000, b'\0') + data)

def memory(log, address):
    found = re.findall(r'^MEM \d+ %08X ([0-9A-F]+) ' % address, log, re.M)
    return [bytes.fromhex(x) for x in found]

def status(log):
    """Status and text of blargg's protocol, or None while there is none."""
    for m in reversed(memory(log, RAM)):
        if m[1:4] == b'\xDE\xB0\x61':
            return m[0], m[4:].split(b'\0')[0].decode('ascii', 'replace')
    return None

def screen(log):
    lines = []
    for m in memory(log, NAMES)[-1:]:
        for y in range(30):
            lines.append(''.join(chr(c) if 32 <= c < 127 else ' ' for c in m[y * 32:y * 32 + 32]).rstrip())
    return re.sub(r'\s+', ' ', ' '.join(lines)).strip()

def wait_for_room():
    """Waits until the load is below MAX_LOAD and the command ROOM_CHECK, if there is one, succeeds.
    Stops when less than MIN_FREE_GB of disk is left."""
    check = os.environ.get('ROOM_CHECK', 'true')
    while os.getloadavg()[0] >= float(os.environ.get('MAX_LOAD', '20')) or subprocess.call(check, shell=True): time.sleep(5)
    if shutil.disk_usage(a.out).free < float(os.environ.get('MIN_FREE_GB', '4')) * 1e9: raise SystemExit('disk is nearly full')

def run(test):
    name, region, frames, way, right = test
    wait_for_room()
    out = os.path.join(a.out, name.replace('/', '_').replace(' ', '_').rsplit('.', 1)[0])
    shutil.rmtree(out, ignore_errors=True); os.makedirs(out)
    rom = out + '.n64'
    compose(os.path.join(a.tests, name), region, rom)
    steps = ['draw 0', 'wait 60']
    n = 60
    end = int(frames) * 5 // 4 + 240
    presses = [int(frames) // 3, int(frames) * 2 // 3] if way == 'reset' else []
    while n < end - 10:
        if presses and n >= presses[0]: steps.append(f'poke {RESET:08X} 01'); del presses[0]
        steps += [f'mem {RAM:08X} 512', 'wait 60']
        n += 60
    steps += ['draw 1', 'wait 10', f'mem {RAM:08X} 512', f'mem {NAMES:08X} 2048', f'mem {DEBUG:08X} 400', 'shot end', 'quit']
    script = out + '.txt'
    open(script, 'w').write('\n'.join(steps) + '\n')
    began = time.time()
    env = dict(os.environ, RIG_TIMEOUT='1500')
    env.setdefault('RIG_EMULATOR', 'gopher64-t')
    proc = subprocess.Popen(['nice', '-n', '19', RUN, rom, '', script, out], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    log = ''
    settled = 0
    while True:
        done = proc.poll() is not None
        try: log = open(out + '/events.log', errors='replace').read()
        except OSError: pass
        s = status(log)
        if done: break
        if s and s[0] < 0x80:
            settled += 1
            if settled > 1:
                os.killpg(proc.pid, signal.SIGTERM); proc.wait(); break
        time.sleep(1)
    debug = ' '.join(m.split(b'\0')[0].decode('ascii', 'replace').replace('\n', ' ') for m in memory(log, DEBUG)[-1:])
    crash = re.search(r'(Unhandled|Bad opcode|Unsupported|Bad read|Hang|NES header|Wrong PRG).*', debug)
    picture = ''
    if os.path.exists(out + '/end.ppm'):
        picture = hashlib.sha1(open(out + '/end.ppm', 'rb').read()).hexdigest()[:12]
    text = screen(log)
    starts = open(out + '/stdout.txt', errors='replace').read().count('Welcome to Neon64!') if os.path.exists(out + '/stdout.txt') else 0
    if crash: result, note = 'CRASH', crash[0][:120]
    elif starts > (2 if region == 'pal' else 1): result, note = 'CRASH', f'started {starts} times'
    elif not picture and not (s and s[0] < 0x80): result, note = 'UNFINISHED', text[-60:]
    elif s:
        result = 'pass' if s[0] == 0 else 'RUNNING' if s[0] == 0x80 else 'RESET' if s[0] == 0x81 else 'FAIL %d' % s[0]
        note = re.sub(r'\s+', ' ', s[1]).strip()[-160:]
    elif way != 'look':
        good = re.search(r'pass|\$01|all ok|no error|errors: 0/', text, re.I); bad = re.search(r'fail|error(?!s: 0/)|\$0[2-9]', text, re.I)
        result = 'FAIL' if bad else 'pass' if good else 'LOOK'
        note = text[-100:]
    else: result, note = 'LOOK', text[-60:]
    if right and result == 'LOOK': result = 'UNCHECKED' if LAB or not picture else 'same' if picture == right else 'other'
    for f in (rom, out + '/menu.n64', out + '/audio.wav', out + '/profile.bin'):
        if os.path.exists(f): os.remove(f)
    line = f'{name}\t{region}\t{result}\t{picture}\t{note}'
    print(f'{time.time() - began:5.0f}s {line}', flush=True)
    return line

tests = []
for line in open(a.list):
    f = line.rstrip('\n').split('\t')
    if len(f) in (4, 5) and not line.startswith('#') and re.search(a.k, f[0]): tests.append((f + [''])[:5])
part, parts = map(int, a.part.split('/'))
tests = tests[part - 1::parts]
os.makedirs(a.out, exist_ok=True)
with concurrent.futures.ThreadPoolExecutor(a.j) as pool: lines = list(pool.map(run, tests))
with open(os.path.join(a.out, 'matrix.txt'), 'w') as f: f.write('\n'.join(lines) + '\n')
passed = sum('\tpass\t' in x for x in lines)
print(f'{passed} of {len(lines)} pass')
stopped = [x.split('\t')[0] for x in lines if x.split('\t')[2] in ('CRASH', 'UNFINISHED')]
if stopped: print('did not finish:', ', '.join(stopped))
known = {x[0] for x in tests if x[4]}
unchecked = [x.split('\t')[0] for x in lines if x.split('\t')[0] in known and x.split('\t')[2] not in ('same', 'other')]
print(f'known pictures not checked: {len(unchecked)} of {len(known)}' + ''.join('\n  ' + x for x in unchecked))
