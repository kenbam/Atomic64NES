OUTPUT_ARCH(mips)
ENTRY(_start)
SECTIONS {
  . = 0x80300000;
  .all : { *(.start) *(.text*) . = ALIGN(16); _rsp = .; *(.rsp) . = ALIGN(16); *(.rodata*) *(.data*) *(.sdata*) . = ALIGN(16); }
  _gp = .;
  _bss = .;
  .bss (NOLOAD) : { *(.sbss*) *(.bss*) *(COMMON) }
  . = ALIGN(16);
  _end = .;
  /DISCARD/ : { *(.reginfo) *(.MIPS*) *(.pdr) *(.comment) *(.gnu*) *(.note*) *(.mdebug*) }
}
