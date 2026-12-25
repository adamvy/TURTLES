// QEMU virt, secure=off. PL011 x2, fw_cfg MMIO + DMA and -device ramfb.
.equ fb_width, 180
.equ fb_height, 360
.equ fb_stride, fb_width*4
.equ fb_bytes, fb_stride*fb_height

prim_ramfb_init:
    stp x29, x30, [sp, #-16]!
    mov x5, #0x47100000
    mov x0, #fb_width
    mov x1, #fb_height
    stp x0, x1, [x5, #32]
    // Select FW_CFG_FILE_DIR (big endian). Read file count and 64-byte entries.
    mov x6, #0x09020000
    mov x0, #0x1900
    strh w0, [x6, #8]
    mov x7, #0
    mov x3, #4
dir_size:
    ldrb w0, [x6]
    add x7, x0, x7, lsl #8
    sub x3, x3, #1
    cbnz x3, dir_size
    cmp x7, #1024
    b.hi no_fb
dir_next:
    cbz x7, no_fb
    sub x7, x7, #1
    mov x4, #0
dir_entry:
    ldrb w0, [x6]
    add x1, x5, #128
    strb w0, [x1, x4]
    add x4, x4, #1
    cmp x4, #64
    b.lo dir_entry
    adr x2, ramfb_name
    mov x3, #0
dir_match:
    add x1, x5, #136
    ldrb w0, [x1, x3]
    ldrb w1, [x2, x3]
    cmp x0, x1
    b.ne dir_next
    add x3, x3, #1
    cbnz x0, dir_match
    ldrh w4, [x5, #132]
    // RAMFBCfg in big endian. scanout address, XR24, flags, w, h, stride.
    mov x1, #0x47100900
    mov x2, #scanout_be
    str x2, [x1]
    mov x2, #0x58523234
    str x2, [x1, #8]
    mov x2, #((fb_width & 255) << 24) | ((fb_width >> 8) << 16)
    str w2, [x1, #16]
    mov x2, #((fb_height & 255) << 24) | ((fb_height >> 8) << 16)
    str w2, [x1, #20]
    mov x2, #((fb_stride & 255) << 24) | ((fb_stride >> 8) << 16)
    str w2, [x1, #24]
    // DMA select + write (0x18), 28 bytes at 0x47100900.
    mov x1, #0x47100800
    mov x2, #0x18000000
    orr x2, x2, x4
    str w2, [x1]
    mov x2, #0x1c000000
    str w2, [x1, #4]
    mov x2, #0x0009104700000000
    str x2, [x1, #8]
    dsb
    mov x6, #0x09020000
    mov x2, #0x00081047
    str wzr, [x6, #16]
    str w2, [x6, #20]
    dsb
    mov x2, #4096
dma_poll:
    ldr w3, [x1]
    cbz x3, fb_done
    sub x2, x2, #1
    cbnz x2, dma_poll
no_fb:
    adr x0, no_display
    bl puts
fb_done:
    ldp x29, x30, [sp], #16
    ret
no_display:
    .asciz "ramfb unavailable\r\n"
ramfb_name:
    .asciz "etc/ramfb"
.align 3
// address xrgb poke, restricted to aligned pixels of the framebuffer
prim_poke:
    stp x29, x30, [sp, #-16]!
    bl prim_binary
    mov x2, #0x47000000
    sub x3, x0, x2
    mov x2, #fb_bytes
    cmp x3, x2
    b.hs poke_end
    tst x3, #3
    b.ne poke_end
    and x1, x1, #0xffffff
    str w1, [x0]
poke_end:
    ldp x29, x30, [sp], #16
    ret
prim_fb:
    mov x0, #0x47000000
    b value_push
prim_stride:
    mov x0, #fb_stride
    b value_push
prim_show:
    mov x0, #0x47000000
    mov x1, #scanout
    cmp x0, x1
    b.eq present_done
    mov x2, #fb_bytes/16
copy_frame:
    ldp x3, x4, [x0], #16
    stp x3, x4, [x1], #16
    subs x2, x2, #1
    b.ne copy_frame
present_done:
    dsb
present_return:
    ret
