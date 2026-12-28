// Lab only. x0 = 16-byte block and x1 = 176-byte AES-128 forward schedule.
// No register configuration. Unavailable features return false before stores.
.arch armv8-a+crypto
.text
    ldp x2,x3,[x0]
    cmp x2,#16
    ccmn x3,#1,#0,eq
    b.ne unavailable
    ldp x2,x3,[x1]
    cmp x2,#176
    ccmn x3,#1,#0,eq
    b.ne unavailable
    ldr x0,[x0,#16]
    ldr x1,[x1,#16]
    orr x2,x0,x1
    tst x2,#7
    b.ne unavailable
    sub x2,x0,x1
    add x2,x2,#15
    cmp x2,#191
    b.lo unavailable
    mrs x2,id_aa64isar0_el1
    ubfx x2,x2,#4,#4
    cbz x2,unavailable
    mrs x2,CurrentEL
    cmp x2,#8
    b.eq el2
    mrs x2,cpacr_el1
    tbz x2,#20,unavailable
    b ready
el2:
    mrs x2,hcr_el2
    tbnz x2,#34,unavailable
    mrs x2,cptr_el2
    tbnz x2,#10,unavailable
ready:
    ldp x4,x5,[x0]
    fmov d0,x4
    mov v0.d[1],x5
    movi v2.16b,#0
    add x1,x1,#160
    mov x3,#10
round:
    ldp x4,x5,[x1],#-16
    fmov d1,x4
    mov v1.d[1],x5
    eor v0.16b,v0.16b,v1.16b
    cbz x3,finish
    cmp x3,#10
    b.eq first
    aesimc v0.16b,v0.16b
first:
    aesd v0.16b,v2.16b
    sub x3,x3,#1
    b round
finish:
    fmov x4,d0
    mov x5,v0.d[1]
    stp x4,x5,[x0]
    movi v0.16b,#0
    movi v1.16b,#0
    mov x4,xzr
    mov x5,xzr
    mov x0,#1
    ret
unavailable:
    mov x0,#0
    ret
