.align 3
prim_width:
    mov x0, #0x47100000
    ldr x0, [x0, #32]
    b value_push
prim_height:
    mov x0, #0x47100000
    ldr x0, [x0, #40]
    b value_push
// Pixel coordinates are clipped. Colours 0..15 index the palette.
// Other words use their low 24 bits as RGB.
ink:
    cmp x0, #16
    b.hs raw_rgb
    adr x1, colours
    ldr x0, [x1, x0, lsl #3]
raw_rgb:
    and x0, x0, #0xffffff
    ret
prim_point:
    stp x29, x30, [sp, #-16]!
    bl prim_binary
    mov x2, #0x47100000
    ldp x3, x4, [x2, #32]
    cmp x0, x3
    b.hs pixel_outside
    cmp x1, x4
    b.hs pixel_outside
    madd x0, x1, x3, x0
    mov x2, #0x47000000
    ldr w0, [x2, x0, lsl #2]
    adr x2, colours
    mov x3, #0
lookup_ink:
    ldr x4, [x2, x3, lsl #3]
    cmp x0, x4
    b.eq pixel_index
    add x3, x3, #1
    cmp x3, #16
    b.lo lookup_ink
    b pixel_done
pixel_outside:
    mov x3, #0
pixel_index:
    mov x0, x3
pixel_done:
    ldp x29, x30, [sp], #16
    b value_push
prim_pset:
    stp x29, x30, [sp, #-16]!
    bl value_pop
    bl ink
    mov x5, x0
    bl prim_binary
    mov x2, #0x47100000
    ldp x3, x4, [x2, #32]
    cmp x0, x3
    b.hs pset_done
    cmp x1, x4
    b.hs pset_done
    madd x0, x1, x3, x0
    mov x2, #0x47000000
    str w5, [x2, x0, lsl #2]
pset_done:
    ldp x29, x30, [sp], #16
    ret
prim_rect:
    stp x29, x30, [sp, #-16]!
    bl value_pop
    bl ink
    mov x5, x0
    bl prim_binary
    mov x6, x0
    mov x7, x1
    bl prim_binary
    mov x2, #0x47100000
    ldp x3, x4, [x2, #32]
    cmp x6, #0
    b.le rect_done
    cmp x7, #0
    b.le rect_done
    add x6, x6, x0
    add x7, x7, x1
    cmp x0, #0
    csel x0, x0, xzr, ge
    cmp x1, #0
    csel x1, x1, xzr, ge
    cmp x6, x3
    csel x6, x6, x3, lt
    cmp x7, x4
    csel x7, x7, x4, lt
    cmp x0, x6
    b.ge rect_done
    mov x2, #0x47000000
rect_row:
    cmp x1, x7
    b.ge rect_done
    madd x8, x1, x3, x0
    mov x9, x0
rect_col:
    str w5, [x2, x8, lsl #2]
    add x8, x8, #1
    add x9, x9, #1
    cmp x9, x6
    b.lt rect_col
    add x1, x1, #1
    b rect_row
rect_done:
    ldp x29, x30, [sp], #16
    ret
.align 3
colours:
    .quad 0x0b1026,0x20204a,0x443478,0x81518e,0xd5628c,0xff886e,0xffb961,0xffe39a
    .quad 0xfff8dc,0x97f1d2,0x36c8b4,0x107e88,0x133e61,0x35568b,0x5587cb,0x84c6f2
// Fast integer lines and discs keep T0 loops available for scene logic.
// x5 ink. emit_pixel clips signed x0,y1 without touching x5..x16.
emit_pixel:
    cmp x0, #fb_width
    b.hs emit_end
    cmp x1, #fb_height
    b.hs emit_end
    mov x2, #fb_width
    madd x2, x1, x2, x0
    mov x3, #0x47000000
    str w5, [x3, x2, lsl #2]
emit_end:
    ret
prim_line:
    stp x29, x30, [sp, #-16]!
    bl value_pop
    bl ink
    mov x5, x0
    bl prim_binary
    mov x6, x0
    mov x7, x1
    bl prim_binary
    mov x8, x0
    mov x9, x1
    sub x6, x6, x8
    sub x7, x7, x9
    neg x10, x6
    cmp x6, #0
    csel x10, x6, x10, ge
    neg x11, x7
    cmp x7, #0
    csel x11, x7, x11, ge
    cmp x10, x11
    csel x10, x10, x11, ge
    mov x12, #8192
    cmp x10, x12
    b.hi draw_done
    mov x11, #0
line_loop:
    mul x0, x6, x11
    mul x1, x7, x11
    sdiv x0, x0, x10
    sdiv x1, x1, x10
    add x0, x0, x8
    add x1, x1, x9
    bl emit_pixel
    add x11, x11, #1
    cmp x11, x10
    b.ls line_loop
draw_done:
    ldp x29, x30, [sp], #16
    ret
prim_disc:
    stp x29, x30, [sp, #-16]!
    bl value_pop
    bl ink
    mov x5, x0
    bl value_pop
    mov x6, x0
    cmp x6, #512
    b.hi draw_done
    bl prim_binary
    mov x8, x0
    mov x9, x1
    mul x7, x6, x6
    neg x10, x6
disc_row:
    mul x12, x10, x10
    neg x11, x6
disc_col:
    madd x13, x11, x11, x12
    cmp x13, x7
    b.hi skip_dot
    add x0, x11, x8
    add x1, x10, x9
    bl emit_pixel
skip_dot:
    add x11, x11, #1
    cmp x11, x6
    b.le disc_col
    add x10, x10, #1
    cmp x10, x6
    b.le disc_row
    b draw_done
