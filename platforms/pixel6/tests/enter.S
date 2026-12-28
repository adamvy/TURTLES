// Test firmware for QEMU 'none'. This object is NEVER linked into boot.img.
// Enter nonsecure EL1h or EL2h using the physical boot ABI, MMU off.
.text
    adr x4, vectors
    msr vbar_el3, x4
    mov x4, #0x501                 // RW | HCE | NS
    msr scr_el3, x4
    isb
    mov x4, #3
    msr cnthctl_el2, x4
    msr cntvoff_el2, xzr
    msr cptr_el2, xzr
    mov x4, #0x80000000            // HCR_EL2.RW
    msr hcr_el2, x4
    msr sctlr_el1, xzr
    msr sctlr_el2, xzr
    adr x4, options
    ldp x0, x5, [x4]
    ldr x6, [x4, #16]
    msr elr_el3, x5
    msr spsr_el3, x6
    mov x1, xzr
    mov x2, xzr
    mov x3, xzr
    isb
    eret
.balign 2048
vectors:
.rept 16
    b report
    .space 124
.endr
report:
    mrs x4, esr_el3
    mrs x5, spsr_el3
    mrs x6, elr_el3
    mrs x7, cntpct_el0
    mrs x8, cntfrq_el0
    mov x9, #0x2000000
    stp x0, x1, [x9]
    stp x2, x3, [x9,#16]
    stp x4, x5, [x9,#32]
    stp x6, x7, [x9,#48]
    str x8, [x9,#64]
    dsb sy
halt:
    wfi
    b halt
.balign 8
options:
