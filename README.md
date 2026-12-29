# TURTLES

*TURTLES Ultra-Recursive Tool for Language EnvironmentS*

## Mission

Build an operating system from a small, understandable computational
foundation, where increasingly powerful abstractions are expressed in
the system's own language and can be compiled away whenever sufficient
information is available.

Our target is **FONE**, a phone that boots directly into a live,
self-hosting FOAM4 environment. You describe a task by voice or text.
Agents can write code, use the hardware and build an interface for that
task. We want to develop FOAM4 primarily in FOAM4.

## Start with the Pixel 6

[Pixel 6 development](platforms/pixel6/README.md) is the current focus.
T0 boots on bare metal. It is a stack language with lexical closures.
The [reader and binder](platforms/pixel6/src/arm/SELF_HOSTING.md),
[copying collector](platforms/pixel6/src/arm/gc.t0) and
[AArch64 compiler](platforms/pixel6/src/arm/COMPILER.md) are written
in T0. The FOAM4 and agent layers are still ahead.

**T0 abstractions should become free whenever the compiler has enough
information to evaluate them away.** The [compiler direction](platforms/pixel6/src/arm/COMPILER.md#direction)
explains how partial evaluation can discover what a block does and remove
the cost of calling it.

The [Afterglow demo](platforms/pixel6/AFTERGLOW.md) exercises graphics
and [live audio](platforms/pixel6/AUDIO.md). Two runs on the paired T0
runtime each submitted 960 frames and drained 768,000 stereo sample pairs
over a 16-second score. The [Wi-Fi notes](platforms/pixel6/WIFI.md)
describe separate native driver tests.

Start with the [CPU checks](platforms/pixel6/README.md#cpu-checks).
Hardware experiments require a dedicated development phone and a verified
recovery path. Keep vendor assets, device images and credentials local.

## Language experiments

The [reference runtime](src/README.md) preserves the earlier T0, JavaScript-like
and SOM language experiments. With Node.js 20 or newer, `npm test` checks
the assembler and builds the reference ARM images. `npm run test:boot`
also exercises all three readers with a local QEMU installation. Those
images target the QEMU virtual board and contain no Pixel assets.

[A Short Presentation on TURTLES](https://docs.google.com/presentation/d/1-irLTlLX8lQCXIby8AH4SC7q8lq6VhL9OTqDS79akxY/edit#slide=id.p)
