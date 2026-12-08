ENTRY(_start)
MEMORY {
    ROM (rx) : ORIGIN = 0x1000, LENGTH = 4K
    RAM (rw) : ORIGIN = 0x80000000, LENGTH = 256
}
__stack_bottom = ORIGIN(RAM) + 4;
__stack_top = ORIGIN(RAM) + LENGTH(RAM);
SECTIONS {
    .start : { KEEP(*(.text.start)) } > ROM
    .text : { *(.text .text.*) } > ROM
    .rodata : { *(.rodata .rodata.* .srodata .srodata.*) } > ROM
    .data : { *(.data .data.* .sdata .sdata.*) } > RAM AT> ROM
    .bss (NOLOAD) : { *(.bss .bss.* .sbss .sbss.* COMMON) } > RAM
    ASSERT(SIZEOF(.data) == 0 && SIZEOF(.bss) == 0, "Startup needs data initialization")
}
