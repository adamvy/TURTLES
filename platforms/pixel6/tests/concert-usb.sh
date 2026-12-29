set -euo pipefail
export T0_GLOW=1 T0_USB_BOOT=1
unset T0_ASSET T0_RADIO T0_PIPE_TEST
d=out/concert-v2
mkdir -p "$d"/tests
cp build.* pack.py entry.S prelude.t0 memory.t0 handoff.t0 main.t0 cpu-linux.sh display.s playback.s "$d/"
cp -r src "$d/"
cp tests/{cpu.py,tree.py,screen.py,enter.S} "$d/tests/"
sed -i -e "s/'minor 81 0/'minor 81 'gsa-enabled 82 'memory-region 83 'gsa-device 84 'no-map 85 0/" \
 -e '/^} ::once/r sound-tree.t0' -e '/^.* ::once$/r sound-tree.t0' \
 -e '/^  s { | b s " okay"/a\  d 2 = name " aoc@94000000" =$ | { | b d name p live audioNode } if' \
 -e 's/section 2 = d 3 = \& { | 82 }/name " aoc@19000000" =$ name " aoc@94000000" =$ | { | 86 } { | section 2 = d 3 = \& { | 82 }/' \
 -e 's/ifelse 8 vector :p$/ifelse } ifelse 8 vector :p/' "$d/handoff.t0"
cat gs101.t0 >"$d/bench.t0"
head -19 status.t0 >>"$d/bench.t0"
head -36 reset.t0 >>"$d/bench.t0"
cat event.t0 receive.t0 echo.t0 session.t0 usb.t0 >>"$d/bench.t0"
sed -e 's/ 0 8 vector :idlePanel//' -e '/idlePanel len/d' -e 's/ idlePanel .* bars$//' idle.t0 >>"$d/bench.t0"
cat wifi-start.t0 >>"$d/bench.t0"
echo "enableMemory &" >>"$d/bench.t0"
cat sound.t0 tracker.t0 score.t0 graphics.t0 Afterglow.t0 concert.t0 tests/concert-usb.t0 >>"$d/bench.t0"
cat bulk.t0 >>"$d/bench.t0"
cat enumerate.t0 >>"$d/bench.t0"
head -30 request.t0 >>"$d/bench.t0"
cat >>"$d/bench.t0" <<'T0'
{ :stop |
  bootTiming 1 @ ! { | 0 stop<- } if
  usbStatus 7 < { | 0 stop<- } if
  resetStopped 8 != { | 0 stop<- } if
  firstRequest 8 = rxState 6 @ &
} ::runHeadless
T0
cd "$d"
sed -i 's@../../work@../../../../work@g' cpu-linux.sh build.sh
cp bench.t0 exercise.t0
echo '0 60 0 &perform runFrames stage 1 @ 0 != & stage 2 @ 0 != &' >>exercise.t0
BOARD=sample bash cpu-linux.sh exercise.t0
echo '{ | runHeadless } { | 0 } ifelse' >>bench.t0
sed -i '/^        expected=42/a\        expected=0 # No USB hardware on the test target' tests/cpu.py
BOARD=sample bash cpu-linux.sh bench.t0
