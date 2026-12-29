    adr x9, next_index
    ldr x10, [x9]
    cmp x10, #5
    b.lo query_mock
    orr x9, x4, x5
    orr x9, x9, x6
    orr x9, x9, x7
    cbnz x9, report_fault
    cmp x10, #6
    b.eq mock_close
    b.hi report_fault
    movz w9, #0x66
    movk w9, #0xc400, lsl #16
    cmp x0, x9
    b.ne report_fault
    tst x1, #4095
    b.ne report_fault
    sub x9, x2, x1
    cmp x9, #4096
    b.ne report_fault
    cmp x3, #1
    b.ne report_fault
    b mock_ok
mock_close:
    movz w9, #0x67
    movk w9, #0x8400, lsl #16
    cmp x0, x9
    b.ne report_fault
    orr x9, x1, x2
    orr x9, x9, x3
    cbnz x9, report_fault
mock_ok:
    adr x9, next_index
    add x10, x10, #1
    str x10, [x9]
    movz w0, #0x61
    movk w0, #0x8400, lsl #16
    eret
query_mock:
