// Five fixed queries from Trusty's GS101 probe, no pointer arguments.
// Index selects a pair of constants. Pack the returned w2 above w0 for ID_GET.
prim_audio_query:
    cmp x16, #4
    b.hi invalid_audio_query
    adr x0, audio_queries
    add x0, x0, x16, lsl #3
    ldp w0, w1, [x0]
    mov x2, #0
    mov x3, #0
    mov x4, #0
    mov x5, #0
    mov x6, #0
    mov x7, #0
    keep x16, x30
    str x15, [x18, #104]
    .word 0xd4000003 // smc #0
    ldr x15, [x18, #104]
    resume x16, x30
    cmp x16, #4
    mov w16, w0
    b.ne end_audio_query
    lsl x2, x2, #32
    add x16, x16, x2
end_audio_query:
    mov x13, #0          // Every audio status or handle word is an integer.
    ret
invalid_audio_query:
    mov x16, #-1
    b end_audio_query
.align 3
audio_queries:
    .word 0xbc00000a, 0xffffffff // GET_VERSION_STR length
    .word 0xbc00000b, 5          // API_VERSION, client version 5
    .word 0x84000063, 0x10000    // FFA_VERSION 1.0
    .word 0x84000064, 0x84000073 // FFA_FEATURES asking about MEM_SHARE only
    .word 0x84000069, 0          // FFA_ID_GET
