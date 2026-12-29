// FF-A 1.0 RXTX_MAP (64) and RXTX_UNMAP, one 4 KiB page each.
// Reject addresses outside current T0 arena allocations and unmatched teardown.
prim_audio_pages:
    cbnz x24, scratch_abort     // external ownership requires stationary storage
    adr x4, audio_pair
    ldr x5, [x4]
    cbz x16, audio_close
    cbnz x5, invalid_audio_query
    tst x16, #4095
    b.ne invalid_audio_query
    adr x1, vm_start
    add x1, x1, #arena
    cmp x16, x1
    b.lo invalid_audio_query
    adds x1, x16, #8192
    b.cs invalid_audio_query
    cmp x1, x23
    b.hi invalid_audio_query
    mov x0, #0xc4000066
    mov x1, x16
    add x2, x1, #4096
    mov x3, #1
    b audio_pair_call
audio_close:
    cbz x5, invalid_audio_query
    mov x0, #0x84000067
    mov x1, #0
    mov x2, #0
    mov x3, #0
audio_pair_call:
    mov x4, #0
    mov x5, #0
    mov x6, #0
    mov x7, #0
    keep x16, x30
    dsb
    str x15, [x18, #104]
    .word 0xd4000003
    ldr x15, [x18, #104]
    dsb
    resume x16, x30
    mov w3, #0x84000061
    cmp w0, w3
    b.ne audio_pair_error
    adr x1, audio_pair
    str x16, [x1]
    mov x16, #0
    b end_audio_query
audio_pair_error:
    mov w16, w2
    cbz x16, invalid_audio_query
    b end_audio_query
.align 3
audio_pair: .quad 0
