heap_alloc:
    adds x1, x0, #7
    b.cs fatal_heap
    and x1, x1, #0xfffffffffffffff8
    adds x2, x24, x1
    b.cs fatal_heap
    adr x3, vm_start
    add x3, x3, #heap_limit
    cmp x2, x3
    b.hi fatal_heap
    mov x0, x24
    mov x24, x2
    ret
arena_alloc:
    adds x1, x0, #7
    b.cs fatal_arena
    and x1, x1, #0xfffffffffffffff8
    adds x2, x23, x1
    b.cs fatal_arena
    adr x3, vm_start
    add x3, x3, #heap
    cmp x2, x3
    b.hi fatal_arena
    mov x0, x23
    mov x23, x2
    ret
// T0 ABI: x16 holds TOS, x22 is the logical next slot. One reserved
// sentinel below the stack lets the last pop restore the empty TOS (0).
// The image is directly assembled, with no linker veneers using x16.
value_push:
    adr x1, vm_start
    add x1, x1, #end_values
    cmp x22, x1
    b.hs fatal_stack
    str x16, [x22, #-8]
    mov x16, x0
    add x22, x22, #8
    ret
value_pop:
    adr x1, vm_start
    add x1, x1, #values
    cmp x22, x1
    b.ls full_pop_empty
    sub x22, x22, #8
    mov x0, x16
    ldr x16, [x22, #-8]
    ret
full_pop_empty:
    mov x0, #0
    ret
native_guard:
    mov x0, sp
    adr x1, vm_start
    add x1, x1, #native_limit
    cmp x0, x1
    b.lo fatal_native
    ret
prim_arena_left:
    adr x0, vm_start
    add x0, x0, #heap
    sub x0, x0, x23
    b value_push
