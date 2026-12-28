.PHONY: all loader pkg clean clean-tools clean-all

TOOLS=tools/chksum64 tools/bass

# Path relative to src/
BASS=../tools/bass
CHKSUM64=./tools/chksum64

ERR_EMBED=-d 'ERR_EMBED1=../pkg/roms/nestify7.nes' -d 'ERR_EMBED2=../pkg/roms/efp6.nes'
NTSC_BIN=MODE_NTSC.bin
PAL_BIN=MODE_PAL.bin
NTSC_BASS_CMD=$(BASS) neon64.asm -d 'NTSC_NES=1' $(ERR_EMBED) -d "OUTPUT_FILE=$(NTSC_BIN)"
PAL_BASS_CMD=$(BASS) neon64.asm -d 'PAL_NES=1' -d "OUTPUT_FILE=$(PAL_BIN)"
# Lab builds, see docs/lab.md: make LAB=timed or make LAB=checking
ifdef LAB
LAB_DEFINES=-d 'LAB=1'
ifeq ($(LAB),checking)
LAB_DEFINES+= -d 'LAB_CHECKING=1'
endif
endif
# 20 bytes of the commit, then a word that is 1 for uncommitted changes
LAB_COMMIT?=$(shell git rev-parse HEAD)$(if $(shell git status --porcelain),00000001,00000000)
# A test build shows its number, and starts the test program that lies at TEST_AT in the ROM
ifdef TEST_ID
LAB_DEFINES+= -d 'TEST_ID=$(TEST_ID)'
endif
ifdef GUARD_FAULT
LAB_DEFINES+= -d 'GUARD_FAULT=$(GUARD_FAULT)' $(if $(filter 2,$(GUARD_FAULT)),-d 'GUARD_FAULT_WAIT=1')
endif
ifdef TRACE
TEST_DEFINES=-d 'TRACE=1' $(if $(TRACE_STOP),-d 'TRACE_STOP=$(TRACE_STOP)') $(if $(TRACE_FAULT),-d 'TRACE_FAULT=1')
LAB_DEFINES+= $(TEST_DEFINES)
endif
# BEAT=1 leaves the steps and the picture in cartridge memory, for a run on a console without eyes
ifdef BEAT
TEST_DEFINES+= -d 'BEAT=$(BEAT)'
LAB_DEFINES+= -d 'BEAT=$(BEAT)'
endif
ifdef TEST_AT
TEST_DEFINES+= -d 'TEST_AT=$(TEST_AT)'
LAB_DEFINES+= -d 'TEST_AT=$(TEST_AT)'
endif
LOADER_BASS_CMD=$(BASS) src/loader.asm $(TEST_DEFINES) -d 'NTSC_BIN=$(NTSC_BIN)' -d 'PAL_BIN=$(PAL_BIN)' -o neon64bu.rom

loader: $(TOOLS)
	if command -v python3 > /dev/null; then python3 tools/check_delay_slots.py src; else echo 'No python3: the checks of the source and of the memory are left out'; fi
ifdef LAB
	printf '%s' $(LAB_COMMIT) | xxd -r -p > src/lab_commit.bin
endif
	rm -f src/OVL_*.bin
	cd src ; $(NTSC_BASS_CMD) $(LAB_DEFINES) -sym ntsc.sym > ntsc.mem || { cat ntsc.mem; exit 1; }
	@grep -v '^memory ' src/ntsc.mem || true
	if command -v python3 > /dev/null; then python3 tools/check_memory.py src/ntsc.mem src/ntsc.sym src; fi
	rm -f src/OVL_*.bin
	cd src ; $(PAL_BASS_CMD) $(LAB_DEFINES) -sym pal.sym > pal.mem || { cat pal.mem; exit 1; }
	@grep -v '^memory ' src/pal.mem || true
	if command -v python3 > /dev/null; then python3 tools/check_memory.py src/pal.mem src/pal.sym src; fi
	rm -f src/OVL_*.bin
	./src/$(LOADER_BASS_CMD)
	$(CHKSUM64) neon64bu.rom

all: loader

clean-all: clean clean-tools
	rm -f neon64bu.rom

pkg: loader
	zip --junk-paths neon64v2XXXX.zip pkg/README.txt LICENSE.txt neon64bu.rom

clean:
	rm -f src/$(NTSC_BIN) src/$(PAL_BIN) src/*.sym src/*.mem src/OVL_*.bin src/lab_commit.bin neon64v2XXXX.zip

tools/chksum64: tools/chksum64.c

tools/bass:
	git submodule init
	git submodule update
	$(MAKE) -C tools/bass-src/bass/
	cp tools/bass-src/bass/bass tools/bass

clean-tools:
	rm -f tools/chksum64 tools/bass
	$(MAKE) -C tools/bass-src/bass/ clean
