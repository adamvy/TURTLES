# Reference implementations

For the current phone runtime use [Pixel 6](../platforms/pixel6/README.md).
The reference image runs T0, a JavaScript-like dialect and SOM in the same
session. It uses the original single-word value representation.

## Building the reference image

From the repository root, run `npm run build` with Node.js 20 or newer.
With QEMU 8.2 or newer installed, run

```sh
qemu-system-aarch64 -machine virt-8.2 -cpu cortex-a53 -accel tcg -m 512M -smp 1 -nographic -device loader,file=build/turtles.elf,cpu-num=0
```

Use `:js`, `:som` or `:t0` to switch readers while preserving the stack
and bindings. Type `:help` for commands. Exit with Ctrl-a, then x.
For earlier QEMU versions, select an available machine for the boot tests
with `QEMU_MACHINE=virt-7.2 npm run test:boot`.

The build extracts T0 source from [parsers.js](parsers.js),
[jsparser.js](jsparser.js) and [som.js](som.js).

`npm run build:release` packages the reference ELF and raw image,
license, manifest and checksums under `build/release/`. Only version
tags publish [releases](https://github.com/adamvy/TURTLES/releases).

## Language notes

The JavaScript-like subset supports functions, arrows, mutable lexical
closures, recursion and returns. Its `let` is function-scoped. It lacks
objects, classes, string literals, `const` and declaration hoisting.

The SOM reader follows Kevin’s direct SOM-to-T0 compiler: objects are closures with captured fields and per-object message dispatch. There is no separate tagged SOM object model or central message dispatcher. For example, `[ :x | x * x ] value: 9` yields `81`. Numeric operators compile directly to T0 arithmetic. For strings, `,` concatenates, `length` gives the native string length, `at:` reads a character at a one-based native offset, and `printString` prints text; arrays use `size`, `arrayAt:` and `at:put:`. On ARM, those string lengths and offsets are bytes. Inheritance delegates to parent closures; parent fields are accessed through inherited methods. It is an experimental subset: fractional literals, native `primitive` declarations, nonlocal returns from blocks (`^` inside `[ ... ]`), and the full SOM standard library are unsupported. Method `^` returns are supported. Different readers share storage, but their object models and calling conventions can differ.

The ARM target is **ARMv8-A / AArch64, Cortex-A53, QEMU `virt-8.2`, 512 MiB RAM**, with a PL011 serial console. There is no guest OS, C runtime or garbage collector. The arena and heap grow until exhausted, then halt; reboot clears memory. ARM uses untagged 64-bit stack words: integers are immediate, while strings, arrays and closures are raw pointers with no type headers. Operators assume the documented representation; passing the wrong kind of value can fault or hang. ARM strings store UTF-8: `len` and `byteLen` count bytes, while `strlen` counts Unicode code points. `charAt` decodes at a byte offset, `nextCharPos` advances to the next character, and `$indexOf` returns a byte offset. On arrays, `len` counts elements; `@`, `:@` and `indexOf` operate on array elements. Parser streams use `len`, `charAt` and `nextCharPos`; `ip_` also uses byte offsets. `charCode` constructs a full Unicode scalar; invalid scalar values become U+FFFD. The JavaScript prototype keeps ordinary `.length` and `.charAt()` behavior, with `nextCharPos` adding one. JavaScript host-object/prototype access is unavailable on ARM. The parser/compiler runs in T0; rebuilding the native boot image from within the guest remains future work. The separate Pixel 6 runtime boots on physical hardware.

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

## Early experiments

TURTLES is meant to allow for experimentation in the following areas:
1. GC-aware data-structures. [Copying Garbage Collectors](https://en.wikipedia.org/wiki/Cheney%27s_algorithm#:~:text=Garbage%20collection%20is%20performed%20by,previous%20stop%20and%20copy%20technique.) work by dividing memory into two pools and when one becomes full, then copying all live objects to the other pool and then freeing the whole original pool. But if you're going to copy something like a binary-tree, why would you just blindly copy it as is, when with similar effort, you could instead create a perfectly balanced version in the new pool? Similarly, hashtables, vectors and caches could all be resized to more desirable sizes when copied.
2. Flyweight objects. By separating an object's class from its data (the flyweight pattern), you could remove some of the size and performance overhead often caused by OO languages. For example, if you wanted to create a homogeneous Array of Integer objects, the array could store the class only once, rather than for each instance, and the resulting array would be much smaller. Similarly, when classes are known in methods, the class handling code could be partial-eval-ed away, resulting in procedural code with no dynamic dispatch overhead.
3. Extensibility through FOAM-like axioms.

The earlier C implementation lives in [C](C/). Run `cd src/C && ./build.sh && ./a.out` from the repository root.
