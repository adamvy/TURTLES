# AArch64 test machine only, using the existing clock fixture and VM RAM.
set -euo pipefail
umask 077
test "$(df --output=avail -B1 . |tail -1)" -gt 53955526656
d=out/avsync
mkdir -p "$d"/tests
cp build.* pack.py entry.S prelude.t0 memory.t0 handoff.t0 main.t0 cpu-linux.sh "$d/"
cp display.s playback.s sound.t0 sound-control.t0 sound-clock.t0 tracker.t0 score.t0 graphics.t0 Afterglow.t0 concert.t0 "$d/"
cat present.s >>"$d/display.s"
sed -i "s/runFrames:'run_frames'/runFrames:'run_frames',present4:'present4'/" "$d/build.mjs"
cp -r src "$d/"
cp tests/{tree.py,cpu.py,screen.py,enter.S} "$d/tests/"
sed '/^testIPC testHeader testRing soundOpen/,$d' tests/pcm-path.t0 >"$d/check.t0"
sed '/^srcCmd 1 /d' tests/concert-control.t0 >>"$d/check.t0"
sed '/^{ n let 0 4 vector :shot/,$d' tests/clock.t0 >>"$d/check.t0"
cat tests/avsync.t0 >>"$d/check.t0"
sed -n '/^2 4 vector :pathStep/,/^} ::chipField/p' amp-tdm.t0 >>"$d/check.t0"
sed '/^} ::listenFrame/q' amp-listen.t0 >>"$d/check.t0"
cat tests/gate.t0 >>"$d/check.t0"
sed -n '/^{ p j count /,$p' tests/clock.t0 |sed -e 's/&recordScene pumpConcert/\&checkedFrame pumpConcert/' -e 's/&recordScene compileTree/\&sceneReady compileTree/' >>"$d/check.t0"
echo 'firstState 2 @ 20 = & firstState 3 @ 140 = & firstState 4 @ 120 = & firstState 5 @ 0 = & muted & 1 gate 3 @ = &' >>"$d/check.t0"
cat tests/clock-check.py tests/avsync-check.py tests/cpu.py >"$d/tests/cpu.py"
cd "$d"
sed -i 's@../../work@../../../../work@g' cpu-linux.sh build.sh
sed -i "s/2003d5')),5)/2003d5')),240)/" tests/cpu.py
sed -i '/        expected=42/a\        check_clock(m,base)\n        check_band(m,base)' tests/cpu.py
unset T0_ASSET T0_RADIO T0_USB_BOOT T0_PIPE_TEST
T0_GLOW=1 bash cpu-linux.sh sound.t0 tracker.t0 score.t0 graphics.t0 Afterglow.t0 concert.t0 sound-control.t0 sound-clock.t0 check.t0
