// AArch64 Image, not an EFI application. No absolute link or load address.
.section .head,"ax"
.globl _start
_start:
.globl entry
entry:
    b start
    .long 0
    .quad 0
    .quad image_end - entry
    .quad 10
    .space 24
    .long 0x644d5241
    .long 0
start:
    msr daifset, #15
    msr spsel, #1
    adr x1, vectors
    mrs x2, CurrentEL
    cmp x2, #8
    b.eq at_el2
    cmp x2, #4
    b.ne park
    msr vbar_el1, x1
    mrs x3, sctlr_el1
    b common
at_el2:
    msr vbar_el2, x1
    mrs x3, sctlr_el2
common:
    isb
    tbnz x3, #0, park   // no virtual addresses
    tbnz x3, #2, park   // uncached writes to DRAM only
    tbnz x3, #25, park  // little endian
    // The compiler emits 32-bit absolute constants. Reject other loads.
    adr x4, entry
    tst x4, #0x1fffff
    b.ne park
    tbz x4, #31, park
    ldr x5, [x4, #16]
    add x5, x4, x5
    lsr x6, x5, #32
    cbnz x6, park
    b payload
    .org 0x100
enable_cache:
    adr x4, entry
    mrs x2, CurrentEL
    cmp x2, #8
    b.eq 9f
    mrs x3, sctlr_el1
    b 0f
9:  mrs x3, sctlr_el2
0:  tbnz x3, #0, existing
    tbnz x3, #19, unavailable
    // Keep the MMU-off device attributes outside the VM. 4 KiB granule,
    // identity below 4 GiB only. The handoff loaded the image on a 2 MiB boundary.
    mrs x6, id_aa64mmfr0_el1
    ubfx x6, x6, #28, #4
    cmp x6, #15
    b.eq park
    adr x7, payload
    add x7, x7, #0x50000         // after the payload limit, before the value stack
    dsb sy
    mrs x11, ctr_el0
    ubfx x11, x11, #16, #4
    mov x12, #4
    lsl x12, x12, x11
    mov x11, x4
    add x13, x4, #0xc00000
    add x13, x13, #4096
5:  dc ivac, x11
    add x11, x11, x12
    cmp x11, x13
    b.lo 5b
    dsb sy
    mov x11, #0xff00
    movk x11, #0x44, lsl #16
    mov x12, #0x3519           // 39-bit VA, 32-bit PA, WB table walks, ISH
    orr x3, x3, #1
    orr x3, x3, #4
    // Generated code uses DC CVAU / IC IVAU. Start with clean instruction state.
    ic iallu
    dsb sy
    isb
    orr x3, x3, #4096
    cmp x2, #8
    b.eq 6f
    movk x12, #0x8099, lsl #16 // TTBR1 walks off
    msr mair_el1, x11
    msr tcr_el1, x12
    msr ttbr0_el1, x7
    isb
    tlbi vmalle1
    dsb sy
    isb
    msr sctlr_el1, x3
    isb
    mrs x11, sctlr_el1
    b 7f
6:  mrs x13, hcr_el2
    tbnz x13, #34, park        // require non-VHE translation controls
    movk x12, #0x8080, lsl #16
    msr mair_el2, x11
    msr tcr_el2, x12
    msr ttbr0_el2, x7
    isb
    tlbi alle2
    dsb sy
    isb
    msr sctlr_el2, x3
    isb
    mrs x11, sctlr_el2
7:  tbz x11, #0, park
    tbz x11, #2, park
    add x10, x7, #0xa000
    str x11, [x10]             // cache status for the boot test
    mov x0, x11
    ret
existing:
    mov x0, x3
    ret
unavailable:
    mov x0, xzr
    ret
park:
    wfi
    b park
.balign 2048
vectors:
.rept 4
    b park
    .space 124
.endr
    // Same EL, SPx. Only classify synchronous exceptions. Never resume.
    mrs x0, CurrentEL
    cmp x0, #8
    b.eq 1f
    mrs x0, esr_el1
    b 2f
1:  mrs x0, esr_el2
2:  lsr x0, x0, #26
    cmp x0, #0x25
    cset x0, eq
    add x0, x0, #1
    b payload+4
    .space 84
.rept 11
    b park
    .space 124
.endr
payload:
    .incbin "out/payload.bin"
// Keep all VM scratch inside the loaded Image.
.space 0xc00000 - (. - payload)
#ifdef T0_ASSET
.section .rodata.asset,"a"
.incbin T0_ASSET
#else
image_end:
#endif
