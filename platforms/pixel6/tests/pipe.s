// CPU fixture only. QEMU virt PL011, no passthrough. Fixed 64-byte records.
prim_receive_test:
    stp x29, x30, [sp, #-16]!
    bl value_pop
    mov x1, #0x09000000
    mov x2, #64
test_wait:
    ldr w3, [x1, #24]
    tbnz x3, #4, test_wait
    ldr w3, [x1]
    strb w3, [x0], #1
    subs x2, x2, #1
    b.ne test_wait
    ldp x29, x30, [sp], #16
    ret
prim_send_test:
    stp x29, x30, [sp, #-16]!
    bl value_pop
    mov x1, #0x09000000
    mov x2, #64
test_write:
    ldr w3, [x1, #24]
    tbnz x3, #5, test_write
    ldrb w3, [x0], #1
    str w3, [x1]
    subs x2, x2, #1
    b.ne test_write
    ldp x29, x30, [sp], #16
    ret
