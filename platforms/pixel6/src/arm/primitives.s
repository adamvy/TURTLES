// prim_binary returns the left cell in x0/x11 and right in x1/x12.
prim_binary:
    adr x0, vm_start
    add x0, x0, #values
    add x0, x0, #16
    cmp x22, x0
    b.ls short_pair
    mov x1, x16
    mov x12, x13
    ldp x0, x11, [x22, #-32]!
    ldp x16, x13, [x22, #-16]
    ret
short_pair:
    mov x17, x30
    bl value_pop
    mov x14, x0
    mov x11, x12
    bl value_pop
    mov x1, x14
    mov x14, x12
    mov x12, x11
    mov x11, x14
    ret x17
// Consume two cells in place. Missing operands read as zero, just as
// value_pop does. Keep one result cell, with the Integer type in x13.
.macro integer_left
    adr x0, vm_start
    add x0, x0, #values
    cmp x22, x0
    csel x16, x16, xzr, hi
    add x0, x0, #16
    cmp x22, x0
    sub x1, x22, #16
    csel x22, x1, x0, hi
    ldr x0, [x22, #-16]
    csel x0, x0, xzr, hi
    mov x13, #0
.endm
prim_add:
    integer_left
    add x16, x0, x16
    ret
prim_sub:
    integer_left
    sub x16, x0, x16
    ret
prim_mul:
    integer_left
    mul x16, x0, x16
    ret
prim_div:
    integer_left
    cbz x16, full_division_zero
    sdiv x16, x0, x16
    ret
prim_mod:
    integer_left
    cbz x16, full_division_zero
    sdiv x1, x0, x16
    msub x16, x1, x16, x0
    ret
prim_pow:
    keep x29, x30
    bl prim_binary
    cmp x1, #0
    b.lt full_negative_exponent
    mov x2, #1
full_pow_loop:
    cbz x1, full_pow_done
    tbz x1, #0, full_pow_square
    mul x2, x2, x0
full_pow_square:
    mul x0, x0, x0
    lsr x1, x1, #1
    b full_pow_loop
full_pow_done:
    mov x0, x2
    bl value_push
    resume x29, x30
    ret
prim_equal:
    integer_left
    cmp x0, x16
    cset x16, eq
    ret
prim_not_equal:
    integer_left
    cmp x0, x16
    cset x16, ne
    ret
prim_less:
    integer_left
    cmp x0, x16
    cset x16, lt
    ret
prim_less_equal:
    integer_left
    cmp x0, x16
    cset x16, le
    ret
prim_greater:
    integer_left
    cmp x0, x16
    cset x16, gt
    ret
prim_greater_equal:
    integer_left
    cmp x0, x16
    cset x16, ge
    ret
prim_boolean:
    b value_push
prim_not:
    keep x29, x30
    bl value_pop
    bl value_truthy
    cmp x0, #0
    cset x0, eq
    bl prim_boolean
    resume x29, x30
    ret
prim_and:
    keep x29, x30
    bl prim_binary
    cmp x0, #0
    csel x12, x11, x12, eq
    csel x0, x0, x1, eq
    bl value_push_typed
    resume x29, x30
    ret
prim_or:
    keep x29, x30
    bl prim_binary
    cmp x0, #0
    csel x12, x11, x12, ne
    csel x0, x0, x1, ne
    bl value_push_typed
    resume x29, x30
    ret
prim_if:
    keep x29, x30
    bl prim_binary
    bl value_truthy
    cbz x0, full_if_done
    mov x0, x1
    b call_selected
full_if_done:
    resume x29, x30
    ret
prim_ifelse:
    keep x29, x30
    bl prim_binary
    stp x0, x1, [x18, #16]
    bl value_pop
    bl value_truthy
    ldp x1, x2, [x18, #16]
    cmp x0, #0
    csel x0, x2, x1, eq
call_selected:
    resume x29, x30
    b runtime_call
prim_while:
    keep x19, x20, x29, x30
    bl prim_binary
    mov x19, x0
    mov x20, x1
full_while_test:
    mov x0, x19
    bl runtime_call
    adr x1, throw_pending
    ldr x1, [x1]
    cbnz x1, full_while_done
    bl value_pop
    bl value_truthy
    cbz x0, full_while_done
    mov x0, x20
    bl runtime_call
    adr x1, throw_pending
    ldr x1, [x1]
    cbz x1, full_while_test
full_while_done:
    resume x19, x20, x29, x30
    ret
prim_call:
    keep x29, x30
    bl value_pop
    b call_selected
// Computed names and source spans belong to stationary definitions.
pop_text:
    cbnz x24, scratch_abort
    keep x29, x30
    bl value_pop
    resume x29, x30
copy_text:
    ldr x1, [x0]
    add x0, x0, #8
    b string_new
prim_eval:
    keep x29, x30
    bl pop_text
    bl t0_eval
    resume x29, x30
    ret
prim_print:
    keep x29, x30
    bl value_pop
    bl print_value
    bl newline
    resume x29, x30
    ret
prim_string_print:
    keep x29, x30
    bl value_pop
    bl print_string
    bl newline
    resume x29, x30
    ret
prim_debugger:
    ret
// Install one computed name. T0 decides when to publish a second alias.
prim_bind_action:
    keep x19, x30
    bl pop_text
    mov x19, x0
    bl value_pop
    adr x12, type_block
    bl literal_pair
    mov x3, x1
    mov x0, x19
    adr x1, core_compile_call
    adr x2, core_op_call
    resume x19, x30
    b core_bind
prim_const:
    keep x29, x30
    bl pop_text
    resume x29, x30
    b core_op_define
prim_semicolon:
    keep x29, x30
    bl value_pop
    stp x0, x12, [x18, #16]
    bl pop_text
    resume x29, x30, x1, x12
core_define_literal:
    keep x19, x30
    mov x19, x0
    mov x0, x1
    bl literal_pair
    mov x3, x1
    mov x2, x0
    mov x0, x19
    adr x1, core_compile_op
    resume x19, x30
    b core_bind
// s start end slice$ uses the same clamped byte span as the reader.
prim_slice:
    keep x29, x30
    bl prim_binary
    mov x2, x1
    mov x3, x0
    bl value_pop
    mov x1, x3
    bl core_slice
    resume x29, x30
    b push_string
prim_parse_int:
    keep x29, x30
    bl value_pop
    bl word_parse
    cbz x1, full_invalid_integer
    bl value_push
    resume x29, x30
    ret
prim_to_string:
    keep x29, x30
    bl value_pop
    bl word_format
    bl push_string
    resume x29, x30
    ret
prim_pick:
    keep x29, x30
    bl value_pop
    adr x1, vm_start
    add x1, x1, #values
    sub x1, x22, x1
    lsr x1, x1, #4
    cmp x0, x1
    b.hs full_pick_missing
    stp x16, x13, [x22, #-16]
    sub x1, x22, #16
    lsl x0, x0, #4
    sub x1, x1, x0
    ldp x0, x12, [x1]
    b full_pick_push
full_pick_missing:
    mov x12, #0
    mov x0, #0
full_pick_push:
    bl value_push_typed
    resume x29, x30
    ret
prim_array_start:
    adr x12, str_array_marker
    mov x0, #0
    b value_push_typed
prim_array_end:
    keep x19, x20, x29, x30
    stp x16, x13, [x22, #-16]
    mov x19, x22
    mov x20, #0
    adr x1, str_array_marker
    adr x2, vm_start
    add x2, x2, #values
full_array_find_marker:
    cmp x19, x2
    b.ls full_array_missing_marker
    ldp x3, x0, [x19, #-16]!
    cmp x0, x1
    b.eq full_array_literal_allocate
    add x20, x20, #1
    b full_array_find_marker
full_array_literal_allocate:
    mov x0, x20
    bl array_new
    ldr x1, [x0, #16]
    add x22, x19, #16
    mov x2, x22
full_array_literal_copy:
    cbz x20, full_array_literal_done
    ldp x3, x4, [x2], #16
    stp x3, x4, [x1], #16
    sub x20, x20, #1
    b full_array_literal_copy
full_array_literal_done:
    mov x16, x0
    adr x13, type_array
    resume x19, x20, x29, x30
    ret
full_array_missing_marker:
    adr x0, full_array_syntax_message
    b runtime_error
// Index and container are raw. Only the element carries a live type.
prim_get:
    integer_left
    mov x1, x16
    mov x8, x30
    bl array_get
    mov x16, x0
    mov x13, x12
    ret x8
prim_set:
    mov x8, x30
    bl prim_binary
    mov x3, x0
    mov x4, x1
    bl value_pop
    mov x2, x0
    mov x0, x3
    mov x1, x4
    mov x30, x8
    b array_set
prim_len:
    // Arrays and strings both begin with their length (elements or bytes).
    keep x29, x30
    bl value_pop
    ldr x0, [x0]
    bl value_push
    resume x29, x30
    ret
prim_array_value:
    keep x19, x20, x21, x30
    bl prim_binary
    mov x20, x1
    mov x21, x12
    mov x19, x0
    bl array_new
    ldr x1, [x0, #16]
full_array_value_fill:
    cbz x19, full_array_value_done
    stp x20, x21, [x1], #16
    sub x19, x19, #1
    b full_array_value_fill
full_array_value_done:
    adr x12, type_array
    resume x19, x20, x21, x30
    b value_push_typed
prim_concat:
    keep x29, x30
    bl prim_binary
    bl string_concat
    bl push_string
    resume x29, x30
    ret
prim_string_equal:
    keep x29, x30
    bl prim_binary
    bl string_equal
    bl value_push
    resume x29, x30
    ret
prim_string_less:
    keep x29, x30
    bl prim_binary
    bl string_compare
    cmp x0, #0
    cset x0, lt
    bl value_push
    resume x29, x30
    ret
prim_string_less_equal:
    keep x29, x30
    bl prim_binary
    bl string_compare
    cmp x0, #0
    cset x0, le
    bl value_push
    resume x29, x30
    ret
prim_string_greater:
    keep x29, x30
    bl prim_binary
    bl string_compare
    cmp x0, #0
    cset x0, gt
    bl value_push
    resume x29, x30
    ret
prim_string_greater_equal:
    keep x29, x30
    bl prim_binary
    bl string_compare
    cmp x0, #0
    cset x0, ge
    bl value_push
    resume x29, x30
    ret
prim_string_len:
    keep x29, x30
    bl value_pop
    bl string_point_length
    bl value_push
    resume x29, x30
    ret
prim_char_code:
    keep x29, x30
    bl value_pop
    bl string_from_codepoint
    bl push_string
    resume x29, x30
    ret
// Character positions are byte offsets; malformed UTF8 advances one original byte.
prim_char_at:
    keep x29, x30
    bl prim_binary
    ldr x2, [x0]
    cmp x1, x2
    b.hs full_char_missing
    add x3, x0, #8
    add x0, x3, x1
    add x1, x3, x2
    bl utf8_decode
    bl string_from_codepoint
    b full_char_push
full_char_missing:
    mov x0, #0
    resume x29, x30
    b value_push
full_char_push:
    bl push_string
    resume x29, x30
    ret
// String and byte position -> scalar and next byte position, without boxing.
prim_next_rune:
    keep x19, x30
    bl prim_binary
    ldr x2, [x0]
    add x19, x0, #8
    cmp x1, x2
    b.hs rune_end
    add x0, x19, x1
    add x1, x19, x2
    bl utf8_decode
    sub x19, x1, x19
    b rune_push
rune_end:
    mov x0, #-1
    mov x19, x2
rune_push:
    bl value_push
    mov x0, x19
    resume x19, x30
    b value_push
// String search compares decoded scalars and returns a byte offset for charAt.
prim_string_index_of:
    keep x19, x20, x21, x25, x26, x27, x28, xzr, x29, x30
    bl prim_binary
    ldr x25, [x1]
    add x21, x1, #8
    add x25, x21, x25
    ldr x20, [x0]
    add x19, x0, #8
    add x20, x19, x20
    mov x27, x19
    mov x26, #0
full_index_of_outer:
    mov x9, x21
    mov x28, x27
full_index_of_inner:
    cmp x9, x25
    b.hs full_index_of_found
    cmp x28, x20
    b.hs full_index_of_next
    mov x0, x28
    mov x1, x20
    bl utf8_decode
    mov x10, x0
    mov x28, x1
    mov x0, x9
    mov x1, x25
    bl utf8_decode
    mov x9, x1
    cmp x0, x10
    b.ne full_index_of_next
    b full_index_of_inner
full_index_of_next:
    cmp x27, x20
    b.hs full_index_of_missing
    mov x0, x27
    mov x1, x20
    bl utf8_decode
    mov x27, x1
    sub x26, x27, x19
    b full_index_of_outer
full_index_of_missing:
    mov x26, #-1
full_index_of_found:
    mov x0, x26
    bl value_push
    resume x19, x20, x21, x25, x26, x27, x28, xzr, x29, x30
    ret
prim_depth:
    keep x29, x30
    adr x0, vm_start
    add x0, x0, #values
    sub x0, x22, x0
    lsr x0, x0, #4
    bl value_push
    resume x29, x30
    ret
prim_clear:
    mov x13, #0
    mov x16, #0
    adr x22, vm_start
    add x22, x22, #values
    ret
prim_reset:
    b _start
prim_include:
    keep x19, x20, x29, x30
    bl value_pop
    mov x19, x0
    adr x20, embedded_modules
full_include_loop:
    ldr x1, [x20]
    cbz x1, full_include_missing
    mov x0, x19
    bl string_equal
    cbnz x0, full_include_found
    add x20, x20, #16
    b full_include_loop
full_include_found:
    ldr x0, [x20, #8]
    bl t0_eval
    resume x19, x20, x29, x30
    ret
full_include_missing:
    adr x0, full_include_message
    b runtime_error
full_division_zero:
    adr x0, full_division_message
    b runtime_error
full_negative_exponent:
    adr x0, full_exponent_message
    b runtime_error
full_invalid_integer:
    adr x0, full_integer_message
    b runtime_error
full_division_message:
    .asciz "division by zero"
full_exponent_message:
    .asciz "negative integer exponent"
full_integer_message:
    .asciz "invalid integer"
full_array_syntax_message:
    .asciz "unmatched array close"
full_include_message:
    .asciz "module is not bundled into this image"
.align 3
prim_bit_xor:
    integer_left
    eor x16, x0, x16
    ret
prim_bit_and:
    integer_left
    and x16, x0, x16
    ret
