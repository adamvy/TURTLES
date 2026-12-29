// QEMU-only response assertions. Not part of entry.S or Image.
    mrs x9, esr_el3
    lsr x9, x9, #26
    cmp x9, #0x17
    b.ne report_fault
    orr x9, x2, x3
    orr x9, x9, x4
    orr x9, x9, x5
    orr x9, x9, x6
    orr x9, x9, x7
    cbnz x9, report_fault
    adr x9, next_index
    ldr x10, [x9]
    cmp x10, #5
    b.hs report_fault
    adr x11, mock_table
    add x11, x11, x10, lsl #4
    ldp w12, w13, [x11]
    cmp x0, x12
    b.ne report_fault
    cmp x1, x13
    b.ne report_fault
    ldp w0, w2, [x11,#8]
    add x10, x10, #1
    str x10, [x9]
    eret
.balign 8
next_index: .quad 0
mock_table:
    .long 0xbc00000a, -1, 44, 0
    .long 0xbc00000b, 5, 5, 0
    .long 0x84000063, 0x10000, 0x10001, 0
    .long 0x84000064, 0x84000073, 0x84000061, 0
    .long 0x84000069, 0, 0x84000061, 7
report_fault:
