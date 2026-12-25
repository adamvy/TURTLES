# Afterglow in a browser

The public demo needs only static hosting. The worker boots the Afterglow
image with autoplay disabled, then sends commands through the guest's
serial console. The separate ELF download plays the entire show on boot.
Each live animation step runs a single frame with the guest's normal
allocation rollback. The opening film comes from the same 960 frames
captured and compared by the QEMU benchmark.

From the repository root with Node 22+, QEMU 9.2+ and ffmpeg installed:

```sh
node tools/demo/afterglow.mjs --runs 0 --capture build/frames
cd tools/afterglow
npm ci
npm run build
python3 -m http.server --directory dist 8000
```

Open http://localhost:8000. For a public deployment publish only the
contents of this directory's generated `dist/`. No credentials are used.
