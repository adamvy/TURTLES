// Guest-resident T0 compiler and flat instruction VM.
// A dictionary entry is a compile function and its captures, like scope[name]
// in t0.js. Layout: previous, name, compile, handler, operand, defining scope.

core_init:
    stp x19, x20, [sp, #-32]!
    stp x29, x30, [sp, #16]
    mov x0, #32
    bl arena_alloc
    str xzr, [x0]
    str xzr, [x0, #8]
    mov x1, #0
    str x1, [x0, #16]
    str xzr, [x0, #24]
    adr x1, global_scope
    str x0, [x1]
    adr x1, compiler_scope
    str x0, [x1]
    adr x1, current_frame
    str xzr, [x1]
    bl core_reset_builders
    adr x0, outer_builder
    mov x1, #-1
    str x1, [x0]
    adr x1, compiler_index
    str xzr, [x1]
    adr x1, compiler_input
    mov x0, #0
    str x0, [x1]
    adr x1, throw_pending
    str xzr, [x1]
    adr x1, throw_value
    mov x0, #0
    str x0, [x1]
    adr x19, primitive_table
core_init_primitive_next:
    ldr x0, [x19]
    cbz x0, core_init_special_begin
    ldr x2, [x19, #8]
    adr x1, core_compile_op
    mov x3, #0
    bl core_bind
    add x19, x19, #16
    b core_init_primitive_next
core_init_special_begin:
    adr x19, core_special_table
core_init_special_next:
    ldr x0, [x19]
    cbz x0, core_init_done
    ldr x1, [x19, #8]
    mov x2, #0
    mov x3, #0
    bl core_bind
    add x19, x19, #16
    b core_init_special_next
core_init_done:
    ldp x29, x30, [sp, #16]
    ldp x19, x20, [sp], #32
    ret

// Add a binding at the current compiler scope. Rebinding keeps already
// compiled instructions intact. x0 name, x1 compile, x2 handler, x3 operand.
core_bind:
    stp x19, x20, [sp, #-64]!
    stp x21, x25, [sp, #16]
    stp x26, x30, [sp, #32]
    mov x19, x0
    mov x20, x1
    mov x21, x2
    mov x25, x3
    adr x0, compiler_scope
    ldr x26, [x0]
    mov x0, #48
    bl arena_alloc
    ldr x1, [x26, #8]
    str x1, [x0]
    str x19, [x0, #8]
    str x20, [x0, #16]
    str x21, [x0, #24]
    str x25, [x0, #32]
    str x26, [x0, #40]
    str x0, [x26, #8]
    ldp x26, x30, [sp, #32]
    ldp x21, x25, [sp, #16]
    ldp x19, x20, [sp], #64
    ret

// :name emits a literal. ::name also binds &name to the same literal,
// and makes name itself compile a call.
core_define:
    cbz x2, core_define_literal
    stp x19, x30, [sp, #-16]!
    mov x3, x1
    adr x1, core_compile_call
    adr x2, core_op_call
    bl core_bind
    mov x19, x0
    adr x0, core_str_ampersand
    ldr x1, [x19, #8]
    bl string_concat
    ldr x1, [x19, #32]
    ldp x19, x30, [sp], #16
core_define_literal:
    mov x3, x1
    adr x1, core_compile_op
    adr x2, core_op_literal
    b core_bind

core_lookup:
    stp x19, x20, [sp, #-48]!
    stp x21, x30, [sp, #16]
    mov x19, x0
    adr x0, compiler_scope
    ldr x20, [x0]
core_lookup_scope:
    cbz x20, core_lookup_missing
    ldr x21, [x20, #8]
core_lookup_entry:
    cbz x21, core_lookup_parent
    mov x0, x19
    ldr x1, [x21, #8]
    bl string_equal
    cbnz x0, core_lookup_found
    ldr x21, [x21]
    b core_lookup_entry
core_lookup_parent:
    ldr x20, [x20]
    b core_lookup_scope
core_lookup_found:
    mov x0, x21
    b core_lookup_done
core_lookup_missing:
    mov x0, #0
core_lookup_done:
    ldp x21, x30, [sp, #16]
    ldp x19, x20, [sp], #48
    ret

// Scopes retain own ip properties and inherit input, as Object.create(scope)
// does upstream. Fields +16/+24 are private extensions to the public prefix:
// ownInput=0 inherits; ownIndex=-1 inherits. Mirror the active scope in cells
// used by the compiler and primitives.
core_scope_refresh:
    adr x0, compiler_scope
    ldr x0, [x0]
    mov x1, x0
core_scope_input_parent:
    cbz x1, core_scope_input_missing
    ldr x2, [x1, #16]
    cbnz x2, core_scope_input_found
    ldr x1, [x1]
    b core_scope_input_parent
core_scope_input_missing:
    mov x2, #0
core_scope_input_found:
    adr x1, compiler_input
    str x2, [x1]
    mov x1, x0
core_scope_index_parent:
    cbz x1, core_scope_index_missing
    ldr x2, [x1, #24]
    cmp x2, #0
    b.ge core_scope_index_found
    ldr x1, [x1]
    b core_scope_index_parent
core_scope_index_missing:
    mov x2, #0
core_scope_index_found:
    adr x1, compiler_index
    str x2, [x1]
    ret

// x0 str,x1 start,x2 end -> copied substring using compiler byte offsets.
core_slice:
    ldr x3, [x0]
    cmp x1, #0
    csel x1, xzr, x1, lt
    cmp x2, #0
    csel x2, xzr, x2, lt
    cmp x1, x3
    csel x1, x3, x1, hi
    cmp x2, x3
    csel x2, x3, x2, hi
    cmp x1, x2
    csel x4, x1, x2, ls
    csel x5, x2, x1, ls
    add x0, x0, #8
    add x0, x0, x4
    sub x1, x5, x4
    b string_new

core_is_space:
    cmp x0, #9
    b.lo core_space_no
    cmp x0, #13
    b.ls core_space_yes
    cmp x0, #32
    b.eq core_space_yes
    cmp x0, #160
    b.eq core_space_yes
    mov x1, #0x1680
    cmp x0, x1
    b.eq core_space_yes
    mov x1, #0x2000
    cmp x0, x1
    b.lo core_space_no
    mov x1, #0x200a
    cmp x0, x1
    b.ls core_space_yes
    mov x1, #0x2028
    cmp x0, x1
    b.eq core_space_yes
    add x1, x1, #1
    cmp x0, x1
    b.eq core_space_yes
    mov x1, #0x202f
    cmp x0, x1
    b.eq core_space_yes
    mov x1, #0x205f
    cmp x0, x1
    b.eq core_space_yes
    mov x1, #0x3000
    cmp x0, x1
    b.eq core_space_yes
    mov x1, #0xfeff
    cmp x0, x1
    b.eq core_space_yes
core_space_no:
    mov x0, #0
    ret
core_space_yes:
    mov x0, #1
    ret

core_read_char:
    stp x19, x30, [sp, #-16]!
    adr x1, compiler_input
    ldr x1, [x1]
    cbz x1, core_read_char_end
    adr x2, compiler_index
    ldr x3, [x2]
    ldr x4, [x1]
    cmp x3, x4
    b.hs core_read_char_end
    add x19, x1, #8
    add x0, x19, x3
    add x1, x19, x4
    bl utf8_decode
    sub x3, x1, x19
    adr x2, compiler_index
    str x3, [x2]
    adr x4, compiler_scope
    ldr x4, [x4]
    str x3, [x4, #24]
    ldp x19, x30, [sp], #16
    ret
core_read_char_end:
    mov x0, #-1
    ldp x19, x30, [sp], #16
    ret

core_read_symbol:
    stp x19, x20, [sp, #-64]!
    stp x21, x25, [sp, #16]
    stp x26, x30, [sp, #32]
    adr x0, compiler_input
    ldr x19, [x0]
    cbz x19, core_read_symbol_empty
    adr x0, compiler_index
    ldr x20, [x0]
    ldr x21, [x19]
    mov x25, #-1
core_read_symbol_next:
    cmp x20, x21
    b.hs core_read_symbol_eof
    mov x26, x20
    add x0, x19, #8
    add x1, x0, x21
    add x0, x0, x20
    bl utf8_decode
    sub x20, x1, x19
    sub x20, x20, #8
    bl core_is_space
    cbz x0, core_read_symbol_character
    cmp x25, #0
    b.lt core_read_symbol_next
    b core_read_symbol_finish
core_read_symbol_character:
    cmp x25, #0
    b.ge core_read_symbol_next
    mov x25, x26
    b core_read_symbol_next
core_read_symbol_eof:
    mov x26, x20
core_read_symbol_finish:
    adr x0, compiler_token_start
    str x25, [x0]
    adr x0, compiler_index
    str x20, [x0]
    adr x1, compiler_scope
    ldr x1, [x1]
    str x20, [x1, #24]
    cmp x25, #0
    b.lt core_read_symbol_empty
    mov x0, x19
    mov x1, x25
    mov x2, x26
    bl core_slice
    b core_read_symbol_done
core_read_symbol_empty:
    adr x0, core_str_empty
core_read_symbol_done:
    ldp x26, x30, [sp, #32]
    ldp x21, x25, [sp, #16]
    ldp x19, x20, [sp], #64
    ret

// Source evaluation always uses an immediate sink, even when requested by a
// compile-time i[ block. Input, index and builder are restored on returns.
t0_eval:
    mov x1, #0
    b core_eval_source
// Compile generated source into the caller's builder and lexical scope. A
// zero builder naturally retains immediate evaluation at the top level.
core_compile_source:
    adr x1, compiler_builder
    ldr x1, [x1]
core_eval_source:
    mov x17, sp
    sub x17, x17, #96
    adr x18, vm_start
    add x18, x18, #native_limit
    cmp x17, x18
    b.lo fatal_native
    stp x19, x20, [sp, #-64]!
    stp x21, x25, [sp, #16]
    stp x26, x30, [sp, #32]
    stp x27, x28, [sp, #48]
    mov x25, x0
    mov x27, x1
    adr x0, compiler_input
    ldr x19, [x0]
    str x25, [x0]
    adr x0, compiler_scope
    ldr x26, [x0]
    str x25, [x26, #16]
    adr x0, compiler_index
    ldr x20, [x0]
    str xzr, [x0]
    str xzr, [x26, #24]
    adr x0, compiler_builder
    ldr x21, [x0]
    str x27, [x0]
core_eval_next:
    adr x0, throw_pending
    ldr x0, [x0]
    cbnz x0, core_eval_done
    bl core_read_symbol
    ldr x1, [x0]
    cbz x1, core_eval_done
    bl compile_symbol
    b core_eval_next
core_eval_done:
    adr x0, compiler_input
    str x19, [x0]
    str x19, [x26, #16]
    adr x0, compiler_index
    str x20, [x0]
    str x20, [x26, #24]
    adr x0, compiler_builder
    str x21, [x0]
    ldp x27, x28, [sp, #48]
    ldp x26, x30, [sp, #32]
    ldp x21, x25, [sp, #16]
    ldp x19, x20, [sp], #64
    ret

// The native stack grows down from 0x40c00000. The compiler stack grows
// up from there to the arena. A definition starts with a T0 array of pairs.
// While open, +24 and +48 save the previous stack pointer and builder.
// The destination can differ from the innermost builder during i[ ... ].
core_reset_builders:
    adr x0, compiler_builder
    str xzr, [x0]
    adr x0, compiler_stack
    adr x1, vm_start
    add x1, x1, #native_top
    stp x1, xzr, [x0]
    ret

// x0 = optional source span size. Switch tables use the same builder.
core_begin:
    stp x19, x30, [sp, #-16]!
    mov x19, x0
    add x0, x0, #56
    bl arena_alloc
    add x0, x0, x19
    adr x1, compiler_stack
    ldp x2, x3, [x1]
    stp xzr, xzr, [x0]
    stp x2, x2, [x0, #16]
    str x3, [x0, #48]
    str x0, [x1, #8]
    adr x1, compiler_builder
    str x0, [x1]
    ldp x19, x30, [sp], #16
    ret

core_rewind:
    ldr x1, [x0, #24]
    ldr x2, [x0, #48]
    adr x3, compiler_stack
    stp x1, x2, [x3]
    ret

// Freeze the scratch slice once. An outer emit may already have moved
// the array to the arena while a nested block was under construction.
core_finish:
    stp x19, x30, [sp, #-16]!
    bl core_rewind
    mov x19, x0
    ldr x1, [x19, #8]
    cbnz x1, core_finished
    ldr x0, [x19]
    cbz x0, core_empty_body
    str x0, [x19, #8]
    lsl x0, x0, #3
    bl arena_alloc
    ldr x1, [x19, #16]
    str x0, [x19, #16]
    ldr x2, [x19]
core_copy_ops:
    ldp x3, x4, [x1], #16
    stp x3, x4, [x0], #16
    subs x2, x2, #2
    b.ne core_copy_ops
    b core_finished
core_empty_body:
    str xzr, [x19, #16]
core_finished:
    adr x1, interpret
    str x1, [x19, #32]
    mov x0, x19
    ldp x19, x30, [sp], #16
    ret

// x0 handler, x1 operand. The immediate sink simply calls the handler.
core_emit:
    adr x2, compiler_builder
    ldr x2, [x2]
    cbz x2, core_emit_immediate
    adr x3, compiler_stack
    ldp x4, x5, [x3]
    cmp x2, x5
    b.ne core_emit_array
    ldp x5, x6, [x2]
    cbnz x6, core_emit_array
    adr x6, vm_start
    add x6, x6, #arena
    cmp x4, x6
    b.hs core_emit_array       // spill a large body into the arena
    stp x0, x1, [x4], #16
    str x4, [x3]
    add x5, x5, #2
    str x5, [x2]
    ret
core_emit_immediate:
    adr x2, throw_pending
    ldr x2, [x2]
    cbnz x2, core_emit_skip
    mov x2, x0
    mov x0, x1
    br x2
core_emit_skip:
    ret

// Late emit and out-of-order emit use normal array growth. The definition
// stays fixed, so every closure sees the append and loses its cached entry.
core_emit_array:
    stp x0, x1, [sp, #-32]!
    stp x19, x30, [sp, #16]
    mov x0, x2
    ldr x19, [x0]
    add x1, x19, #1
    bl array_ensure
    ldr x1, [x0, #16]
    add x1, x1, x19, lsl #3
    ldp x2, x3, [sp]
    stp x2, x3, [x1]
    adr x1, interpret
    str x1, [x0, #32]
    ldp x19, x30, [sp, #16]
    add sp, sp, #32
    ret

// x0 closure, x1 shared definition. All entries return to the same caller.
runtime_call:
    mov x17, sp
    sub x17, x17, #128
    adr x18, vm_start
    add x18, x18, #native_limit
    cmp x17, x18
    b.lo fatal_native
    ldr x1, [x0]
    ldr x2, [x1, #32]
    br x2
interpret:
    mov x2, #0
// Native code can enter with a body in x2 and reuse the normal frame.
// x21 is the cell at which to resume interpretation when the body returns.
enter_frame:
    stp x19, x20, [sp, #-80]!
    stp x21, x25, [sp, #16]
    stp x26, x27, [sp, #32]
    stp x28, x30, [sp, #48]
    mov x19, x2
    mov x20, x1
    ldr x27, [x0, #8]
    ldr x21, [x20, #40]
    // A tagged leaf cannot publish a closure. Two unused saved-frame cells suffice.
    tbz x19, #0, normal_frame
    sub x19, x19, #1
    cmp x21, #1
    b.ne normal_frame
    add x25, sp, #64
    b frame_ready
normal_frame:
    add x0, x21, #1
    lsl x0, x0, #3
    bl arena_alloc
    mov x25, x0
frame_ready:
    str x27, [x25]
    // Arguments are initialized by the pop loop. Only zero extra slots.
    ldr x27, [x20, #24]
    add x26, x27, #1
core_call_initialize:
    cmp x26, x21
    b.hi core_call_parameters
    str xzr, [x25, x26, lsl #3]
    add x26, x26, #1
    b core_call_initialize
core_call_parameters:
    mov x26, #1
core_call_parameter_next:
    cmp x26, x27
    b.hi core_call_execute
    bl value_pop
    str x0, [x25, x26, lsl #3]
    add x26, x26, #1
    b core_call_parameter_next
core_call_execute:
    adr x0, current_frame
    ldr x28, [x0]
    str x25, [x0]
    // Only reload the array at its old end. An eval in this very block
    // can append instructions and move the backing store while we run.
    adr x26, throw_pending
    mov x21, #0
    cbz x19, core_resume
    ldr x21, [x20]
    blr x19
    ldr x0, [x26]
    cbnz x0, core_call_throw
core_resume:
    ldr x0, [x20]
    cmp x21, x0
    b.hs core_call_restore
    ldr x25, [x20, #16]
    add x19, x25, x21, lsl #3
    mov x21, x0
    add x25, x25, x21, lsl #3
core_execute_next:
    ldp x1, x0, [x19], #16
    blr x1
    ldr x0, [x26]
    cbnz x0, core_call_throw
    cmp x19, x25
    b.lo core_execute_next
    b core_resume
core_call_throw:
    adr x0, throw_value
    ldr x0, [x0]
    ldr x1, [x20, #48]
    bl string_equal
    cbz x0, core_call_restore
    adr x0, throw_pending
    str xzr, [x0]
core_call_restore:
    adr x0, current_frame
    str x28, [x0]
    ldp x28, x30, [sp, #48]
    ldp x26, x27, [sp, #32]
    ldp x21, x25, [sp, #16]
    ldp x19, x20, [sp], #80
    ret

core_op_call:
    // Equivalent to pushing this closure followed by ordinary ().
    adr x1, vm_start
    add x1, x1, #end_values
    cmp x22, x1
    b.hs fatal_stack
    b runtime_call
core_op_literal:
    b value_push
core_op_closure:
    stp x19, x20, [sp, #-32]!
    stp x29, x30, [sp, #16]
    mov x19, x0
    adr x0, current_frame
    ldr x20, [x0]
    mov x0, #16
    bl heap_alloc
    str x19, [x0]
    str x20, [x0, #8]
    bl value_push
    ldp x29, x30, [sp, #16]
    ldp x19, x20, [sp], #32
    ret
core_op_define:
    mov x1, #0
    b core_define_value
core_op_define_call:
    mov x1, #1
core_define_value:
    stp x19, x20, [sp, #-32]!
    stp x29, x30, [sp, #16]
    mov x19, x0
    mov x20, x1
    bl value_pop
    mov x1, x0
    mov x0, x19
    mov x2, x20
    bl core_define
    ldp x29, x30, [sp, #16]
    ldp x19, x20, [sp], #32
    ret
core_op_method:
    stp x19, x20, [sp, #-32]!
    stp x29, x30, [sp, #16]
    mov x20, x0
    bl value_pop
    mov x19, x0
    bl value_push
    mov x0, x20
    bl value_push
    mov x0, x19
    bl value_push
    ldp x29, x30, [sp, #16]
    ldp x19, x20, [sp], #32
    ret
core_op_throw:
    adr x1, throw_value
    str x0, [x1]
    adr x1, throw_pending
    mov x0, #1
    str x0, [x1]
    ret
core_op_input:
    adr x0, compiler_input
    ldr x0, [x0]
    b value_push
core_op_ip:
    stp x29, x30, [sp, #-16]!
    // Source cursors use byte offsets, like charAt and PStream.pos.
    adr x0, compiler_index
    ldr x0, [x0]
    bl value_push
    ldp x29, x30, [sp], #16
    ret

core_local_address:
    // Low 32 bits are the slot, high 32 bits the lexical depth.
    and x1, x0, #0xffffffff
    lsr x2, x0, #32
    adr x0, current_frame
    ldr x0, [x0]
core_local_parent:
    cbz x0, core_error_frame
    cbz x2, core_local_found
    ldr x0, [x0]
    sub x2, x2, #1
    b core_local_parent
core_local_found:
    add x0, x0, x1, lsl #3
    ret
core_op_local_read:
    stp x29, x30, [sp, #-16]!
    bl core_local_address
    ldr x0, [x0]
    bl value_push
    ldp x29, x30, [sp], #16
    ret
core_op_local_write:
    stp x19, x30, [sp, #-16]!
    bl core_local_address
    mov x19, x0
    bl value_pop
    str x0, [x19]
    ldp x19, x30, [sp], #16
    ret
core_op_local_increment:
    mov x1, #1
    b core_local_change
core_op_local_decrement:
    mov x1, #-1
core_local_change:
    stp x19, x20, [sp, #-32]!
    stp x29, x30, [sp, #16]
    mov x20, x1
    bl core_local_address
    mov x19, x0
    ldr x0, [x19]
    add x0, x0, x20
    str x0, [x19]
    ldp x29, x30, [sp, #16]
    ldp x19, x20, [sp], #32
    ret

core_dynamic_lookup:
    stp x19, x30, [sp, #-16]!
    bl core_lookup
    cbz x0, core_error_unknown
    adr x1, compiler_builder
    ldr x19, [x1]
    str xzr, [x1]
    bl core_compile_entry
    adr x0, compiler_builder
    str x19, [x0]
    ldp x19, x30, [sp], #16
    ret
core_op_scope_lookup:
    stp x19, x20, [sp, #-32]!
    stp x29, x30, [sp, #16]
    mov x19, x0
    bl value_pop
    adr x1, compiler_scope
    ldr x20, [x1]
    str x19, [x1]
    stp x0, xzr, [sp, #-16]!
    bl core_scope_refresh
    ldp x0, xzr, [sp], #16
    bl core_dynamic_lookup
    adr x0, compiler_scope
    str x20, [x0]
    bl core_scope_refresh
    ldp x29, x30, [sp, #16]
    ldp x19, x20, [sp], #32
    ret

// Invoke the binding's compiler with the binding itself in x0.
core_compile_entry:
    ldr x1, [x0, #16]
    br x1

// Primitives, literals and named returns each emit a fixed instruction.
core_compile_op:
    ldp x0, x1, [x0, #24]
    b core_emit

core_compile_local:
    adr x3, compiler_scope
    ldr x3, [x3]
    ldr x4, [x0, #40]
    mov x2, #0
core_compile_local_depth:
    cmp x3, x4
    b.eq core_compile_slot
    cbz x3, core_error_frame
    ldr x3, [x3]
    add x2, x2, #1
    b core_compile_local_depth
core_compile_slot:
    ldp x0, x1, [x0, #24]
    add x1, x1, x2, lsl #32
    b core_emit

core_compile_call:
    // Only fuse in a block, and only when () still means prim_call.
    stp x19, x30, [sp, #-16]!
    mov x19, x0
    adr x0, compiler_builder
    ldr x0, [x0]
    cbz x0, core_compile_call_expanded
    adr x0, core_str_call
    bl core_lookup
    cbz x0, core_compile_call_expanded
    ldp x1, x2, [x0, #16]
    adr x3, core_compile_op
    cmp x1, x3
    b.ne core_compile_call_expanded
    adr x3, prim_call
    cmp x2, x3
    b.ne core_compile_call_expanded
    mov x0, x19
    ldp x19, x30, [sp], #16
    b core_compile_op
core_compile_call_expanded:
    adr x0, core_op_literal
    ldr x1, [x19, #32]
    bl core_emit
    adr x0, core_str_call
    ldp x19, x30, [sp], #16
    b compile_symbol

compile_symbol:
    mov x17, sp
    sub x17, x17, #128
    adr x18, vm_start
    add x18, x18, #native_limit
    cmp x17, x18
    b.lo fatal_native
    stp x19, x20, [sp, #-64]!
    stp x21, x25, [sp, #16]
    stp x26, x30, [sp, #32]
    mov x19, x0
    bl core_lookup
    cbz x0, core_symbol_fallback
    bl core_compile_entry
    b core_symbol_done
core_symbol_fallback:
    ldr x20, [x19]
    cbz x20, core_error_unknown
    ldrb w21, [x19, #8]
    cmp x21, #46
    b.eq core_symbol_method
    cmp x21, #58
    b.eq core_symbol_definition
    add x0, x19, #7
    add x0, x0, x20
    ldrb w0, [x0]
    cmp x0, #58
    b.eq core_symbol_name
    cmp x21, #48
    b.lo core_symbol_negative
    cmp x21, #57
    b.ls core_symbol_number
core_symbol_negative:
    cmp x21, #45
    b.ne core_symbol_quote
    cmp x20, #1
    b.hi core_symbol_number
core_symbol_quote:
    cmp x21, #39
    b.eq core_symbol_quoted_name
    adr x0, core_dynamic_lookup
    mov x1, x19
    bl core_emit
    b core_symbol_done
core_symbol_method:
    mov x0, x19
    mov x1, #1
    mov x2, x20
    bl core_slice
    mov x1, x0
    adr x0, core_op_method
    bl core_emit
    adr x0, core_str_call
    bl compile_symbol
    adr x0, core_str_call
    bl compile_symbol
    b core_symbol_done
core_symbol_definition:
    adr x25, core_op_define
    mov x1, #1
    cmp x20, #2
    b.lo core_symbol_definition_slice
    ldrb w0, [x19, #9]
    cmp x0, #58
    b.ne core_symbol_definition_slice
    adr x25, core_op_define_call
    mov x1, #2
core_symbol_definition_slice:
    mov x0, x19
    mov x2, x20
    bl core_slice
    mov x1, x0
    mov x0, x25
    bl core_emit
    b core_symbol_done
core_symbol_name:
    mov x0, x19
    mov x1, #0
    sub x2, x20, #1
    bl core_slice
    b core_symbol_literal
core_symbol_quoted_name:
    mov x0, x19
    mov x1, #1
    mov x2, x20
    bl core_slice
    b core_symbol_literal
core_symbol_number:
    mov x0, x19
    bl word_parse
    cbz x1, core_error_integer
core_symbol_literal:
    mov x1, x0
    adr x0, core_op_literal
    bl core_emit
core_symbol_done:
    ldp x26, x30, [sp, #32]
    ldp x21, x25, [sp, #16]
    ldp x19, x20, [sp], #64
    ret

// Compile four accessor bindings for a parameter or let-local.
core_define_local:
    stp x19, x20, [sp, #-32]!
    stp x29, x30, [sp, #16]
    mov x19, x0
    mov x20, x1
    adr x1, core_compile_local
    adr x2, core_op_local_read
    mov x3, x20
    bl core_bind
    adr x0, core_str_colon
    mov x1, x19
    bl string_concat
    adr x1, core_compile_local
    adr x2, core_op_local_write
    mov x3, x20
    bl core_bind
    mov x0, x19
    adr x1, core_str_increment
    bl string_concat
    adr x1, core_compile_local
    adr x2, core_op_local_increment
    mov x3, x20
    bl core_bind
    mov x0, x19
    adr x1, core_str_decrement
    bl string_concat
    adr x1, core_compile_local
    adr x2, core_op_local_decrement
    mov x3, x20
    bl core_bind
    ldp x29, x30, [sp, #16]
    ldp x19, x20, [sp], #32
    ret

core_compile_block:
    mov x17, sp
    sub x17, x17, #192
    adr x18, vm_start
    add x18, x18, #native_limit
    cmp x17, x18
    b.lo fatal_native
    stp x19, x20, [sp, #-128]!
    stp x21, x25, [sp, #16]
    stp x26, x27, [sp, #32]
    stp x28, x30, [sp, #48]
    adr x0, compiler_token_start
    ldr x0, [x0]
    str x0, [sp, #64]
    adr x0, core_str_empty
    str x0, [sp, #72]
    adr x0, compiler_scope
    ldr x19, [x0]
    adr x0, compiler_builder
    ldr x20, [x0]
    mov x0, #32
    bl arena_alloc
    mov x21, x0
    str x19, [x21]
    str xzr, [x21, #8]
    str xzr, [x21, #16]
    mov x0, #-1
    str x0, [x21, #24]
    adr x0, compiler_scope
    str x21, [x0]
    mov x0, #source_bytes
    bl core_begin
    mov x25, x0
    mov x26, #0
    mov x27, #0
    str xzr, [sp, #96]
core_block_parameter_next:
    bl core_read_symbol
    ldr x1, [x0]
    cbz x1, core_error_unterminated_block
    str x0, [sp, #80]
    cmp x1, #1
    b.ne core_block_check_let
    ldrb w1, [x0, #8]
    cmp x1, #124
    b.eq core_block_parameters_done
core_block_check_let:
    adr x1, core_str_let
    bl string_equal
    cbnz x0, core_block_parameters_done
    ldr x0, [sp, #80]
    cbnz x27, core_block_parameter_add
    ldrb w1, [x0, #8]
    cmp x1, #58
    b.ne core_block_parameter_add
    ldr x2, [x0]
    mov x1, #1
    bl core_slice
    str x0, [sp, #72]
    adr x1, core_str_return_suffix
    bl string_concat
    adr x1, core_compile_op
    adr x2, core_op_throw
    ldr x3, [sp, #72]
    bl core_bind
    b core_block_parameter_next
core_block_parameter_add:
    mov x0, #16
    bl arena_alloc
    str xzr, [x0]
    ldr x1, [sp, #80]
    str x1, [x0, #8]
    ldr x1, [sp, #96]
    cbz x1, core_block_parameter_first
    str x0, [x1]
    b core_block_parameter_linked
core_block_parameter_first:
    mov x26, x0
core_block_parameter_linked:
    str x0, [sp, #96]
    add x27, x27, #1
    b core_block_parameter_next
core_block_parameters_done:
    mov x28, x27
core_block_parameter_bind:
    cbz x26, core_block_parameters_bound
    ldr x0, [x26, #8]
    mov x1, x28
    bl core_define_local
    sub x28, x28, #1
    ldr x26, [x26]
    b core_block_parameter_bind
core_block_parameters_bound:
    mov x28, x27
    ldr x0, [sp, #80]
    adr x1, core_str_let
    bl string_equal
    cbz x0, core_block_body_next
core_block_local_next:
    bl core_read_symbol
    ldr x1, [x0]
    cbz x1, core_error_unterminated_block
    str x0, [sp, #80]
    cmp x1, #1
    b.ne core_block_local_check
    ldrb w1, [x0, #8]
    cmp x1, #124
    b.eq core_block_body_next
core_block_local_check:
    ldrb w1, [x0, #8]
    cmp x1, #58
    b.eq core_block_local_define
    bl compile_symbol
    adr x0, throw_pending
    ldr x0, [x0]
    cbnz x0, core_block_aborted
    b core_block_local_next
core_block_local_define:
    ldr x2, [x0]
    mov x1, #1
    bl core_slice
    add x28, x28, #1
    mov x1, x28
    bl core_define_local
    ldr x0, [sp, #80]
    bl compile_symbol
    b core_block_local_next
core_block_body_next:
    bl core_read_symbol
    ldr x1, [x0]
    cbz x1, core_error_unterminated_block
    cmp x1, #1
    b.ne core_block_body_compile
    ldrb w1, [x0, #8]
    cmp x1, #125
    b.eq core_block_complete
core_block_body_compile:
    bl compile_symbol
    adr x0, throw_pending
    ldr x0, [x0]
    cbnz x0, core_block_aborted
    b core_block_body_next
core_block_aborted:
    mov x0, x25
    bl core_rewind
    mov x25, #0
    b core_block_restore
core_block_complete:
    mov x0, x25
    bl core_finish
    // Debug images keep a byte span into immutable source immediately before
    // the definition. No per-closure copies or changes to execution offsets.
    mov x1, #source_bytes
    cbz x1, core_block_fields
    adr x1, compiler_input
    ldr x1, [x1]
    ldr x2, [sp, #64]
    add x1, x1, #8
    add x1, x1, x2
    adr x3, compiler_token_start
    ldr x3, [x3]
    add x3, x3, #1
    sub x3, x3, x2
    stp x1, x3, [x0, #-16]
core_block_fields:
    str x27, [x25, #24]
    ldr x1, [sp, #72]
    stp x28, x1, [x25, #40]
core_block_restore:
    adr x0, compiler_index
    ldr x0, [x0]
    str x0, [x19, #24]
    adr x0, compiler_scope
    str x19, [x0]
    adr x0, compiler_builder
    str x20, [x0]
    cbz x25, core_block_done
    adr x0, core_op_closure
    mov x1, x25
    bl core_emit
core_block_done:
    ldp x28, x30, [sp, #48]
    ldp x26, x27, [sp, #32]
    ldp x21, x25, [sp, #16]
    ldp x19, x20, [sp], #128
    ret

core_compile_input:
    adr x0, core_op_input
    mov x1, #0
    b core_emit
core_compile_ip:
    adr x0, core_op_ip
    mov x1, #0
    b core_emit
core_compile_return:
    adr x0, core_op_throw
    adr x1, core_str_empty
    b core_emit
core_compile_scope_lookup:
    adr x0, compiler_scope
    ldr x1, [x0]
    adr x0, core_op_scope_lookup
    b core_emit

// Parsing and translation run in guest T0 (`jsCompile`). Emit generated T0
// into the active builder so local references and side effects execute with
// the surrounding function.
core_compile_js:
    stp x19, x20, [sp, #-64]!
    stp x21, x25, [sp, #16]
    stp x26, x30, [sp, #32]
    adr x0, compiler_input
    ldr x19, [x0]
    adr x0, compiler_index
    ldr x20, [x0]
    mov x21, x20
core_js_scan:
    bl core_read_symbol
    ldr x1, [x0]
    cbz x1, core_error_unterminated_js
    adr x1, core_str_js_close
    bl string_equal
    cbnz x0, core_js_source
    adr x0, compiler_index
    ldr x21, [x0]
    b core_js_scan
core_js_source:
    adr x0, core_str_js_compile
    bl core_lookup
    cbz x0, core_error_js_missing
    mov x0, x19
    mov x1, x20
    mov x2, x21
    bl core_slice
    bl value_push
    adr x0, core_str_js_compile
    bl core_dynamic_lookup
    adr x0, throw_pending
    ldr x0, [x0]
    cbnz x0, core_js_done
    bl value_pop
    cbz x0, core_error_js_invalid
    bl core_compile_source
core_js_done:
    ldp x26, x30, [sp, #32]
    ldp x21, x25, [sp, #16]
    ldp x19, x20, [sp], #64
    ret

// Read literal UTF8 bytes up to a repeated ASCII delimiter; unlike the upstream
// JavaScript's infinite EOF loops, malformed unterminated input is diagnosed.
core_read_until:
    stp x19, x20, [sp, #-80]!
    stp x21, x25, [sp, #16]
    stp x26, x27, [sp, #32]
    stp x28, x30, [sp, #48]
    mov x26, x0
    mov x27, x1
    adr x0, compiler_input
    ldr x19, [x0]
    ldr x25, [x19]
    adr x0, compiler_index
    ldr x20, [x0]
    mov x21, x20
core_until_next:
    add x0, x21, x27
    cmp x0, x25
    b.hi core_error_unterminated_literal
    mov x28, #0
core_until_match:
    cmp x28, x27
    b.hs core_until_found
    add x0, x21, x28
    add x1, x19, #8
    add x1, x1, x0
    ldrb w0, [x1]
    cmp x0, x26
    b.ne core_until_advance
    add x28, x28, #1
    b core_until_match
core_until_advance:
    add x21, x21, #1
    b core_until_next
core_until_found:
    add x0, x21, x27
    adr x1, compiler_index
    str x0, [x1]
    adr x1, compiler_scope
    ldr x1, [x1]
    str x0, [x1, #24]
    mov x0, x19
    mov x1, x20
    mov x2, x21
    bl core_slice
    ldp x28, x30, [sp, #48]
    ldp x26, x27, [sp, #32]
    ldp x21, x25, [sp, #16]
    ldp x19, x20, [sp], #80
    ret
core_compile_quote:
    mov x1, #1
    b core_compile_string
core_compile_triple:
    mov x1, #3
core_compile_string:
    stp x29, x30, [sp, #-16]!
    mov x0, #34
    bl core_read_until
    mov x1, x0
    adr x0, core_op_literal
    bl core_emit
    ldp x29, x30, [sp], #16
    ret
core_compile_immediate:
    stp x29, x30, [sp, #-16]!
    adr x0, compiler_builder
    ldr x0, [x0]
    adr x1, outer_builder
    str x0, [x1]
    mov x0, #93
    mov x1, #1
    bl core_read_until
    bl t0_eval
    ldp x29, x30, [sp], #16
    ret
core_compile_emit:
    stp x19, x30, [sp, #-16]!
    adr x0, outer_builder
    ldr x0, [x0]
    mov x1, #-1
    cmp x0, x1
    b.eq core_error_emit
    adr x1, compiler_builder
    ldr x19, [x1]
    str x0, [x1]
    bl value_pop
    mov x1, x0
    adr x0, core_op_literal
    bl core_emit
    adr x0, compiler_builder
    str x19, [x0]
    ldp x19, x30, [sp], #16
    ret
core_compile_line_comment:
    stp x29, x30, [sp, #-16]!
core_line_comment_next:
    bl core_read_char
    cmp x0, #10
    b.eq core_line_comment_done
    cmp x0, #0
    b.ge core_line_comment_next
core_line_comment_done:
    ldp x29, x30, [sp], #16
    ret
core_compile_block_comment:
    stp x29, x30, [sp, #-16]!
core_block_comment_next:
    bl core_read_symbol
    ldr x1, [x0]
    cbz x1, core_error_unterminated_comment
    adr x1, core_str_comment_end
    bl string_equal
    cbz x0, core_block_comment_next
    ldp x29, x30, [sp], #16
    ret

// Like JS, collect the options first, then evaluate each key once.
// The array alternates keys and actions. Keep the last op as the default.
core_compile_string_switch:
    adr x2, string_equal
    b core_compile_switch_with
core_compile_switch:
    adr x2, value_equal
core_compile_switch_with:
    stp x19, x20, [sp, #-48]!
    stp x21, x25, [sp, #16]
    stp x26, x30, [sp, #32]
    mov x21, x2
    adr x0, compiler_builder
    ldr x19, [x0]
    mov x0, #0
    bl core_begin
    mov x20, x0
core_switch_compile_next:
    bl core_read_symbol
    ldr x1, [x0]
    cbz x1, core_error_unterminated_switch
    mov x25, x0
    adr x1, core_str_end
    bl string_equal
    cbnz x0, core_switch_compile_done
    mov x0, x25
    bl compile_symbol
    adr x0, throw_pending
    ldr x0, [x0]
    cbnz x0, core_switch_aborted
    b core_switch_compile_next
core_switch_compile_done:
    mov x0, x20
    bl core_finish
    adr x0, compiler_builder
    str x19, [x0]
    str x21, [x20, #24]
    mov x25, #0
core_switch_key_next:
    ldr x0, [x20]
    add x1, x25, #2
    cmp x1, x0
    b.hs core_switch_ready
    ldr x26, [x20, #16]
    add x26, x26, x25, lsl #3
    ldp x1, x0, [x26]
    blr x1
    adr x0, throw_pending
    ldr x0, [x0]
    cbnz x0, core_switch_done
    bl value_pop
    // A key can itself eval code and grow the table.
    ldr x26, [x20, #16]
    str x0, [x26, x25, lsl #3]
    add x25, x25, #4
    b core_switch_key_next
core_switch_ready:
    str x25, [x20, #40]
    adr x0, core_op_switch
    mov x1, x20
    bl core_emit
    b core_switch_done
core_switch_aborted:
    mov x0, x20
    bl core_rewind
    adr x0, compiler_builder
    str x19, [x0]
core_switch_done:
    ldp x26, x30, [sp, #32]
    ldp x21, x25, [sp, #16]
    ldp x19, x20, [sp], #48
    ret

core_op_switch:
    stp x19, x20, [sp, #-48]!
    stp x21, x30, [sp, #16]
    str x25, [sp, #32]
    mov x19, x0
    bl value_pop
    mov x20, x0
    ldr x21, [x19, #16]
    ldr x25, [x19, #40]
    add x25, x21, x25, lsl #3
core_switch_choose:
    cmp x21, x25
    b.hs core_switch_default
    mov x0, x20
    ldr x1, [x21]
    ldr x2, [x19, #24]
    blr x2
    add x21, x21, #16
    cbnz x0, core_switch_execute
    add x21, x21, #16
    b core_switch_choose
core_switch_default:
    ldr x0, [x19]
    cbz x0, core_error_empty_switch
    ldr x21, [x19, #16]
    add x21, x21, x0, lsl #3
    sub x21, x21, #16
core_switch_execute:
    ldp x1, x0, [x21]
    ldr x25, [sp, #32]
    ldp x21, x30, [sp, #16]
    ldp x19, x20, [sp], #48
    br x1

core_error_integer:
    adr x0, core_message_integer
    b runtime_error
core_error_unknown:
    adr x0, core_message_unknown
    b runtime_error
core_error_frame:
    adr x0, core_message_frame
    b runtime_error
core_error_unterminated_block:
    adr x0, core_message_unterminated_block
    b runtime_error
core_error_unterminated_literal:
    adr x0, core_message_unterminated_literal
    b runtime_error
core_error_unterminated_comment:
    adr x0, core_message_unterminated_comment
    b runtime_error
core_error_unterminated_switch:
    adr x0, core_message_unterminated_switch
    b runtime_error
core_error_empty_switch:
    adr x0, core_message_empty_switch
    b runtime_error
core_error_emit:
    adr x0, core_message_emit
    b runtime_error
core_error_unterminated_js:
    adr x0, core_message_unterminated_js
    b runtime_error
core_error_js_missing:
    adr x0, core_message_js_missing
    b runtime_error
core_error_js_invalid:
    adr x0, core_message_js_invalid
    b runtime_error

// Keep frequently written VM state off pages containing ARM instructions.
.balign 4096
compiler_scope: .quad 0
global_scope: .quad 0
current_frame: .quad 0
compiler_input: .quad 0
compiler_index: .quad 0
compiler_token_start: .quad 0
compiler_builder: .quad 0
compiler_stack: .quad 0, 0  // scratch pointer, innermost open builder
outer_builder: .quad -1
throw_pending: .quad 0
throw_value: .quad 0
repl_saved_sp: .quad 0
.balign 4096
core_special_table:
    .quad core_str_open_block, core_compile_block
    .quad core_str_switch, core_compile_switch
    .quad core_str_string_switch, core_compile_string_switch
    .quad core_str_immediate, core_compile_immediate
    .quad core_str_emit, core_compile_emit
    .quad core_str_quote, core_compile_quote
    .quad core_str_triple, core_compile_triple
    .quad core_str_line_comment, core_compile_line_comment
    .quad core_str_block_comment, core_compile_block_comment
    .quad core_str_scope_lookup, core_compile_scope_lookup
    .quad core_str_input, core_compile_input
    .quad core_str_ip, core_compile_ip
    .quad core_str_return, core_compile_return
    .quad core_str_js_open, core_compile_js
    .quad 0, 0

core_message_integer: .asciz "expected signed 64-bit integer"
core_message_unknown: .asciz "unknown word"
core_message_frame: .asciz "lexical frame is unavailable"
core_message_unterminated_block: .asciz "unterminated block"
core_message_unterminated_literal: .asciz "unterminated literal or i[ block"
core_message_unterminated_comment: .asciz "unterminated block comment"
core_message_unterminated_switch: .asciz "unterminated switch"
core_message_empty_switch: .asciz "empty switch has no default operation"
core_message_emit: .asciz "emit requires a preceding i[ compiler context"
core_message_unterminated_js: .asciz "unterminated js{ block (expected }js)"
core_message_js_missing: .asciz "js{ requires the loaded jsCompile language adapter"
core_message_js_invalid: .asciz "invalid JS-like source in js{ block"
.balign 8
core_str_empty:
    .quad 0
    .byte 0
.balign 8
core_str_ampersand:
    .quad 1
    .byte 38, 0
.balign 8
core_str_call:
    .quad 2
    .byte 40, 41, 0
.balign 8
core_str_colon:
    .quad 1
    .byte 58, 0
.balign 8
core_str_increment:
    .quad 2
    .byte 43, 43, 0
.balign 8
core_str_decrement:
    .quad 2
    .byte 45, 45, 0
.balign 8
core_str_return_suffix:
    .quad 2
    .byte 60, 45, 0
.balign 8
core_str_let:
    .quad 3
    .byte 108, 101, 116, 0
.balign 8
core_str_comment_end:
    .quad 2
    .byte 42, 47, 0
.balign 8
core_str_end:
    .quad 3
    .byte 101, 110, 100, 0
.balign 8
core_str_open_block:
    .quad 1
    .byte 123, 0
.balign 8
core_str_switch:
    .quad 6
    .byte 115, 119, 105, 116, 99, 104, 0
.balign 8
core_str_immediate:
    .quad 2
    .byte 105, 91, 0
.balign 8
core_str_emit:
    .quad 4
    .byte 101, 109, 105, 116, 0
.balign 8
core_str_quote:
    .quad 1
    .byte 34, 0
.balign 8
core_str_triple:
    .quad 3
    .byte 34, 34, 34, 0
.balign 8
core_str_line_comment:
    .quad 2
    .byte 47, 47, 0
.balign 8
core_str_block_comment:
    .quad 2
    .byte 47, 42, 0
.balign 8
core_str_scope_lookup:
    .quad 2
    .byte 63, 63, 0
.balign 8
core_str_input:
    .quad 6
    .byte 105, 110, 112, 117, 116, 95, 0
.balign 8
core_str_ip:
    .quad 3
    .byte 105, 112, 95, 0
.balign 8
core_str_return:
    .quad 2
    .byte 60, 45, 0
.balign 8
core_str_js_open:
    .quad 3
    .byte 106, 115, 123, 0
.balign 8
core_str_js_close:
    .quad 3
    .byte 125, 106, 115, 0
.balign 8
core_str_js_compile:
    .quad 9
    .byte 106, 115, 67, 111, 109, 112, 105, 108, 101, 0
.balign 8
core_str_string_switch:
    .quad 7
    .asciz "switch$"
