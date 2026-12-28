// A negative capacity is the negated element width. Positive capacities
// and zero retain the original growing-array contract.
vector_size:
    mov x2, #0x0fffffff
    cmp x0, x2
    b.hi vector_invalid
    cbz x1, vector_invalid
    cmp x1, #8
    b.hi vector_invalid
    sub x2, x1, #1
    tst x1, x2
    b.ne vector_invalid
    mul x2, x0, x1
    ret
vector_invalid:
    mov x1, #0
    ret

prim_vector:
    stp x19, x20, [sp, #-32]!
    str x30, [sp, #16]
    bl prim_binary
    bl vector_size
    cbz x1, full_array_bad_length
    mov x19, x0
    neg x20, x1
    // Reuse array_new's zeroed arena backing, rounded to whole cells.
    add x0, x2, #7
    lsr x0, x0, #3
    bl array_new
    stp x19, x20, [x0]
    ldr x30, [sp, #16]
    ldp x19, x20, [sp], #32
    b value_push

// array_get has already checked the unsigned index.
vector_load:
    neg x3, x3
    cmp x3, #1
    b.eq load_byte
    cmp x3, #2
    b.eq load_half
    cmp x3, #4
    b.eq load_word
    ldr x0, [x2, x1, lsl #3]
    ret
load_byte:
    ldrb w0, [x2, x1]
    ret
load_half:
    ldrh w0, [x2, x1, lsl #1]
    ret
load_word:
    ldr w0, [x2, x1, lsl #2]
    ret

vector_store:
    ldr x4, [x0]
    cmp x1, x4
    b.hs store_done
    ldr x4, [x0, #16]
    neg x3, x3
    cmp x3, #1
    b.eq store_byte
    cmp x3, #2
    b.eq store_half
    cmp x3, #4
    b.eq store_word
    str x2, [x4, x1, lsl #3]
store_done:
    ret
store_byte:
    strb w2, [x4, x1]
    ret
store_half:
    strh w2, [x4, x1, lsl #1]
    ret
store_word:
    str w2, [x4, x1, lsl #2]
    ret

// Resizable arrays have neither a fixed width tag nor a stable address.
prim_address:
    stp x29, x30, [sp, #-16]!
    bl value_pop
    ldp x1, x0, [x0, #8]
    cmp x1, #0
    csel x0, x0, xzr, lt
    ldp x29, x30, [sp], #16
    b value_push
prim_element_bytes:
    stp x29, x30, [sp, #-16]!
    bl value_pop
    ldr x1, [x0, #8]
    neg x0, x1
    cmp x1, #0
    csel x0, x0, xzr, lt
    ldp x29, x30, [sp], #16
    b value_push

// base count width emptyVector view -> flag. Bind once, with no allocation.
// The caller supplies a trusted memory extent. Reject malformed ranges.
prim_view:
    stp x19, x20, [sp, #-32]!
    stp x21, x30, [sp, #16]
    bl value_pop
    mov x19, x0
    bl prim_binary
    mov x20, x0
    mov x21, x1
    bl value_pop
    mov x4, x0
    mov x0, x20
    mov x1, x21
    bl vector_size
    cbz x1, view_bad
    cbz x4, view_bad
    cbz x20, view_bad
    sub x3, x21, #1
    tst x4, x3
    b.ne view_bad
    adds x3, x4, x2
    b.cs view_bad
    ldp x1, x2, [x19]
    cbnz x1, view_bad
    tbz x2, #63, view_bad
    neg x21, x21
    stp x20, x21, [x19]
    str x4, [x19, #16]
    mov x0, #1
    b view_done
view_bad:
    mov x0, #0
view_done:
    ldp x21, x30, [sp, #16]
    ldp x19, x20, [sp], #32
    b value_push
prim_boot_tree:
    adr x0, boot_tree
    ldr x0, [x0]
    b value_push
