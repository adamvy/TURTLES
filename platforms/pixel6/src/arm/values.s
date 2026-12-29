// Raw strings: u64 byte length at +0, UTF8 bytes at +8, trailing zero.
// Arbitrary bytes are preserved. Character cursors decode at byte offsets.
// x0 bytes,x1 byte count -> copied string. Embedded zero bytes are valid.
string_from_utf8:
string_new:
    keep x19, x20, x29, x30
    mov x19, x0
    mov x20, x1
    mov x2, #0x10000000
    cmp x1, x2
    b.hs fatal_arena
    add x0, x1, #9
    bl arena_object
    str x20, [x0]
    add x1, x0, #8
full_str_copy:
    cbz x20, full_str_end
    ldrb w2, [x19]
    strb w2, [x1]
    add x19, x19, #1
    add x1, x1, #1
    sub x20, x20, #1
    b full_str_copy
full_str_end:
    strb wzr, [x1]
    resume x19, x20, x29, x30
    ret
string_equal:
    cmp x0, x1
    b.eq full_str_equal_yes
    ldr x2, [x0]
    ldr x3, [x1]
    cmp x2, x3
    b.ne full_str_equal_no
    add x0, x0, #8
    add x1, x1, #8
full_str_equal_loop:
    cbz x2, full_str_equal_yes
    ldrb w3, [x0]
    ldrb w4, [x1]
    cmp w3, w4
    b.ne full_str_equal_no
    add x0, x0, #1
    add x1, x1, #1
    sub x2, x2, #1
    b full_str_equal_loop
full_str_equal_yes:
    mov x0, #1
    ret
full_str_equal_no:
    mov x0, #0
    ret
// UTF8 byte ordering agrees with scalar ordering for valid encodings.
string_compare:
    ldr x2, [x0]
    ldr x3, [x1]
    add x0, x0, #8
    add x1, x1, #8
full_str_compare_loop:
    cbz x2, full_str_compare_a_end
    cbz x3, full_str_compare_greater
    ldrb w4, [x0]
    ldrb w5, [x1]
    cmp w4, w5
    b.lo full_str_compare_less
    b.hi full_str_compare_greater
    add x0, x0, #1
    add x1, x1, #1
    sub x2, x2, #1
    sub x3, x3, #1
    b full_str_compare_loop
full_str_compare_a_end:
    cbnz x3, full_str_compare_less
    mov x0, #0
    ret
full_str_compare_less:
    mov x0, #-1
    ret
full_str_compare_greater:
    mov x0, #1
    ret
string_concat:
    keep x19, x20, x29, x30
    mov x19, x0
    mov x20, x1
    ldr x0, [x19]
    ldr x1, [x20]
    adds x0, x0, x1
    b.cs fatal_arena
    adds x0, x0, #9
    b.cs fatal_arena
    bl arena_object
    ldr x2, [x19]
    ldr x3, [x20]
    add x1, x2, x3
    str x1, [x0]
    add x1, x0, #8
    add x19, x19, #8
    add x20, x20, #8
full_concat_first:
    cbz x2, full_concat_second
    ldrb w4, [x19]
    strb w4, [x1]
    add x19, x19, #1
    add x1, x1, #1
    sub x2, x2, #1
    b full_concat_first
full_concat_second:
    cbz x3, full_concat_end
    ldrb w4, [x20]
    strb w4, [x1]
    add x20, x20, #1
    add x1, x1, #1
    sub x3, x3, #1
    b full_concat_second
full_concat_end:
    strb wzr, [x1]
    resume x19, x20, x29, x30
    ret

// x0 pointer < x1 end -> x0 scalar, x1 next pointer. Clobbers x2..x8.
// Malformed UTF8 consumes exactly one byte and yields U+FFFD, like Go's rune decoder.
utf8_decode:
    add x2, x0, #1
    ldrb w3, [x0]
    cmp x3, #128
    b.lo full_decode_ascii
    cmp x3, #0xc2
    b.lo full_decode_invalid
    cmp x3, #0xe0
    b.lo full_decode_two
    cmp x3, #0xf0
    b.lo full_decode_three
    cmp x3, #0xf5
    b.hs full_decode_invalid
    and x4, x3, #7
    mov x6, #3
    mov x7, #0x10000
    b full_decode_continue
full_decode_three:
    and x4, x3, #15
    mov x6, #2
    mov x7, #0x800
    b full_decode_continue
full_decode_two:
    and x4, x3, #31
    mov x6, #1
    mov x7, #128
full_decode_continue:
    mov x5, x2
full_decode_next:
    cmp x5, x1
    b.hs full_decode_invalid
    ldrb w8, [x5]
    and x0, x8, #0xc0
    cmp x0, #0x80
    b.ne full_decode_invalid
    add x5, x5, #1
    lsl x4, x4, #6
    and x8, x8, #63
    orr x4, x4, x8
    sub x6, x6, #1
    cbnz x6, full_decode_next
    cmp x4, x7
    b.lo full_decode_invalid
    mov x0, #0x110000
    cmp x4, x0
    b.hs full_decode_invalid
    mov x0, #0xd800
    cmp x4, x0
    b.lo full_decode_done
    mov x0, #0xe000
    cmp x4, x0
    b.lo full_decode_invalid
full_decode_done:
    mov x0, x4
    mov x1, x5
    ret
full_decode_ascii:
    mov x0, x3
    mov x1, x2
    ret
full_decode_invalid:
    mov x0, #0xfffd
    mov x1, x2
    ret

// x0 pointer,x1 end -> count. Preserves x19..x28, like all string helpers.
utf8_count:
    keep x19, x20, x21, x30
    mov x19, x0
    mov x20, x1
    mov x21, #0
full_count_next:
    cmp x19, x20
    b.hs full_count_done
    mov x0, x19
    mov x1, x20
    bl utf8_decode
    mov x19, x1
    add x21, x21, #1
    b full_count_next
full_count_done:
    mov x0, x21
    resume x19, x20, x21, x30
    ret
string_point_length:
    ldr x1, [x0]
    add x0, x0, #8
    add x1, x0, x1
    b utf8_count

// x0 scalar -> UTF8 string. Invalid scalar values become U+FFFD.
string_from_codepoint:
    keep x29, x30
    cmp x0, #0
    b.lt full_codepoint_invalid
    mov x1, #0x110000
    cmp x0, x1
    b.hs full_codepoint_invalid
    mov x1, #0xd800
    cmp x0, x1
    b.lo full_codepoint_valid
    mov x1, #0xe000
    cmp x0, x1
    b.hs full_codepoint_valid
full_codepoint_invalid:
    mov x0, #0xfffd
full_codepoint_valid:
    add x3, x18, #16
    mov x1, #1
    cmp x0, #128
    b.lo full_codepoint_last
    cmp x0, #0x800
    b.lo full_codepoint_two
    cmp x0, #0x10000
    b.lo full_codepoint_three
    lsr x2, x0, #18
    orr x2, x2, #0xf0
    strb w2, [x3]
    add x3, x3, #1
    add x1, x1, #1
    b full_codepoint_three_tail
full_codepoint_three:
    lsr x2, x0, #12
    orr x2, x2, #0xe0
    b full_codepoint_store_three
full_codepoint_three_tail:
    lsr x2, x0, #12
    and x2, x2, #63
    orr x2, x2, #128
full_codepoint_store_three:
    strb w2, [x3]
    add x3, x3, #1
    add x1, x1, #1
    b full_codepoint_two_tail
full_codepoint_two:
    lsr x2, x0, #6
    orr x2, x2, #0xc0
    b full_codepoint_store_two
full_codepoint_two_tail:
    lsr x2, x0, #6
    and x2, x2, #63
    orr x2, x2, #128
full_codepoint_store_two:
    strb w2, [x3]
    add x3, x3, #1
    add x1, x1, #1
    and x0, x0, #63
    orr x0, x0, #128
full_codepoint_last:
    strb w0, [x3]
    add x0, x18, #16
    bl string_new
    resume x29, x30
    ret
print_string:
    keep x19, x20, x29, x30
    ldr x20, [x0]
    add x19, x0, #8
full_print_string_next:
    cbz x20, full_print_string_done
    ldrb w0, [x19]
    bl uart_putc
    add x19, x19, #1
    sub x20, x20, #1
    b full_print_string_next
full_print_string_done:
    resume x19, x20, x29, x30
    ret

// Control flow and equality interpret raw words without a type tag.
value_truthy:
    cmp x0, #0
    cset x0, ne
    ret
value_equal:
    cmp x0, x1
    cset x0, eq
    ret

// Arrays hold pairs. Definitions (capacity bit 62) hold raw instruction words.
// Count elements in the header, words in the backing allocation.
array_new:
    lsl x1, x0, #1
    b array_allocate
array_new_words:
    mov x1, x0
array_allocate:
    keep x19, x20, x21, x30
    mov x19, x1
    mov x21, x0
    mov x1, #0x0fffffff
    cmp x21, x1
    b.hi full_array_bad_length
    mov x0, #24
    bl arena_object
    mov x20, x0
    stp x21, x21, [x20]
    lsl x0, x19, #3
    bl arena_object
    str x0, [x20, #16]
full_array_init:
    cbz x19, full_array_init_done
    str xzr, [x0], #8
    sub x19, x19, #1
    b full_array_init
full_array_init_done:
    mov x0, x20
    resume x19, x20, x21, x30
    ret
full_array_bad_length:
    adr x0, full_bad_length_message
    b runtime_error

// x0 array,x1 index -> x0 array. Grow checked; old backing is not collected.
array_ensure:
    mov x11, #0           // definition bodies contain raw words
array_ensure_value:
    keep x19, x20, x21, x25, x29, x30
    mov x19, x0
    mov x2, #0x0ffffffe
    cmp x1, x2
    b.hi full_array_bad_length
    add x20, x1, #1
    ldr x2, [x19]
    cmp x20, x2
    b.ls full_array_ensure_done
    ldr x21, [x19, #8]
    and x21, x21, #0x0fffffff
    cmp x20, x21
    b.ls full_array_set_length
    // Never rebind a stationary array to temporary or movable backing.
    cbz x24, array_can_grow
    ldr x1, [x24, #96]
    cbz x1, scratch_abort
    cmp x19, x1
    b.lo scratch_abort
    cmp x19, x23
    b.hs scratch_abort
array_can_grow:
    lsl x21, x21, #1
    cmp x21, x20
    csel x21, x21, x20, hs
    mov x1, #0x0fffffff
    cmp x21, x1
    csel x21, x21, x20, ls
    cmp x11, #0
    cset x25, ne           // log2(words per element)
    lsl x0, x21, x25
    lsl x0, x0, #3
    bl arena_object
    ldr x2, [x19, #16]
    ldr x3, [x19]
    str x0, [x19, #16]
    orr x4, x21, #0x4000000000000000
    cmp x25, #0
    csel x4, x4, x21, eq
    str x4, [x19, #8]
    lsl x3, x3, x25
    lsl x21, x21, x25
full_array_grow_copy:
    cbz x3, full_array_grow_fill
    ldr x4, [x2], #8
    str x4, [x0], #8
    sub x3, x3, #1
    sub x21, x21, #1
    b full_array_grow_copy
full_array_grow_fill:
    cbz x21, full_array_set_length
    str xzr, [x0], #8
    sub x21, x21, #1
    b full_array_grow_fill
full_array_set_length:
    str x20, [x19]
full_array_ensure_done:
    mov x0, x19
    resume x19, x20, x21, x25, x29, x30
    ret
// x0 array,x1 index -> element, or zero if the index is out of bounds.
array_get:
    mov x12, #0
    ldr x2, [x0]
    cmp x1, x2
    b.hs full_array_get_missing
    ldp x3, x2, [x0, #8]
    tbnz x3, #63, vector_load
    tbnz x3, #62, array_get_word
    add x2, x2, x1, lsl #4
    ldp x0, x12, [x2]
    ret
array_get_word:
    ldr x0, [x2, x1, lsl #3]
    ret
full_array_get_missing:
    mov x0, #0
    ret
// x0 array,x1 index,x2 element -> x0 array.
array_set:
    ldr x3, [x0, #8]
    tbnz x3, #63, vector_store
    keep x19, x20, x21, x25, x29, x30
    mov x19, x1
    mov x20, x2
    mov x21, x12
    tst x3, #0x4000000000000000
    cset x11, eq
    mov x25, x11
    bl array_ensure_value
    ldr x1, [x0, #16]
    cbz x25, array_set_word
    cbz x24, write_element
    mov x3, x0
    mov x4, x20
    mov x5, x21
    bl check_store
write_element:
    add x1, x1, x19, lsl #4
    stp x20, x21, [x1]
    b array_set_done
array_set_word:
    str x20, [x1, x19, lsl #3]
array_set_done:
    resume x19, x20, x21, x25, x29, x30
    ret

// Display a signed integer. Strings have their separate print_string operation.
print_value:
    keep x29, x30
    bl word_format
    bl print_string
    resume x29, x30
    ret
full_bad_length_message:
    .asciz "array length or index out of range"
.align 3
