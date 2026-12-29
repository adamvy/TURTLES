// After GET_DESCR and two interrupted calls, take exactly 34 object references.
    cmp x10, #10
    b.lo dir_prior
    cmp x10, #81
    b.eq mock_close
    cmp x10, #44
    b.lo mock_buffer
    cmp x10, #45
    b.ls mock_run
    cmp x10, #80
    b.eq mock_last
    mov x9, #89
    sub x9, x9, x10
    cmp x1, x9
    b.ne report_fault
    cmp x2, #99
    b.ne report_fault
    b dir_reclaim
mock_last:
    cmp x1, #51
    b.ne report_fault
    cmp x2, #77
    b.ne report_fault
    b dir_reclaim
mock_buffer:
    ldr w9, =0x84000073
    cmp x0, x9
    b.ne report_fault
    cmp x1, #80
    b.ne report_fault
    cmp x2, #80
    b.ne report_fault
    cbnz x3, report_fault
    adr x9, dir_tx
    ldr x9, [x9]
    ldr x11, [x9,#64]
    tst x11, #4095
    b.ne report_fault
    adr x12, ring_base
    cmp x10, #10
    b.ne check_next
    str x11, [x12]
check_next:
    ldr x12, [x12]
    sub x13, x10, #10
    cmp x13, #2
    mov x14, #2
    csel x14, x13, x14, lo
    add x13, x13, x14
    add x12, x12, x13, lsl #12
    cmp x12, x11
    b.ne report_fault
    ldr w12, [x9, #48]
    ldr w13, [x9, #72]
    cmp x12, x13
    b.ne report_fault
    cmp x10, #12
    mov x13, #2
    mov x14, #1
    csel x13, x13, x14, lo
    cmp x12, x13
    b.ne report_fault
    mov x2, x10
    mov x3, #99
    b mock_ok
mock_run:
    cmp x1, #51
    b.ne report_fault
    cmp x2, #77
    b.ne report_fault
    cmp x3, #128
    b.ne report_fault
    cmp x10, #45
    b.eq dir_stop
    ldr w9, =0x32000015
    cmp x0, x9
    b.ne report_fault
    adr x9, saved_page
    ldr x9, [x9]
    ldr w11, [x9,#44]
    cmp x11, #519
    b.ne report_fault
    ldr w11, [x9,#48]
    cmp x11, #10
    b.ne report_fault
    ldr w11, [x9,#68]
    cmp x11, #11
    b.ne report_fault
    ldr w11, [x9,#84]
    cmp x11, #99
    b.ne report_fault
    adr x9, ring_base
    ldr x9, [x9]
    ldr w11, [x9,#512]
    cmp x11, #512, lsl #12
    b.ne report_fault
    mov x12, #0
rx_check:
    add x13, x9, x12, lsl #4
    ldp w1, w2, [x13]
    add x14, x12, #12
    cmp x1, x14
    b.ne report_fault
    cmp x2, #99
    b.ne report_fault
    ldp w1, w2, [x13,#8]
    cmp x1, #4096
    b.ne report_fault
    cmp x2, #2
    b.ne report_fault
    add x13, x9, x12, lsl #1
    ldrh w1, [x13,#516]
    cmp x1, x12
    b.ne report_fault
    add x12, x12, #1
    cmp x12, #32
    b.lo rx_check
    add x11, x9, #16384
    mov w1, #53
    stp w1, w1, [x11]
    mov w1, #8
    str w1, [x11,#12]
    mov w1, #1
    str w1, [x11,#16]
    add x11, x9, #4096
    mov w1, #24
    str w1, [x11,#8]
    mov w1, #65536
    str w1, [x11]
    mov w0, #0
    b dir_ret
.balign 8
ring_base: .quad 0
saved_page: .quad 0
.ltorg
dir_prior:
