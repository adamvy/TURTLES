    ldr w9, =0x3c000003
    cmp x0, x9
    b.ne normal_mock
    ldr w9, =0x32000019
    cmp x1, x9
    b.ne report_fault
    cbnz x2, report_fault
    cmp x3, #2
    b.ne report_fault
    mov w0, #-15
    eret
.ltorg
normal_mock:
