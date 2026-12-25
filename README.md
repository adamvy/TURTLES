# TURTLES
TURTLES Ultra-Recursive Tool for Language EnvironmentS

An experimental language creation system.

[Open the T0 playground](https://turtles-arm.adam-vany.chatgpt.site) to edit and run graphics scripts in a bare-metal ARM64 emulator. Choose **Afterglow** and press **Run T0** to compile the scene and draw all 960 frames in sequence. The [public build](tools/afterglow) uses a single UART and needs no account.

## Local ARM demo

On macOS or Linux, install Node.js 22 or newer with npm and QEMU 9.2+ with a graphical display. On macOS, use `brew install node qemu`. On Linux, look for `qemu-system-aarch64` with GTK or SDL support. From the repository root run

```sh
./demo
```

The launcher installs its locked dependencies on first use and opens [ChatGPT sign-in](https://developers.openai.com/siwc/token-sharing-open-source/) in your browser. Return to the terminal after authorizing plan usage. For graphics without sign-in or downloads, run `./demo --offline`.

To boot the graphics monitor without loading the optional native compiler, run `./demo --monitor`. Enter `'compiler.t0 include` at any time to load it and compile words you already defined.

Run `./demo --afterglow` for the silent 960-frame portrait demo. The guest compiles the scene blocks to AArch64 with `&afterglow compileTree`, targets 60 Hz and returns to the prompt. The 180 × 360 image maps to the PinePhone panel at exactly 4×. See [the T0 compiler](src/arm/compiler.t0) and [examples, calling convention and benchmarks](src/arm/COMPILER.md).

**Type in the launching terminal** (UART0). QEMU displays the 180 × 360 framebuffer in its own window. Try these lines at the T0 prompt.

```text
{ x | x 2 * } compile ::twice
21 twice print
0 cls 90 180 45 9 disc
90 180 point print
" Draw a sunset over mountains" ask
```

Keep the space after the opening quote. The compiled example prints 42. The graphics example draws a mint disc and reads back colour 9. The final line asks ChatGPT to draw. Type `turtle` to restore the boot image. Press Ctrl-C or close QEMU to exit.

**Model output runs immediately in the guest.** Each `ask` uses your ChatGPT plan and sends the prompt plus the [T0 drawing vocabulary](tools/demo/guide.txt). UART1 streams T0 code back. The console remains usable during inference. Each line runs in the shared T0 environment when the keyboard is idle. A failed stream can leave a partial drawing. Both UARTs can compile T0, inspect guest memory, install arbitrary ARM code, change definitions, issue requests or hang the machine. Use trusted prompts. See the [launcher notes](tools/demo/README.md) for accounts, diagnostics and tests.

![Turtles](turtles.png)

[A Short Presentation on TURTLES](https://docs.google.com/presentation/d/1-irLTlLX8lQCXIby8AH4SC7q8lq6VhL9OTqDS79akxY/edit#slide=id.p)

T0

T0 is the lowest-level language in TURTLES, and is meant to act like a VM for higher-level languages. Like Java's JVM and the Forth programming language, it is stack based.
It is lexically scoped and supports closures.

T0 is currently written in Javascript, as this provides an easy development environment,
but is also the start of a C version.

Goals

TURTLES is meant to allow for experimentation in the following areas:
1. GC-aware data-structures. [Copying Garbage Collectors](https://en.wikipedia.org/wiki/Cheney%27s_algorithm#:~:text=Garbage%20collection%20is%20performed%20by,previous%20stop%20and%20copy%20technique.) work by dividing memory into two pools and when one becomes full, then copying all live objects to the other pool and then freeing the whole original pool. But if you're going to copy something like a binary-tree, why would you just blindly copy it as is, when with similar effort, you could instead create a perfectly balanced version in the new pool? Similarly, hashtables, vectors and caches could all be resized to more desirable sizes when copied.
2. Flyweight objects. By separating an object's class from its data (the flyweight pattern), you could remove some of the size and performance overhead often caused by OO languages. For example, if you wanted to create a homogeneous Array of Integer objects, the array could store the class only once, rather than for each instance, and the resulting array would be much smaller. Similarly, when classes are known in methods, the class handling code could be partial-eval-ed away, resulting in procedural code with no dynamic dispatch overhead.  
3. Extensibility through FOAM-like axioms.

Targets

1. RP2040 microcontroller.
2. The KAOS operating system (which doesn't exist yet).

Higher-Level Languages

Currently, the following higher-level languages are (partially) supported:

1. JS - a subset of a Javascript-like language.
2. [SOM](http://som-st.github.io/) - a subset of the Smalltalk language.

The intention is to create T1 as a derivative of SOM and and then T2 as higher-level
axiom-based language on top of T1 (maybe to be named "Axiom").

An ARM Cortex M0+ assembler is also planned, as this is the controller used by the RP2040.

## Multilanguage REPL and AArch64 port

[Try the REPL](https://adamvy.github.io/TURTLES/) or [download an image](https://github.com/adamvy/TURTLES/releases/latest).
The page can run either the original JavaScript interpreter or an ARM image in browser QEMU. Changing the execution backend starts a fresh session; changing only the language does not.
Both use the same `src/parsers.js`, `src/jsparser.js` and `src/som.js`, written in T0. One image loads T0 and both language layers at boot. `:js` and `:som` select the active reader/compiler; `:t0` returns to T0. Switching preserves the shared stack, bindings, closures and heap; only reboot starts a new session. The language buttons do the same thing. The JS-like layer adds functions, arrows, mutable lexical closures, recursion and returns. It remains a dialect: `let` is function-scoped; there are no objects, classes, string literals, `const`, declaration hoisting or full ECMAScript semantics.

The SOM reader follows Kevin’s direct SOM-to-T0 compiler: objects are closures with captured fields and per-object message dispatch. There is no separate tagged SOM object model or central message dispatcher. For example, `[ :x | x * x ] value: 9` yields `81`. Numeric operators compile directly to T0 arithmetic. For strings, `,` concatenates, `length` gives the native string length, `at:` reads a character at a one-based native offset, and `printString` prints text; arrays use `size`, `arrayAt:` and `at:put:`. On ARM, those string lengths and offsets are bytes. Inheritance delegates to parent closures; parent fields are accessed through inherited methods. It is an experimental subset: fractional literals, native `primitive` declarations, nonlocal returns from blocks (`^` inside `[ ... ]`), and the full SOM standard library are unsupported. Method `^` returns are supported. Different readers share storage, but their object models and calling conventions can differ.

The ARM target is **ARMv8-A / AArch64, Cortex-A53, QEMU `virt-8.2`, 512 MiB RAM**, with a PL011 serial console. This is separate from the RP2040 target discussed above. There is no guest OS, C runtime or garbage collector. The arena and heap grow until exhausted, then halt; reboot clears memory. ARM uses untagged 64-bit stack words: integers are immediate, while strings, arrays and closures are raw pointers with no type headers. Operators assume the documented representation; passing the wrong kind of value can fault or hang. ARM strings store UTF-8: `len` and `byteLen` count bytes, while `strlen` counts Unicode code points. `charAt` decodes at a byte offset, `nextCharPos` advances to the next character, and `$indexOf` returns a byte offset. On arrays, `len` counts elements; `@`, `:@` and `indexOf` operate on array elements. Parser streams use `len`, `charAt` and `nextCharPos`; `ip_` also uses byte offsets. `charCode` constructs a full Unicode scalar; invalid scalar values become U+FFFD. The JavaScript prototype keeps ordinary `.length` and `.charAt()` behavior, with `nextCharPos` adding one. JavaScript host-object/prototype access is unavailable on ARM. The parser/compiler runs in T0; rebuilding the native boot image from within the guest remains future work. Physical hardware boot is not yet demonstrated.

ARM arithmetic uses signed 64-bit integers. Addition, subtraction, multiplication and nonnegative integer powers wrap modulo 2^64; division truncates toward zero (`MIN / -1` wraps to `MIN`). Division by zero and negative exponents report errors. Decimal literals must fit the signed range; floating-point literals are unsupported in this first pass. Zero is false and also represents missing values. The JavaScript host retains its Number arithmetic and host value representation; the ARM JS-like and SOM readers inherit integer arithmetic.

Use explicit operations where the representation matters:

| Purpose | T0 word |
| --- | --- |
| Integer arithmetic / word equality | `+`, `-`, `*`, `/`, `mod`, `=` |
| String concatenation / equality | `+$`, `=$` |
| String ordering | `$<`, `$<=`, `$>`, `$>=` |
| Integer / string output | `print`, `print$` |
| Integer to string / string to integer | `>$`, `parseInt` |
| String-selector dispatch / word dispatch | `switch$`, `switch` |

`join` joins an array of strings; format numbers with `>$` first. `string?`, `array?`, generic object properties and checked function calls are absent from ARM. The automatic JS/SOM REPL result is printed as a signed word; use explicit string output for text. Parser combinators require parser values: write `[ 'hello lit 'world lit ] seq`. There is no implicit conversion from a string into a literal parser.

Build with Node.js 20 or newer; no dependencies or external assembler are required:

```sh
npm run build      # build/turtles.{elf,bin}
npm start          # builds and serves the REPL at http://127.0.0.1:63820/
```

Install QEMU (`brew install qemu` on macOS, `sudo apt install qemu-system-arm` on Ubuntu). Run a downloaded image from its directory:

```sh
qemu-system-aarch64 -machine virt-8.2 -cpu cortex-a53 -accel tcg -m 512M -smp 1 -nographic -device loader,file=turtles.elf,cpu-num=0
```

Use `build/turtles.elf` for local builds. The image starts at `t0>`; use `:js`, `:som` or `:t0` to change languages, and `:help` for commands. Exit with Ctrl-a, then x. Enter `:paste`, a multiline program, and `:end` on its own line. For raw binaries, use `loader,file=turtles.bin,addr=0x40200000,cpu-num=0,force-raw=on` instead.

The browser downloads ~58 MB of [QEMU Wasm](https://github.com/ktock/qemu-wasm) on demand from pinned, checksum-verified author-hosted assets. Their exact source commit was not supplied by the author. Desktop Chrome is the primary browser target; shared Wasm memory reserves more address space than the guest's 512 MiB RAM. A small service worker enables cross-origin isolation on GitHub Pages. Programs stay in the browser.

`src/arm/` holds the assembly runtime and JavaScript image builder. `npm run build:site` packages `dist/` and `build/release/`; pushing a `v*` tag publishes immutable images with SHA-256 checksums and updates the site. Earlier experimental releases remain available under their original tags.
