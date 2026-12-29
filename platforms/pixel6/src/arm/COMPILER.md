# From T0 blocks to AArch64

The Pixel image loads [arm64.t0](arm64.t0), [compiler.t0](compiler.t0)
and [types.t0](types.t0) during boot. The guest compiles T0. The host
assembler prepares the boot image.

## Try it

This is ordinary T0 source for a build input. The bounded USB console
accepts a smaller vocabulary and compiles validated definitions itself.

```t0
{ x | 40 x + } ::plusForty
2 plusForty 42 = &
&plusForty compileTree
2 plusForty 42 = &
```

Run `sh build.sh tests/partial.t0` for both exception levels in QEMU.
Inspect an entry with `&plusForty compiled?` and its original text with
`&plusForty source`. `machineCode` generates a fresh instruction array
without installing it. `compile` replaces just the requested entry and
returns the closure. `compileTree` consumes it and follows static calls
and nested blocks. Each uncompiled definition is installed at most once
per walk.

## What the compiler can evaluate

The compiler tracks the two most recent operand types and the known type
argument of `as`. It folds adjacent numeric constants through registered
pure operations. For a literal passed to a unary block it can evaluate up
to ten operations with two known operands. Captures, writes and other calls
end this reduction. An installed child qualifies only if this walk compiled
its ordinary body. The compiler never invokes user methods to infer types.

```t0
{ a b self | a b - self as } copyBits typeMethods :delta
{ x | x delta as 2 + } ::subtract
&subtract compileTree
44 subtract dup type delta = swap Integer as 42 = & &
```

The library defines `+` as `{ a b | a b a type .add }`. The registered
binary send identifies the resolver definition and the slot containing
the method. For a known receiver the compiler can inline a pair of argument
reads, a pure primitive, and an optional cast back to the receiver type.
Other methods use ordinary dispatch. The compiler limits guarded reductions
to four per body. It checks the live call target, definition length and
entry. Method guards also check the receiver and reload its selected method.
A mismatch or insufficient stack room resumes interpretation before the
reduced operation. A replacement can therefore change an existing caller.

When the caller cannot establish the receiver type, a registered binary
send can still check the sample type and live method at its own entry.
A match executes the primitive without allocating a frame. A miss enters
the interpreter with the original closure and operands.

The AArch64 emitter groups stack checks for runs of literal loads, lexical
reads and scalar operations with known stack effects. Division or remainder
by zero resumes interpretation before consuming the operands. The inclusive
`for` loop has a separate recipe that calls the live callback and falls
back to the T0 loop for a noninteger starting index or insufficient stack
room. These are current shortcuts. `compileTree` compiles reachable
definitions separately and does not generally inline their bodies.

## Direction

**T0 abstractions should become free whenever the compiler has enough
information to evaluate them away.** When a program is slow, ask what
the programmer knows that the compiler has yet to discover.

Consider a block passed to another word.

```t0
{ x f | x f () } ::applyOne
{ x | x { n | n n * } applyOne 7 + } ::squarePlusSeven
```

The caller supplies a known block even when the value of `x` is unknown.
Our goal is to inline `applyOne` and its callback, keep the product in
a register and follow the T0 definition of `+` through `type`, the
resolver and the selected method.
With the standard integer method established, the arithmetic reduces to
`mul` and `add`. A constant input lets us fold both operations.
A program that replaces the method must still see its new behavior.

### How to get there

1. **Evaluate the program symbolically in T0.** Track the operand stack
   and lexical slots across calls. A value and its type can each be known
   or unknown. Evaluate pure operations on constants. Emit code for the
   remaining work, preserving the order of effects such as device reads.
2. **Follow known blocks.** Inline a known definition with its actual
   environment. Preserve shared mutable slots. Keep temporary values in
   registers and materialize pairs, frames and closures when they escape
   or an ordinary call needs them. Bound expansion and keep a normal call
   for unknown targets or recursion that would exceed the budget.
3. **Carry facts through control flow.** Select a known branch. Where
   paths meet, retain only facts valid on every path. For a loop, check
   that facts assumed at entry still hold on the next iteration.
4. **Preserve live editing.** Guard mutable dependencies or invalidate
   callers when they change. A fallback must restore the stack and resume
   before the affected operation without replaying earlier effects.

### What would count as progress

Use a new user-defined type and a new higher-order loop as tests. The
compiler should discover the method without a `binarySend` registration
and inline a known, nonescaping callback without a recipe for that loop.
Check the emitted instructions and require zero per-iteration allocation
for a simple numeric reduction. Compare against interpretation after
method replacement, shared capture mutation and named returns.

Retire the corresponding special cases once the general path passes those
tests and sustains Afterglow with live audio. Track compile time, generated
bytes, arena use, runtime cost and source lines at each step. The paired
Pixel 6 baseline submitted all 960 frames in a 16-second score twice,
with zero scene skips and 768,000 stereo sample pairs drained per run.
These counts measure submissions and audio drain. They do not verify
individual panel refreshes or acoustic output.

## The calling convention

`runtime_call` accepts a closure in x0. Its first word points to a shared definition, its second to the captured environment. x1 receives the definition. The first three words of the definition are a T0 array header (length, capacity, data pointer). The remaining four hold arity, entry address, slot count and return name. The entry is still at byte offset 32. Calling a block jumps to the entry. The initial entry is `interpret`. Most generated entries jump to the same frame setup through `frameEntry` with the native body in x2. Hand-installed code can still use the raw entry convention.

The shared frame handles arguments, captures, locals and named returns. In a generated body x19 points at the instruction pairs, x20 at the definition, x25 at the lexical frame and x26 at the pending-return flag. x27 holds the return address. x21 starts at the old array length. A native body can set x21 to a cell index to resume interpretation there. If a running block appends to itself, returning with the old length runs just the appended instructions.

x16 and x13 hold the top payload and type. Zero in the type lane denotes
Integer. x22 advances in 16-byte steps. At depth two the second value is
at x22 minus 32 and its type at x22 minus 24. The interpreter spills the old
top on a push and restores both words on a pop. A zero pair below the base supplies
the empty value. Locals and ordinary arrays also hold pairs. Packed vectors
and instruction bodies retain their raw element widths. Typed instruction
operands refer to stable paired cells updated by [the collector](gc.t0).

The Pixel runtime leaves the native stack pointer untouched. The assembler expands
`keep x19, x30` and `resume x19, x30` to save and restore live registers in a
128-byte arena record. x18 links active continuations. x15 links recycled records
and can change across any call. x14 and x17 are scratch. Hand-installed code
must follow these conventions. Lexical frames link only to lexical parents,
so an escaping closure cannot retain the dynamic return chain.

A scoped allocator detaches local records on normal return and on abort.
Dynamic lookup via `??` uses parser state and is rejected inside `withScratch`
and `withArena`. Resolve the name before entering the scope.

The default compiler lets a final handler return directly to the shared
epilogue. A call there or at the interpreter's last pair can reuse the
continuation when both definitions share a return label and the caller
has no pending append or live `emit` target. Custom recipes using
`viaHandler` still regain control. Use `emit` for late code changes.
Direct mutation through `ops` cannot preserve these guarantees.

Ordinary returns and tail transfers rewind a lexical frame if it ends at
the allocation cursor. Creating a closure above the frame prevents reuse. Hand-installed
code must never publish a raw x25 pointer. Captures use ordinary closures.

## Inspect a block

The interpreter and compiler read the same flat T0 array. Each instruction occupies two 64-bit cells, a handler address and its operand. A local stores its slot in the low 32 bits and its lexical depth in the high 32 bits. Arithmetic handlers ignore their operand.

```t0
{ x | x 2 * } ::twice
&twice ops len 2 / print     // 3 instructions
&twice ops 2 @ literalOp = print   // 1
&twice ops 3 @ print         // the literal 2
```

Treat `ops` as a live view for inspection. Raw writes through `:@` bypass native entry invalidation. `firstOp` returns the current data pointer, which can change after an append.

Opening a block marks the compiler stack. Closing it copies the pairs to the arena and rewinds to the mark. The Pixel builder scratch area runs from offset 0xf0000 up to 0x160000 relative to vm_start. A body that outgrows this space, or receives an `emit` during nested compilation, moves to ordinary array storage. Immediate evaluation calls the handler directly.

A late `emit` extends the shared array and restores the interpreter entry. The interpreter checks the length again when it reaches the old end, so even a running block can extend itself. For example, `{ | i[ ] " 33 emit" eval } () print` prints 33.

## Extending the compiler in T0

`onOp` registers an emitter by opcode. An emitter takes a live body and
cell index, then emits instruction words. `viaHandler` calls the existing
handler and checks for a pending return. Custom opcode registration disables
partial evaluation for later compilations. `onWord` registers a generator
by definition. It takes a closure and returns an instruction array.
Aliases share the registration. A new definition with the same name has
a different key.

## Limits

- Registering an emitter affects future compilations. Use `compile` to rebuild an already installed definition. A late `emit` resets the entry and invalidates a word registration tied to the old body length.
- The general compiler handles bodies up to 2,048 operations, the range of its indexed loads. Longer bodies keep their existing entry. Very deep or high-numbered locals use the normal handler.
- The [installer](native.s) accepts 1 to 65,536 unsigned instruction words ending in RET. It copies them to fresh arena memory, synchronizes the instruction cache and publishes the entry. It cannot verify an emitter's correctness. Old code remains allocated until reset.
- The boot image stores a source span immediately before each definition. Nested definitions share input bytes. `source` returns the original text, including after a late `emit`.
