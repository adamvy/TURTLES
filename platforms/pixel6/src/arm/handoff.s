// Convert an in-bounds byte span to a T0 string (embedded zeroes allowed).
prim_bytes_string:
    keep x19, x30
    bl prim_binary
    stp x0, x1, [x18, #16]
    bl value_pop
    ldp x2, x1, [x18, #16]
    ldp x3, x4, [x0]
    mov x5, #-1
    cmp x4, x5
    b.ne vm_failed
    cmp x2, x3
    b.hi vm_failed
    sub x3, x3, x2
    cmp x1, x3
    b.hi vm_failed
    ldr x0, [x0, #16]
    add x0, x0, x2
    bl string_new
    resume x19, x30
    b push_string

prim_image_base:
    adr x0, vm_start
    sub x0, x0, #4096
    b value_push
prim_fence:
    dsb
    ret
prim_tick_rate:
    mrs x0, cntfrq_el0
    b value_push
// Delay by counter ticks with a finite budget even for a stalled clock.
prim_wait_ticks:
    keep x29, x30
    bl value_pop
    resume x29, x30
    movz x1, #256, lsl #16
    isb
    mrs x2, cntpct_el0
wait_tick_loop:
    isb
    mrs x3, cntpct_el0
    sub x3, x3, x2
    cmp x3, x0
    b.ge wait_tick_ok
    subs x1, x1, #1
    b.ne wait_tick_loop
    mov x0, #0
    b value_push
wait_tick_ok:
    mov x0, #1
    b value_push
prim_ticks:
    isb
    mrs x0, cntpct_el0
    b value_push
prim_boot_el:
    mrs x0, currentel
    lsr x0, x0, #2
    b value_push
// Matched GS101 driver, PCIe1 PHY power only. No caller-selected address or mask.
prim_wifi_phy_power:
    keep x16, x30, x13, xzr
    movz x0, #0x0504
    movk x0, #0x8200, lsl #16
    movz x1, #0x3ec4
    movk x1, #0x1746, lsl #16
    mov x2, #2
    mov x3, #1
    cmp x16, #1
    b.hi vm_failed
    mov x4, x16
    mov x5, #0
    mov x6, #0
    mov x7, #0
    dsb
    str x15, [x18, #104]
    .word 0xd4000003 // smc #0
    ldr x15, [x18, #104]
    dsb
    resume x16, x30, x13, xzr
    mov w16, w0
    mov x13, #0
    ret

prim_cache_on:
    keep x29, x30, x13, xzr
    adr x9, vm_start
    sub x9, x9, #3840
    blr x9
    resume x29, x30, x13, xzr
    b value_push
