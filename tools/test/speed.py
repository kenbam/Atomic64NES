#!/usr/bin/env python3
"""speed.py OUT_DIR GAME... -- CORE.rom...: time per NES frame in the changed gopher64.

CORE.sym has to be next to each core. Reads the core's own counters once every 7 frames for 100 frames,
after START_FRAME (600) frames. Prints the mean in milliseconds, an NES frame has 16.64.
The emulator's idea of cache and memory timing is rough: compare builds with it, don't expect the
numbers of a console.
"""
import os, re, struct, subprocess, sys

RUN = os.environ.get('RIG_RUN', os.path.expanduser('~/n64/suite/run.sh'))
START = int(os.environ.get('START_FRAME', '600'))
FIELDS = 'cpu ppu apu scheduler vblank_wait ppu_rsp apu_rsp'.split()
cut = sys.argv.index('--')
out, games, cores = sys.argv[1], sys.argv[2:cut], sys.argv[cut + 1:]
os.makedirs(out, exist_ok=True)

def measure(core, game):
    symbols = {}
    for line in open(core[:-4] + '.sym'):
        m = re.match(r'\s*([0-9A-Fa-f]{8})\s+last_frame_(\w+)_cycles', line)
        if m: symbols[m[2]] = int(m[1], 16) & 0xFFFFFFFF
    base = min(symbols[f] for f in FIELDS)
    size = max(symbols[f] for f in FIELDS) + 4 - base
    folder = os.path.join(out, os.path.basename(core)[:-4] + '-' + re.sub(r'\W', '_', os.path.basename(game)))
    os.makedirs(folder, exist_ok=True)
    with open(folder + '.n64', 'wb') as f: f.write(open(core, 'rb').read().ljust(0x200000, b'\0') + open(game, 'rb').read())
    steps = [f'wait {START}'] + [f'mem {base:08X} {size}', 'wait 7'] * 15 + ['shot end', 'quit']
    with open(folder + '.txt', 'w') as f: f.write('\n'.join(steps) + '\n')
    env = dict(os.environ, RIG_TIMEOUT='1500'); env.setdefault('RIG_EMULATOR', 'gopher64-t')
    subprocess.call([RUN, folder + '.n64', '', folder + '.txt', folder], env=env, stdout=subprocess.DEVNULL)
    log = open(folder + '/events.log', errors='replace').read()
    samples = [bytes.fromhex(x) for x in re.findall(r'^MEM \d+ %08X ([0-9A-F]+)' % base, log, re.M)]
    for f in (folder + '.n64', folder + '/menu.n64', folder + '/audio.wav'):
        if os.path.exists(f): os.remove(f)
    if not samples: return None
    values = {f: sum(struct.unpack_from('>I', s, symbols[f] - base)[0] for s in samples) / len(samples) / 46875 for f in FIELDS}
    return values

print('game\tcore\twork\t' + '\t'.join(FIELDS))
for game in games:
    for core in cores:
        v = measure(core, game)
        name = os.path.basename(game)[:-4] + '\t' + os.path.basename(core)[:-4]
        if v is None: print(name + '\tno result', flush=True); continue
        work = v['cpu'] + v['ppu'] + v['apu'] + v['scheduler']
        print(name + f'\t{work:.2f}\t' + '\t'.join(f'{v[f]:.2f}' for f in FIELDS), flush=True)
