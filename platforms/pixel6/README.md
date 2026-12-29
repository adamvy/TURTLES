# TURTLES on Pixel 6

## Mission

Build an operating system from a small, understandable computational
foundation, where increasingly powerful abstractions are expressed in
the system's own language and can be compiled away whenever sufficient
information is available.

Our first target is **FONE**, a phone that boots directly into a live,
self-hosting FOAM4 environment. You describe what you want by voice or
text. Agents can use the phone's hardware, write code and build an
interface for the task. We want to develop FOAM4 primarily in FOAM4.

## Where we are

T0 runs directly on the Pixel 6 (Oriole). A small AArch64
runtime starts a stack language with lexical closures. Its reader, name
binder, compiler and copying collector are written in T0. The FOAM4 and
agent layers are still ahead.

- [Bootstrapping T0](src/arm/SELF_HOSTING.md) explains how the system reads its own source.
- [The compiler](src/arm/COMPILER.md#direction) describes how partial evaluation can remove the cost of a T0 abstraction.
- [Afterglow](AFTERGLOW.md), [audio](AUDIO.md) and [Wi-Fi](WIFI.md) document the drivers and their hardware tests.

## CPU checks

From this directory on Linux, use Bash, Node.js 22+, Python 3, Clang with
the AArch64 target, LLD and QEMU with AArch64 system emulation.

```sh
export QEMU="$(command -v qemu-system-aarch64)"
sh tests/run.sh
bash tests/backend.sh
bash tests/avsync.sh
```

These checks use a virtual CPU and synthetic device inputs. The last
check compares all 960 frames and the full stereo score with reference
hashes. None of these commands connects to a phone.

## Device builds

The hardware scripts record a particular Oriole lab setup. They depend
on local board files, platform tools and a matching stock recovery path.
Set `TURTLES_PIXEL_SERIAL` for the dedicated test phone. For optional
recording, select a camera aimed only at the phone with `TURTLES_CAMERA`
and an audio source with `TURTLES_MIC` where required. Check the crop,
boot environment and recovery images before any hardware test.

Keep firmware, board data, credentials, recordings and device images
local. References to `out/` and `evidence/` describe local runs. The
repository contains no vendor firmware or flashable release image.
