// UART1: send a NUL-terminated prompt. Run each incoming line as T0.
// STX starts a new stream so a REPL error cannot leak old lines into the next ask.
prim_ask:
    stp x29, x30, [sp, #-16]!
    bl value_pop
    ldr x4, [x0]
    add x3, x0, #8
    mov x1, #0x09040000
    mov x5, #3000
    cmp x4, x5
    b.hi bad_question
    cbz x4, bad_question
    // Check for embedded terminators before writing any bytes.
    mov x5, #0
check_prompt:
    ldrb w0, [x3, x5]
    cbz x0, bad_question
    add x5, x5, #1
    cmp x5, x4
    b.lo check_prompt
model_tx:
    ldr w2, [x1, #24]
    tbnz x2, #5, model_tx
    ldrb w0, [x3], #1
    str w0, [x1]
    sub x4, x4, #1
    cbnz x4, model_tx
model_eom:
    ldr w2, [x1, #24]
    tbnz x2, #5, model_eom
    str wzr, [x1]
model_start:
    bl model_getc
    cmp x0, #2
    b.ne model_start
model_line:
    // The REPL already copied the current command. Reuse its 64 KiB buffer.
    adr x3, full_input_buffer
    ldr x3, [x3]
    mov x4, #0
model_rx:
    bl model_getc
    cbz x0, model_done
    cmp x0, #10
    b.eq model_eval
    cmp x4, #65536
    b.hs full_input_overflow
    strb w0, [x3, x4]
    add x4, x4, #1
    b model_rx
model_eval:
    cbz x4, model_line
    mov x0, x3
    mov x1, x4
    bl string_from_utf8
    bl t0_eval
    b model_line
model_done:
    ldp x29, x30, [sp], #16
    ret
model_getc:
    mov x1, #0x09040000
model_wait:
    ldr w2, [x1, #24]
    tbnz x2, #4, model_wait
    ldr w0, [x1]
    and x0, x0, #255
    ret
bad_question:
    adr x0, question_error
    b runtime_error
question_error:
    .asciz "Expected 1..3000 bytes without NUL"
.align 3
