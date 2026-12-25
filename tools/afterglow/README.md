# T0 playground

The browser and the downloadable ELF boot the same ARM64 graphics monitor.
Each example is text sent through UART0. Afterglow comes from
[`src/arm/Afterglow.t0`](../../src/arm/Afterglow.t0) with a compile and run
command appended by the build. The program runs only on request.

The worker yields at the return instruction of `show`. The page paints the
framebuffer before resuming the guest at the return address. Stop takes the
existing REPL recovery path on the next frame. Reboot replaces the worker.
Use `show` in your own loops to see each frame.

From the repository root with Node 22+ and Python 3:

```sh
cd tools/afterglow
npm ci
npm run build
python3 -m http.server --directory dist 8000
```

Open http://localhost:8000. For a public deployment publish only the
contents of this directory's generated `dist/`. No credentials are used.
