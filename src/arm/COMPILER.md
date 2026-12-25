# From T0 blocks to AArch64

Run `./demo --offline` for an interactive graphics VM, or `./demo` with the ChatGPT connection. Both boot the same image. The terminal and the intelligence peripheral share the dictionary, value stack, compiler and native entry points. A line received over UART1 can do anything you can do from UART0, including executing arbitrary native instructions in the guest.

## Try it

The graphics image bundles [compiler.t0](compiler.t0) as source. `./demo` and `./demo --offline` load it through `include`. To start with just the interpreter and the graphics words, run `./demo --monitor`. The following session loads the compiler after defining a word.

```t0
{ x | x x * } ::square
7 square print
'compiler.t0 include
&square compile drop
7 square print
```

Both calls print 49. The small non-graphics image from `npm run build` omits the compiler module and native installer entirely.

Enter the following examples one line at a time after loading the module.

```t0
{ x | x 2 * 1 + } ::odd
&odd source print$
&odd compiled? print
&odd machineCode { instruction | instruction print } do
&odd compile drop
&odd compiled? print
20 odd print
```

The two status checks print 0 and 1. The result is 41. You can also compile an anonymous block directly.

```t0
{ x | x 2 * } compile ::twice
21 twice print
```

[The entire compiler](compiler.t0) runs in the guest. The host assembler builds the boot image. It never sees the expression being compiled at the prompt.

## The calling convention

`runtime_call` accepts a closure in x0. Its first word points to a shared definition, its second to the captured environment. x1 receives the definition. The first three words of the definition are a T0 array header (length, capacity, data pointer). The remaining four hold arity, entry address, slot count and return name. The entry is still at byte offset 32. Calling a block jumps to the entry. The initial entry is `interpret`. Generated entries jump to the same frame setup through `frameEntry` with the native body in x2. Hand-installed code can still use the raw entry convention.

The shared frame handles arguments, captures, locals and named returns. In a generated body x19 points at the instruction pairs, x20 at the definition, x25 at the lexical frame and x26 at the pending-return flag. x27 holds the return address. x21 starts at the old array length. A native body can set x21 to a cell index to resume interpretation there. If a running block appends to itself, returning with the old length runs just the appended instructions.

x16 holds the top of the T0 stack. x22 points one cell past its logical location. At depth two, the second value is at [x22, -16]. Every push spills the previous top and every pop restores it. A reserved zero cell below the stack supplies the empty value. The guest assembler emits direct branches without linker trampolines. Calling external AArch64 code would require saving x16.

## Inspect a block

The interpreter and compiler read the same flat T0 array. Each instruction occupies two 64-bit cells, a handler address and its operand. A local stores its slot in the low 32 bits and its lexical depth in the high 32 bits. Arithmetic handlers ignore their operand.

```t0
{ x | x 2 * } ::twice
&twice ops len 2 / print     // 3 instructions
&twice ops 2 @ literalOp = print   // 1
&twice ops 3 @ print         // the literal 2
```

Treat `ops` as a live view for inspection. Raw writes through `:@` bypass native entry invalidation. `firstOp` returns the current data pointer, which can change after an append.

Opening a block marks the compiler stack. Closing it copies the pairs to the arena and rewinds to the mark. The scratch stack grows up from 0x40c00000 to 0x41000000. A body that outgrows this space, or receives an `emit` during nested compilation, moves to ordinary array storage. Immediate evaluation calls the handler directly.

A late `emit` extends the shared array and restores the interpreter entry. The interpreter checks the length again when it reaches the old end, so even a running block can extend itself. For example, `{ | i[ ] " 33 emit" eval } () print` prints 33.

## Extending the compiler in T0

There are two independent lookups. Both use T0 arrays with open addressing. The keys are addresses, so aliases share a registration and a new definition under an old name has its own identity.

- **`onOp`** takes a sample block and an emitter. The key is the first instruction's handler. The emitter takes the live body and a cell index and leaves AArch64 words on the stack. The default, `viaHandler`, emits a call to the original handler with its operand, then checks for a pending return. Execution continues in native code.
- **`onWord`** takes a closure and a generator keyed by the shared definition. The generator takes a reference to that definition and returns an array of AArch64 words. The prelude's `for` registers an inclusive counted loop this way. `&for compile drop` installs it. Its callback is an ordinary T0 closure. The original T0 loop remains available for inspection and fallback.

For example, try this in a fresh session. The emitter prints the cell index at compile time and delegates code generation to the normal handler path.

```t0
{ | + } { body pc | pc print body pc viaHandler } onOp
{ x | x 1 + } compile ::inc
41 inc print
```

The compiler prints 4 for the position of `+` in the array. Calling `inc` prints 42. To restore the arithmetic specialization, register its original emitter again.

```t0
{ | + } { pc | popLeft 2333081616 } binaryOp
&inc compile drop
```

`inlineOp` also records the numbers of inputs and outputs. `binaryOp` supplies two and one. The compiler uses one stack bounds check across each run of known stack effects. If the check fails, it resumes interpretation at the beginning of the run. A zero divisor resumes at the division itself, preserving prior effects and the interpreter's error behavior.

`compile` replaces only the requested definition's entry and returns the closure. `compileTree` follows statically bound calls and nested block literals, compiling each uncompiled definition once. It consumes the closure and leaves no result. Dynamic calls and switch choices still work through their handlers. Existing calls consult the current entry, so recompiling a callee does not require recompiling its callers.

## Limits

- Registering an emitter affects future compilations. Use `compile` to rebuild an already installed definition. A late `emit` resets the entry and invalidates a word registration tied to the old body length.
- The general compiler handles bodies up to 2,048 operations, the range of its indexed loads. Longer bodies keep their existing entry. Very deep or high-numbered locals use the normal handler.
- The [installer](native.s) accepts 1 to 65,536 unsigned instruction words ending in RET. It copies them to fresh arena memory, synchronizes the instruction cache and publishes the entry. It cannot verify an emitter's correctness. Old code remains allocated until reset.
- The demo image stores a source span immediately before each definition. Nested definitions share input bytes. `source` returns the original text, including after a late `emit`.

## Afterglow

Run `./demo --afterglow` to boot into the silent 960-frame show. It runs `&afterglow compileTree` after loading the scene definitions. The guest targets 60 Hz and returns to the prompt after about 16 seconds. A running deadline keeps the sequence on time after a late frame. The guest renders every frame in order. Host window presentation can vary. Try `802 afterglow`, `&wave source print$` or `0 960 1 &afterglow runFrames` to replay.

[All four scenes](Afterglow.t0) draw at 180 × 360, with a 720-byte stride. Each pixel covers exactly 4 × 4 physical pixels on a 720 × 1440 panel. QEMU presents an unscaled 180 × 360 guest surface. Use the viewer's zoom controls for a larger window. This is the virtual board with ramfb. A physical PinePhone still needs a board port and a display controller driver.

The animation copies each complete frame to scanout at `0x47200000` on `show`. The interactive VM displays `0x47000000` directly. The [playback loop](playback.s) reclaims the current frame's temporary allocations after checking stack balance. Its lifetime rule is specific to Afterglow. Only numbers persist in scene tables. Passing a callback which saves a new closure, array, string, definition or generated code across frames could leave dangling pointers.

## Reproduce the benchmark

From a checkout containing revision `6e794bb`, run

```sh
node tools/demo/afterglow.mjs --baseline --runs 3 --capture build/frames
```

For an extracted source archive, omit `--baseline` to compare the two current paths. Omit `--capture` to time only. The baseline uses the historical boot, VM, stack and primitives with the same portrait code, display, assembler and playback loop. The runner warms all four scenes, times 240 frames per scene without pacing and rotates process order. Each timing includes rendering, presentation and one serial round trip per batch. It excludes boot, compilation and capture. The four times in milliseconds correspond to Daybreak, Transit, Pearl and Horizon. Separate lockstep runs compare every QMP PNG byte for byte. The following command makes a 4× silent phone video from the guest frames.

```sh
ffmpeg -framerate 60 -i build/frames/f%04d.png -vf scale=720:1440:flags=neighbor -c:v libx264 -crf 15 -pix_fmt yuv420p -movflags +faststart -an build/Afterglow.mp4
```
