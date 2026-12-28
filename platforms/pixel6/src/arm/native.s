// Both UARTs share these guest-privileged words. No verifier or sandbox.
// Materialize the original UTF-8 source only on request.
prim_source:
    stp x29, x30, [sp, #-16]!
    bl value_pop
    ldr x0, [x0]
    ldp x0, x1, [x0, #-16]
    bl string_new
    ldp x29, x30, [sp], #16
    b value_push

prim_frame_entry:
    adr x0, enter_frame
    b value_push

prim_fetch64:
    stp x29, x30, [sp, #-16]!
    bl value_pop
    ldr x0, [x0]
    ldp x29, x30, [sp], #16
    b value_push

// codeArray closure install. Publish after both cache maintenance passes.
prim_install:
    stp x19, x20, [sp, #-32]!
    stp x21, x30, [sp, #16]
    bl prim_binary
    mov x19, x1
    ldr x9, [x0, #8]
    tbnz x9, #63, native_invalid
    ldr x20, [x0]
    cbz x20, native_invalid
    cmp x20, #65536
    b.hi native_invalid
    ldr x21, [x0, #16]
    mov x9, #0
native_check:
    ldr x10, [x21, x9, lsl #3]
    lsr x11, x10, #32
    cbnz x11, native_invalid
    add x9, x9, #1
    cmp x9, x20
    b.lo native_check
    mov x11, #0xd65f03c0
    cmp x10, x11
    b.ne native_invalid

    lsl x0, x20, #2
    bl arena_alloc
    mov x2, x0
    mov x9, x2
native_copy:
    ldr x10, [x21], #8
    str w10, [x9]
    .word 0xd50b7b29   // dc cvau, x9
    add x9, x9, #4
    subs x20, x20, #1
    b.ne native_copy
    dsb
    mov x10, x9
    mov x9, x2
native_sync:
    .word 0xd50b7529   // ic ivau, x9
    add x9, x9, #4
    cmp x9, x10
    b.lo native_sync
    dsb
    isb
    ldr x0, [x19]
    str x2, [x0, #32]
    ldp x21, x30, [sp, #16]
    ldp x19, x20, [sp], #32
    ret
native_invalid:
    adr x0, native_error
    b runtime_error
native_error:
    .asciz "install expects 1..65536 unsigned instruction words ending in RET"
