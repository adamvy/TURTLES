// QEMU only. Check transport fields and both halves of the opaque handle.
    cmp x10, #6
    b.hi dir_next
    b.eq dir_share
    adr x9, dir_tx
    str x1, [x9]
    b dir_map
.balign 8
dir_tx: .quad 0
dir_share:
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
    ldr x11, [x9]
    cmp x11, #0x2f0, lsl #12
    b.ne report_fault
    ldr w11, [x9,#28]
    cmp x11, #1
    b.ne report_fault
    ldr w11, [x9,#32]
    cmp x11, #0x28, lsl #12
    b.ne report_fault
    ldr w11, [x9,#36]
    cmp x11, #48
    b.ne report_fault
    ldr x11, [x9,#64]
    tst x11, #4095
    b.ne report_fault
    cmp x11, x9
    b.eq report_fault
    ldr x12, [x11]
    cbnz x12, report_fault
    mov w2, #51
    mov w3, #77
    b mock_ok
dir_next:
    cmp x10, #12
    b.eq mock_close
    cmp x10, #9
    b.eq dir_restart
    cmp x1, #51
    b.ne report_fault
    cmp x2, #77
    b.ne report_fault
    cmp x10, #11
    b.eq dir_reclaim
    cmp x10, #10
    b.eq dir_stop
    ldr w9, =0x32000014
    cmp x0, x9
    b.ne report_fault
    cmp x3, #4096
    b.ne report_fault
    mov w0, #-5
    cmp x10, #7
    b.eq dir_ret
    mov w0, #-3
    b dir_ret
dir_restart:
    mov w9, #0x3c000000
    cmp x0, x9
    b.ne report_fault
    orr x9, x1, x2
    orr x9, x9, x3
    cbnz x9, report_fault
    adr x9, dir_tx
    ldr x9, [x9]
    ldr x9, [x9,#64]
    mov w0, #1
    stp w0, w0, [x9]
    mov w0, #20
    str w0, [x9,#16]
    mov w0, #3
    str w0, [x9,#20]
    mov w0, #13
    str w0, [x9,#24]
    mov w0, #512
    str w0, [x9,#44]
    mov w0, #32
    str w0, [x9,#56]
    mov w0, #64
    str w0, [x9,#76]
    mov w0, #88
    b dir_ret
dir_stop:
    ldr w9, =0x32000016
    cmp x0, x9
    b.ne report_fault
    cmp x3, #88
    b.ne report_fault
    mov w0, #0
dir_ret:
    adr x9, next_index
    add x10, x10, #1
    str x10, [x9]
    eret
dir_reclaim:
    ldr w9, =0x84000077
    cmp x0, x9
    b.ne report_fault
    cbnz x3, report_fault
    b mock_ok
.ltorg
dir_map:
