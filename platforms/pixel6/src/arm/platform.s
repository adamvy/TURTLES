// Parser, dictionary and code use only stationary storage.
arena_alloc:
    cbnz x24, scratch_abort
arena_object:
    adds x1, x0, #7
    b.cs fatal_arena
    and x1, x1, #0xfffffffffffffff8
    adds x2, x23, x1
    b.cs fatal_arena
    cmp x2, x29
    b.hi fatal_arena
    mov x0, x23
    mov x23, x2
    ret
// bytes allot -> address, rounded like every other allocation.
prim_allot:
    keep x29, x30
    bl value_pop
    bl arena_object
    resume x29, x30
    b value_push
prim_halt_vm:
    b vm_failed
// TOS is x16 (payload) and x13 (type). x22 advances one 16-byte cell.
// Zero in the type lane denotes Integer, including zero-filled slots.
push_string:
    adr x12, type_string
    b value_push_typed
push_block:
    adr x12, type_block
    b value_push_typed
value_push:
    mov x12, #0
value_push_typed:
    adr x1, vm_start
    add x1, x1, #end_values
    cmp x22, x1
    b.hs fatal_stack
    stp x16, x13, [x22, #-16]
    mov x16, x0
    mov x13, x12
    add x22, x22, #16
    ret
value_pop:
    adr x1, vm_start
    add x1, x1, #values
    cmp x22, x1
    b.ls full_pop_empty
    sub x22, x22, #16
    mov x0, x16
    mov x12, x13
    ldp x16, x13, [x22, #-16]
    ret
full_pop_empty:
    mov x0, #0
    mov x12, #0
    ret

// Type objects are ordinary two-word closures, initialized in T0 at boot.
.align 3
type_integer: .quad 0, 0
type_string: .quad 0, 0
type_block: .quad 0, 0
type_array: .quad 0, 0
type_vector: .quad 0, 0
prim_type:
    keep x29, x30
    bl value_pop
    adr x0, type_integer
    cmp x12, #0
    csel x0, x0, x12, eq
    resume x29, x30
    b push_block
prim_as:
    keep x29, x30
    bl prim_binary
    adr x2, type_block
    cmp x12, x2
    b.ne runtime_error
    // Copy plans currently retain type closures at stationary addresses.
    cbz x24, type_ready
    ldr x2, [x24, #96]
    cmp x1, x2
    b.lo type_ready
    cmp x1, x29
    b.lo scratch_abort
type_ready:
    adr x2, type_integer
    cmp x1, x2
    csel x12, xzr, x1, eq
    resume x29, x30
    b value_push_typed

// x3 holder, x4 payload, x5 type. References into a scoped arena
// may leave it only through its root array. Scratch has no such exit.
check_store:
    cbz x5, store_ok
    ldp x6, x7, [x24, #96]
    cmp x4, x6
    b.lo store_ok
    cmp x4, x29
    b.hs store_ok
    cmp x3, x6
    b.lo external_slot
    cmp x3, x29
    b.lo store_ok
external_slot:
    cbz x7, scratch_abort
    ldr x7, [x6, #8]
    cbz x7, store_ok
    cmp x3, x7
    b.ne scratch_abort
store_ok:
    ret

// One-shot control records. A caller's live registers occupy bytes 0..111.
// Word 14 links the previous continuation. Captures never see this link.
// x17 holds the incoming LR. Preserve flags and argument registers.
keep_control:
    cbz x15, cold_control
    mov x14, x15
    ldr x15, [x15]
link_control:
    str x18, [x14, #112]
    mov x18, x14
    mov x14, x30
    mov x30, x17
    br x14
cold_control:
    cbz x24, control_limit
    // On the first miss remember where local records begin.
    ldr x14, [x24, #120]
    cbnz x14, control_limit
    str x18, [x24, #120]
control_limit:
    sub x14, x29, x23
    sub x14, x14, #128
    tbnz x14, #63, fatal_arena
    mov x14, x23
    add x23, x23, #128
    b link_control
prim_arena_left:
    sub x0, x29, x23
    b value_push

// work thunk withScratch -> flag. Exclusive preallocated 8-byte vector.
// Trusted thunk returns a boolean. No scratch pointers may escape. x24
// points to the unwind record while the normal allocator borrows its span.
// space thunk withArena -> flag. Same scope, but resume its byte cursor.
// Even on failure retain the frontier. Ordinary mutations are not undone.
// space block withValues -> ... flag. Preserve the block's stack effect.
// A failed turn halts, as its inputs may already have been consumed.
prim_with_values:
    mov x5, #2
    b enter_space
prim_with_arena:
    mov x5, #1
    b enter_space
prim_with_scratch:
    mov x5, #0
enter_space:
    cbnz x24, scratch_abort
    keep x29, x30
    stp xzr, x5, [x18, #96]
    bl prim_binary
    stp x19, x20, [x18, #16]
    stp x21, x22, [x18, #32]
    stp x25, x26, [x18, #48]
    stp x27, x28, [x18, #64]
    adr x2, current_frame
    ldr x2, [x2]
    stp x23, x2, [x18, #80]
    str xzr, [x18, #120]
    mov x24, x18
    ldp x2, x3, [x0]
    cmn x3, #8
    b.ne scratch_abort
    ldr x3, [x0, #16]
    add x4, x0, #24
    cmp x3, x4
    b.ne scratch_abort
    adr x4, vm_start
    add x4, x4, #arena
    cmp x3, x4
    b.lo scratch_abort
    subs x4, x23, x3
    b.lo scratch_abort
    lsr x4, x4, #3
    cmp x2, x4
    b.hi scratch_abort
    add x4, x3, x2, lsl #3
    mov x23, x3
    mov x29, x4
    ldr x5, [x18, #104]
    cbnz x5, resume_space
    stp x3, xzr, [x18, #96]
    b run_space
resume_space:
    cbz x2, scratch_abort
    ldr x2, [x3]
    cmp x2, #16
    b.lo scratch_abort
    tst x2, #7
    b.ne scratch_abort
    sub x5, x29, x3
    cmp x2, x5
    b.hi scratch_abort
    str xzr, [x3]          // checked out, cannot be collected
    add x23, x3, x2
    str x3, [x18, #96]
run_space:
    mov x0, x1
    bl runtime_call
    ldr x0, [x24, #104]
    cmp x0, #2
    b.eq keep_values
    ldr x0, [x24, #40]
    add x0, x0, #16
    cmp x22, x0
    b.ne scratch_abort
    adr x1, throw_pending
    ldr x1, [x1]
    cbnz x1, scratch_abort
    cmp x16, #1
    cset x0, eq
    b scratch_restore
keep_values:
    adr x1, throw_pending
    ldr x1, [x1]
    cbnz x1, vm_failed
    adr x1, vm_start
    add x1, x1, #end_values
    cmp x22, x1
    b.hs fatal_stack
    str x22, [x24, #40]
    stp x16, x13, [x22, #-16]
    mov x0, #1
    b scratch_restore
scratch_abort:
    ldr x0, [x24, #104]
    cmp x0, #2
    b.eq vm_failed
    mov x0, #0
    adr x1, throw_pending
    str xzr, [x1]
scratch_restore:
discard_inner:
    cmp x18, x24
    b.eq scope_restored
    resume
    b discard_inner
scope_restored:
    ldp x3, x4, [x18, #96]
    cbz x3, restore_space
    cbz x4, restore_space
    sub x2, x23, x3
    str x2, [x3]
restore_space:
    // Unwinding restores borrowed records in order. Cut off the local suffix.
    ldr x1, [x18, #120]
    cbz x1, controls_restored
    cmp x1, x18
    b.ne cut_controls
    mov x15, #0
    b controls_restored
cut_controls:
    str xzr, [x1]
controls_restored:
    mov x24, #0
    ldp x23, x2, [x18, #80]
    adr x1, current_frame
    str x2, [x1]
    resume x29, x30, x19, x20, x21, x22, x25, x26, x27, x28
    mov x16, x0
    mov x13, #0
    add x22, x22, #16
    ret
