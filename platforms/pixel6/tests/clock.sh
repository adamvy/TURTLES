set -euo pipefail
umask 077
d=out/clock
mkdir -p "$d"
cp build.* pack.py entry.S *.t0 *.s cpu-linux.sh "$d/"
cp -r src tests "$d/"
sha256sum out/glow.bgr
tail -c 3072000 out/tide.wav | sha256sum
cd "$d"
sed -i 's@../../work@../../../../work@g' cpu-linux.sh build.sh
sed -i "s/2003d5')),5)/2003d5')),180)/" tests/cpu.py
sed -i '/        expected=42/a\        check_clock(m,base)' tests/cpu.py
cat tests/clock-check.py tests/cpu.py >tests/both.py
mv tests/both.py tests/cpu.py
sed '/^testIPC testHeader testRing soundOpen/,$d' tests/pcm-path.t0 >check.t0
sed '/^srcCmd 1 /d' tests/concert-control.t0 >>check.t0
cat tests/clock.t0 >>check.t0
unset T0_ASSET T0_RADIO T0_USB_BOOT T0_PIPE_TEST
T0_GLOW=1 bash cpu-linux.sh sound.t0 tracker.t0 score.t0 graphics.t0 Afterglow.t0 concert.t0 sound-control.t0 sound-clock.t0 check.t0
