// Afterglow only: start count mode drawFn runFrames. Never let a reference
// allocated during a frame escape into persistent state. The scene tables
// store integers only. Roll the arena back after each balanced draw.
// Mode 0 runs unpaced, 1 targets 60 Hz.
prim_run_frames:
    cbnz x24, scratch_abort     // frame rewind only owns the stationary cursor
    keep x19, x20, x21, x25, x26, x27, x28, x30
    bl prim_binary
    mov x19, x1
    mov x20, x0
    bl prim_binary
    mov x21, x0
    mov x25, x1
    mov x26, x22
    cmp x25, #0
    b.le frames_done
    // Advance a single deadline so a slow frame doesn't permanently
    // shift the animation. Every frame still renders in order.
    mrs x27, cntvct_el0
    mrs x28, cntfrq_el0
    mov x0, #60
    sdiv x28, x28, x0
frame_next:
    // No recycled control pointer may survive the per-draw rewind.
    stp x23, x15, [x18, #64]
    adr x0, literal_head
    ldr x1, [x0]
    str x1, [x18, #80]
    mov x15, #0
    mov x0, x21
    bl value_push
    mov x0, x19
    bl runtime_call
    ldr x15, [x18, #72]
    adr x0, throw_pending
    ldr x0, [x0]
    cbnz x0, frames_done
    cmp x22, x26
    b.ne frame_unbalanced
    ldr x23, [x18, #64]
    adr x0, literal_head
    ldr x1, [x18, #80]
    str x1, [x0]
frame_clock:
    cbz x20, frame_advance
    add x27, x27, x28
frame_wait:
    mrs x0, cntvct_el0
    cmp x0, x27
    b.lo frame_wait
frame_advance:
    add x21, x21, #1
    subs x25, x25, #1
    b.ne frame_next
frames_done:
    resume x19, x20, x21, x25, x26, x27, x28, x30
    ret
frame_unbalanced:
    adr x0, frame_error
    b runtime_error
frame_error:
    .asciz "Unbalanced frame stack"
