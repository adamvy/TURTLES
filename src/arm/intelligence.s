// ask sends one UTF-8 string to the host and immediately returns.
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
    ldp x29, x30, [sp], #16
    ret
bad_question:
    adr x0, question_error
    b runtime_error
question_error:
    .asciz "Expected 1..3000 bytes without NUL"
.align 3

// The keyboard is idle. Poll UART1 for one byte of independent T0 input.
// Its own line buffer leaves partially typed UART0 commands intact.
uart1_poll:
    mov x1, #0x09040000
    ldr w2, [x1, #24]
    tbnz x2, #4, uart_getc
    ldr w0, [x1]
    and x0, x0, #255
    mov x3, #0x47140000
    adr x4, uart1_length
    ldr x5, [x4]
    cmp x0, #10
    b.eq uart1_eval
    cmp x5, #65536
    b.hs uart_getc
    strb w0, [x3, x5]
    add x5, x5, #1
    str x5, [x4]
    b uart_getc
uart1_eval:
    str xzr, [x4]
    cbz x5, uart_getc
    cmp x5, #65536
    b.hs full_input_overflow
    stp x29, x30, [sp, #-16]!
    mov x0, x3
    mov x1, x5
    bl string_from_utf8
    bl t0_eval
    ldp x29, x30, [sp], #16
    b uart_getc
.align 3
uart1_length: .quad 0
