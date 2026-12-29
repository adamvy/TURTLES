// Indexed directory operations. Preserve both halves of the private FF-A handle.
// Only the normal client uses this word. It never takes a function ID or handle.
prim_audio_directory:
    adr x4, audio_pair
    ldr x4, [x4]
    cbz x4, invalid_audio_query
    // Slot 0 directory, 1 and 2 rings, 3..34 receive buffers, 35 transmit.
    lsr x7, x16, #3
    cmp x7, #35
    b.hi invalid_audio_query
    and x8, x16, #7
    cbnz x7, queue_object
    cmp x8, #6
    b.hi invalid_audio_query
    cmp x8, #5
    b.hs queue_notify
    b object_index
queue_object:
    cmp x8, #5
    b.eq object_low
    cmp x8, #6
    b.eq object_high
    cbz x8, object_index
    cmp x8, #3
    b.ne invalid_audio_query
object_index:
    adr x5, directory_calls
    add x5, x5, x8, lsl #2
    ldr w0, [x5]
    adr x6, directory_object
    add x6, x6, x7, lsl #4
    ldp w1, w2, [x6]
    ldr w3, [x6, #8]
    cbnz x8, directory_live
    cbnz x3, invalid_audio_query
    mov x1, #80
    mov x2, #80
    b directory_call
directory_live:
    cbz x3, invalid_audio_query
    cmp x8, #3
    b.ne directory_call
    mov x3, #0
    b directory_call
queue_notify:
    // API 5 parameterized NOP. Only dev0, queue 2, or a plain worker NOP.
    adr x6, directory_object
    ldr w6, [x6, #8]
    cbz x6, invalid_audio_query
    mov x0, #0x3c000003
    mov x1, #0
    mov x2, #0
    mov x3, #0
    cmp x8, #6
    b.eq directory_call
    mov x1, #0x32000019
    mov x3, #2
directory_call:
    keep x2, x3, x0, x1, x16, x30
    mov x16, #6
directory_enter:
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
    ldr x5, [x18, #32]
    lsr x7, x5, #3
    and x5, x5, #7
    cbz x5, directory_ffa
    cmp x5, #3
    b.eq directory_ffa
    subs x16, x16, #1
    b.eq directory_status
    cmn w0, #5
    b.eq directory_busy
    cmn w0, #3
    b.eq directory_restart
    cmn w0, #12
    b.ne directory_status
    mov x0, #0x3c000002
    b directory_resume
directory_restart:
    mov x0, #0x3c000000
directory_resume:
    mov x1, #0
    mov x2, #0
    mov x3, #0
    stp x0, x1, [x18, #16]
    stp x2, x3, [x18]
directory_busy:
    ldp x0, x1, [x18, #16]
    ldp x2, x3, [x18]
    b directory_enter
directory_status:
    cmp x5, #1
    b.ne directory_finish
    cmp w0, #1
    b.lt directory_finish
    cmp w0, #4096
    b.hi directory_finish
    adr x6, directory_object
    str w0, [x6, #8]
    b directory_finish
directory_ffa:
    mov w4, #0x84000061
    cmp w0, w4
    b.ne directory_error
    adr x6, directory_object
    add x6, x6, x7, lsl #4
    mov x0, #0
    cbnz x5, directory_clear
    stp w2, w3, [x6]
    mov w4, #4096
    str w4, [x6, #8]
    b directory_finish
directory_clear:
    stp w0, w0, [x6]
    str w0, [x6, #8]
    b directory_finish
directory_error:
    mov w0, w2
    cbnz w0, directory_finish
    mov w0, #-1
directory_finish:
    ldp x16, x30, [x18, #32]
    resume
    lsl x16, x0, #32
    asr x16, x16, #32
    b end_audio_query
.align 3
directory_object: .space 576
directory_calls: .word 0x84000073, 0x32000014, 0x32000016, 0x84000077, 0x32000015
object_low:
    adr x6, directory_object
    b object_read
object_high:
    adr x6, directory_object
    add x6, x6, #4
object_read:
    add x6, x6, x7, lsl #4
    ldr w16, [x6]
    b end_audio_query
