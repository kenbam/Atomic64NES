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
# Longer than the times in the XML file
LONGER = {'cpu_interrupts_v2/cpu_interrupts.nes': 900, 'instr_timing/instr_timing.nes': 2400, 'mmc3_test/4-scanline_timing.nes': 200, 'oam_stress/oam_stress.nes': 1900}
PICTURES = {
    '240pee/240pee-bnrom.nes': '6d7e13bc1efc',
    '240pee/240pee.nes': '6d7e13bc1efc',
    'MMC1_A12/mmc1_a12.nes': '4b3093336f96',
    'PaddleTest3/PaddleTest.nes': '155f4ed95aa6',
    'dmc_dma_during_read4/dma_2007_read.nes': '5ada60368843',
    'dmc_dma_during_read4/double_2007_read.nes': 'f0b7d76fc98b',
    'nes15-1.0.0/nes15-NTSC.nes': 'ba355034591d',
    'nes15-1.0.0/nes15-PAL.nes': 'ba355034591d',
    'nrom368/fail368.nes': 'b8b2a323807e',
    'read_joy3/test_buttons.nes': 'a222200ff3dd',
    'tvpassfail/tv.nes': '654f1be4718e',
    'vaus-test/vaus-test.nes': '188d0c540ee3',
}
print('# file, region, frames, way to read the result, right picture: see matrix.py')
for folder, _, files in sorted(os.walk(root)):
    for f in sorted(files):
        if f.lower().endswith('.nes'):
            name = os.path.relpath(os.path.join(folder, f), root).replace(os.sep, '/')
            region = 'pal' if 'pal' in name.lower().split('/')[0].split('_') + name.lower().replace('.', '_').replace('-', '_').split('_') else 'ntsc'
            n = LONGER.get(name) or frames.get(name) or next((v for k, v in SLOW.items() if name.startswith(k)), 200)
            way = 'look' if name.startswith(LOOK) else 'auto'
            if name.startswith(('apu_reset', 'cpu_reset')): n, way = 600, 'reset'
            print(*[name, region, n, way] + ([PICTURES[name]] if name in PICTURES else []), sep='\t')
