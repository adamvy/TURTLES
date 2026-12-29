set -euo pipefail
# Render in a disposable copy. Only the CPU test uses synthetic output RAM.
d=out/render
mkdir -p "$d"/tests
cp build.* pack.py entry.S *.t0 *.s cpu-linux.sh "$d/"
cp -r src tests "$d/"
cd "$d"
sed -i 's@../../work@../../../../work@g' cpu-linux.sh build.sh
sed -i 's/)),5)$/)),300)/;s/\[(1,0x80000000),(2,0x82000000)\]/[(1,0x80000000)]/; /        expected=42/a\        if result==42:\n            with (out/"concert.raw").open("wb") as f:\n                for j in range(0,960,16): f.write(m.memory(base+268435456+j*262416,16*262416))' tests/cpu.py
unset T0_ASSET T0_RADIO T0_USB_BOOT T0_PIPE_TEST
T0_GLOW=1 bash cpu-linux.sh sound.t0 tracker.t0 score.t0 graphics.t0 Afterglow.t0 concert.t0 tests/render.t0
cd ../..
python3 tests/mux.py ../../work/mode-test/out/concert.raw
ffmpeg -v error -y -f rawvideo -pixel_format bgr0 -s 180x360 -framerate 60 -i out/glow.bgr -i out/tide.wav -vf scale=540:1080:flags=neighbor -c:v libvpx-vp9 -pix_fmt yuv420p -row-mt 1 -threads 8 -speed 4 -crf 21 -b:v 0 -c:a libopus -b:a 192k evidence/Afterglow-Glass-Tide.webm
