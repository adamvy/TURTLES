set -euo pipefail
unset T0_ASSET
d=out/usb-ram
mkdir -p "$d"/tests
cp build.* pack.py entry.S prelude.t0 memory.t0 handoff.t0 main.t0 cpu-linux.sh "$d/"
cp -r src "$d/"
cp tests/{cpu.py,tree.py,screen.py,enter.S} "$d/tests/"
cat tests/usb-ram.t0 gs101.t0 >"$d/bench.t0"
sed -n '1,19p' status.t0 >>"$d/bench.t0"
sed -n '1,36p' reset.t0 >>"$d/bench.t0"
cat event.t0 receive.t0 echo.t0 session.t0 usb.t0 >>"$d/bench.t0"
sed -e 's/ 0 8 vector :idlePanel//' -e '/idlePanel len/d' -e 's/ idlePanel .* bars$//' idle.t0 >>"$d/bench.t0"
cat tests/usb-report.t0 bulk.t0 enumerate.t0 >>"$d/bench.t0"
head -30 request.t0 >>"$d/bench.t0"
cat >>"$d/bench.t0" <<'T0'
{ :stop |
  1 samples 20 :@
  handoff ! { | 0 stop<- } if
  usbStatus 7 < { | 0 stop<- } if
  resetStopped 8 != { | 0 stop<- } if
  firstRequest 8 = rxState 6 @ &
} ::runHeadless
{ | runHeadless } { | 0 } ifelse
T0
cd "$d"
sed -i 's@\.\./\.\./work@../../../../work@g' cpu-linux.sh build.sh
sed -i '/^        expected=42/r ../../tests/usb-ram.py' tests/cpu.py
BOARD=sample bash cpu-linux.sh bench.t0
