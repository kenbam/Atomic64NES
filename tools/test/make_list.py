#!/usr/bin/env python3
"""make_list.py TESTS_DIR > tests.txt: the list for matrix.py, with run times from test_roms.xml."""
import os, sys, xml.etree.ElementTree as E
root = sys.argv[1]
frames = {}
for t in E.parse(os.path.join(root, 'test_roms.xml')).getroot():
    name = t.get('filename')
    frames[name] = max(frames.get(name, 0), int(t.get('runframes')))
LOOK = ('240pee', 'blargg_litewall', 'dpcm', 'full_palette', 'm22', 'nes15', 'nmi_sync', 'ny2011', 'scanline', 'scroll', 'sound', 'spritecans',
        'stars', 'stomper', 'stress', 'tutor', 'tv', 'vaus', 'volume', 'window5', 'Paddle', 'MMC1', 'apu_mixer', 'mmc5test', 'read_joy3/test_buttons')
SLOW = {'instr_test-v5/all_instrs.nes': 2600, 'instr_test-v5/official_only.nes': 2300, 'cpu_dummy_writes': 400, 'cpu_exec_space': 400,
        'ppu_read_buffer': 1500, 'instr_test-v5': 600, 'nes_instr_test': 500, 'mmc3_test_2': 200}
print('# file, region, frames, way to read the result: auto (status byte at $6000, then words on the screen) or look')
for folder, _, files in sorted(os.walk(root)):
    for f in sorted(files):
        if f.lower().endswith('.nes'):
            name = os.path.relpath(os.path.join(folder, f), root).replace(os.sep, '/')
            region = 'pal' if 'pal' in name.lower().split('/')[0].split('_') + name.lower().replace('.', '_').replace('-', '_').split('_') else 'ntsc'
            n = frames.get(name) or next((v for k, v in SLOW.items() if name.startswith(k)), 200)
            print(name, region, n, 'look' if name.startswith(LOOK) else 'auto', sep='\t')
