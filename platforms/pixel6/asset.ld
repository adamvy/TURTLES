ENTRY(entry)
SECTIONS {
  . = 0;
  .head : { *(.head) }
  .asset : { asset_start = .; KEEP(*(.rodata.asset)) asset_end = .; }
  image_end = .;
  ASSERT(asset_start == 0xc01000, "VM extent changed")
  ASSERT(image_end <= 0x1000000, "asset overlaps event page")
  /DISCARD/ : { *(.comment) *(.note*) }
}
