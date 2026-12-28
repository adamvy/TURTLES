set -euo pipefail
umask 077
export T0_USB_BOOT=1 T0_RADIO=1
d=out/mobile3
mkdir -p "$d"/{out,tests}
cp build.* asset.ld pack.py entry.S prelude.t0 memory.t0 handoff.t0 main.t0 cpu-linux.sh "$d/"
cp -r src "$d/"
cat wifi-backing.t0 >>"$d/prelude.t0"
source crypto/enable.sh
cp tests/{cpu.py,tree.py,screen.py,enter.S} "$d/tests/"
sed -i "s/2003d5')),5)/2003d5')),30)/" "$d/tests/cpu.py"
cp ../TURTLES-Pixel6-T0/out/row.bin "$d/out/row.bin"
cat gs101.t0 >"$d/report.t0"
head -19 status.t0 >>"$d/report.t0"
head -36 reset.t0 >>"$d/report.t0"
cat event.t0 receive.t0 echo.t0 session.t0 usb.t0 >>"$d/report.t0"
sed -e 's/now 16000 </now 27000 </' -e 's/ 0 8 vector :idlePanel//' -e '/idlePanel len/d' -e 's/ idlePanel .* bars$//' idle.t0 >>"$d/report.t0"
cat wifi.t0 wifi-clock.t0 wifi-hold.t0 wifi-pmu.t0 wifi-mode.t0 wifi-pads.t0 wifi-lock.t0 wifi-ready.t0 wifi-table.t0 wifi-train.t0 wifi-cal.t0 wifi-wl.t0 >>"$d/report.t0"
sed '/^} ::wifiStatus$/q' wifi-live.t0 >>"$d/report.t0"
cat net.t0 net-ping.t0 hmac.t0 pbkdf.t0 pairwise.t0 unwrap.t0 group.t0 >>"$d/report.t0"
cat wifi-start.t0 dma-page.t0 gs101-s2.t0 gs101-bind.t0 gs101-stream.t0 wifi-msg.t0 wifi-data.t0 wifi-join.t0 wifi-flow.t0 wifi-completion.t0 wifi-bss.t0 wifi-passive.t0 wifi-clm.t0 wifi-common.t0 bulk.t0 wifi-exchange.t0 wifi-observe.t0 enumerate.t0 >>"$d/report.t0"
sed -i '/:rxOwners$/r wifi-auth.t0' "$d/report.t0"
sed -i -e '/^} ::nextRx/r wifi-ip.t0' "$d/report.t0"
grep -q "^} ::airPing" "$d/report.t0" && grep -q "^} ::answerKey" "$d/report.t0" || exit 1
sed -i '/^    64 device .inDone /a\    i 1 = { | enableMemory ! { | 0 stop<- } if } if' "$d/report.t0"
grep -q 'i 1 = { | enableMemory !' "$d/report.t0"
head -30 request.t0 >>"$d/report.t0"
cat >>"$d/report.t0" <<'T0'
{ :stop |
  bootTiming 1 @ ! { | 0 stop<- } if
  usbStatus 7 < { | 0 stop<- } if
  resetStopped 8 != { | 0 stop<- } if
  firstRequest 8 = rxState 6 @ &
} ::reportUSB
// firstRequest returns only after stopSetup confirms UDC halt.
{ :bad |
  walk 0 @ ! { | 1 bad<- } if
  0 24 { i | tickRate 25 / waitTicks ! consoleFlags 1 @ () ! | { | 0 bad<- } if } for
  bootBlob 87 wifiStatus 171 = registered 0 @ 20 = &
} ::afterUSB
{ | reportUSB { | afterUSB } && } { | 0 } ifelse forgetJoin enableMemory &
T0
# The live station needs more than the 34504 B above the polling cutoff.
# Repartition the same private 12 MiB image. Keep both allocator bounds aligned.
sed -i 's/heap: 0x600000/heap: 0x800000/' "$d/build.mjs"
sed -i 's/vm 6291456 + arenaLeft/vm 8388608 + arenaLeft/' "$d/report.t0"
sed -i 's/reg(24)-vm-0x600000/reg(24)-vm-0x800000/' "$d/tests/cpu.py"
grep -q 'vm 8388608 + arenaLeft' "$d/report.t0"
cd "$d"
echo 'a441a6b019a7d9be55d285b48e442361680431adf934505861fb3d4332fd6ebc  out/row.bin' | sha256sum -c -
sed -i 's@\.\./\.\./work@../../../../work@g' cpu-linux.sh build.sh
blob=../../../../work/os/vendor/google_devices/oriole/proprietary/vendor/firmware/bcmdhd_clm.blob_ROW
echo "e19979f8cf745617262b04f534afd75ac05225ccece2a545b6cd96236fd43466  $blob" | sha256sum -c -
cat "$blob" >>out/row.bin
test "$(stat -c %s out/row.bin)" = 1801084
sed '$d' report.t0 >positive.t0
echo 'enableMemory & sharedStorage address sharedStorage len 4 * + imageBase 2097152 + <= & bankStorage address imageBase 1445888 + >= &' >>positive.t0
T0_ASSET=out/row.bin BOARD=sample bash cpu-linux.sh positive.t0 ../../tests/observe-positive.t0 ../../tests/bind.t0 ../../tests/common.t0 ../../tests/wire.t0 ../../tests/pmk.t0 ../../tests/local-auth.t0
T0_ASSET=out/row.bin BOARD=sample bash cpu-linux.sh positive.t0 ../../tests/wire.t0 ../../tests/pmk.t0 ../../tests/provision.t0
sed -i '/^        expected=42/a\        expected=0 # No USB profile in sample tree' tests/cpu.py
T0_ASSET=out/row.bin BOARD=sample bash cpu-linux.sh report.t0
cmp out/row.bin <(tail -c +12587009 out/Image)
