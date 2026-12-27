variable bss_pc(bss_base)
variable bss_start(0)

// Puts a block of memory into the list that tools/check_memory.py reads. {use} is "alone", or
// "region/part" when parts of a region share memory on purpose.
macro memory(name, use, evaluate from, evaluate size) {
  print "memory {name} {use} {from} {size}\n"
}
define MEMORY_USE(alone)

macro begin_bss() {
  pushvar base
  pushvar origin
  close_output_file()
  base bss_pc
  global variable bss_start(bss_pc)
}

// XXX does not work in a scope!
macro end_bss() {
  global variable bss_pc(pc())
  memory(bss, {MEMORY_USE}, bss_start, bss_pc - bss_start)
  reopen_output_file()
  pullvar origin
  pullvar base
}
