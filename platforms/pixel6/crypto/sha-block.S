// Lab only. One 64-byte message block and a five-word SHA-1 chaining state.
// No register configuration. Unavailable features return false before stores.
.arch armv8-a+crypto
.text
    ldp x2,x3,[x0]
    cmp x2,#64
    ccmn x3,#1,#0,eq
    b.ne unavailable
    ldp x2,x3,[x1]
    cmp x2,#5
    ccmn x3,#4,#0,eq
    b.ne unavailable
    ldr x0,[x0,#16]
    ldr x1,[x1,#16]
    orr x2,x0,x1
    tst x2,#7
    b.ne unavailable
    sub x2,x0,x1
    add x2,x2,#63
    cmp x2,#83
    b.lo unavailable
    mrs x2,id_aa64isar0_el1
    ubfx x2,x2,#8,#4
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
    ld1 {v0.4s},[x1]
    ldr s1,[x1,#16]
    mov v6.16b,v0.16b
    mov v7.16b,v1.16b
    ld1 {v16.2d-v19.2d},[x0]
    rev32 v16.16b,v16.16b
    rev32 v17.16b,v17.16b
    rev32 v18.16b,v18.16b
    rev32 v19.16b,v19.16b
.macro stage kind, k
    movz w4,#(\k & 65535)
    movk w4,#(\k >> 16),lsl #16
    dup v4.4s,w4
    mov x3,#5
1:
    add v3.4s,v16.4s,v4.4s
    sha1h s2,s0
    \kind q0,s1,v3.4s
    mov v1.16b,v2.16b
    sha1su0 v16.4s,v17.4s,v18.4s
    sha1su1 v16.4s,v19.4s
    mov v5.16b,v16.16b
    mov v16.16b,v17.16b
    mov v17.16b,v18.16b
    mov v18.16b,v19.16b
    mov v19.16b,v5.16b
    subs x3,x3,#1
    b.ne 1b
.endm
    stage sha1c,0x5a827999
    stage sha1p,0x6ed9eba1
    stage sha1m,0x8f1bbcdc
    stage sha1p,0xca62c1d6
    add v0.4s,v0.4s,v6.4s
    add v1.4s,v1.4s,v7.4s
    st1 {v0.4s},[x1]
    str s1,[x1,#16]
.irp reg,0,1,2,3,4,5,6,7,16,17,18,19
    movi v\reg\().16b,#0
.endr
    mov x0,#1
    ret
unavailable:
    mov x0,#0
    ret
