// Render the existing canvas into a 1080 by 1440 pixel band.
// Four horizontal and vertical repeats, 180 untouched pixels either side.
// Only a caller-supplied 64-bit pair vector of the exact size is eligible.
prim_present4:
    keep x29, x30
    bl value_pop
    ldp x1, x2, [x0]
    ldr x3, [x0, #16]
    mov x0, #0
    mov x4, #0xdd80
    movk x4, #11, lsl #16
    cmp x1, x4
    b.ne present_done
    cmn x2, #8
    b.ne present_done
    cbz x3, present_done
    tst x3, #7
    b.ne present_done
    adr x1, vm_start
    add x1, x1, #0x120000
    add x3, x3, #720
    mov x4, #1440
    mov x5, #1440
present_row:
    mov x6, #180
present_px:
    ldr w7, [x1], #4
    orr w7, w7, #0xff000000
    lsl x8, x7, #32
    orr x7, x7, x8
    stp x7, x7, [x3], #16
    subs x6, x6, #1
    b.ne present_px
    add x3, x3, x5
    sub x6, x1, #720
    sub x4, x4, #1
    tst x4, #3
    csel x1, x6, x1, ne
    cbnz x4, present_row
    dsb
    mov x0, #1
present_done:
    resume x29, x30
    b value_push
