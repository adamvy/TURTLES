vm_start:
    b vm_init
    b terminal
terminal_slot: .quad 0
vm_init:
    adr x1, boot_tree
    str x0, [x1]
    adr x9, vm_start
    add x0, x9, #native_top
    mov sp, x0
    mov x16, #0
    add x22, x9, #values
    str xzr, [x22, #-8]
    add x23, x9, #arena
    add x24, x9, #heap
    // Only these two tables have pointer-valued .quads. The generator
    // checks this invariant by assembling again at a second base address.
    adr x0, primitive_table
    bl vm_fix_table
    adr x0, core_special_table
    bl vm_fix_table

    bl core_init
    adr x0, scene_source
    bl t0_eval
    adr x0, throw_pending
    ldr x0, [x0]
    cbnz x0, vm_failed
    adr x0, vm_start
    add x0, x0, #values
    add x0, x0, #8
    cmp x22, x0
    b.ne vm_failed
    cmp x16, #1
    b.ne vm_failed
    mov x0, #42
    b finish
vm_fix_table:
    ldp x1, x2, [x0]
    cbz x1, vm_fixed
    add x1, x1, x9
    add x2, x2, x9
    stp x1, x2, [x0], #16
    b vm_fix_table
vm_fixed:
    ret
prim_stack_address:
    adr x0, vm_start
    add x0, x0, #values
    b value_push
uart_putc:
newline:
    ret
_start:
fatal_stack:
fatal_heap:
fatal_arena:
fatal_native:
runtime_error:
vm_failed:
    mov x0, #0
terminal:
    // Optional trusted span descriptor. Disarm before any indirect access.
    adr x1, terminal_slot
    ldr x2, [x1]
    cbz x2, terminal_done
    str xzr, [x1]
    ldp x3, x4, [x2]
    ldp x5, x6, [x2, #16]
    add x2, x2, #32
    ldr x7, [x2, x0, lsl #3]
terminal_row:
    mov x8, x5
terminal_word:
    sub x8, x8, #1
    str x7, [x3, x8, lsl #3]
    cbnz x8, terminal_word
    add x3, x3, x4
    subs x6, x6, #1
    b.ne terminal_row
terminal_done:
    mov x0, #0
finish:
    adr x1, result
    str x0, [x1]
    dsb
park:
    wfi
    b park
.align 3
result: .quad 0
boot_tree: .quad 0
embedded_modules: .quad 0, 0
