# CPU and RAM-image validation only. No USB or device access.
set -eu
umask 077
unset T0_ASSET T0_RADIO T0_GLOW T0_PIPE_TEST T0_USB_BOOT BOARD SCREEN PACK_ONLY
d=$(mktemp -d /tmp/t0-console.XXXXXXXX)
echo "$d"
export PATH="$PWD/../../work/kernel/prebuilts/clang/host/linux-x86/clang-r487747c/bin:$PATH"
mkdir "$d/tests"
cp build.* pack.py entry.S prelude.t0 memory.t0 handoff.t0 main.t0 "$d/"
cp -r src "$d/"
cp tests/{cpu.py,tree.py,screen.py,enter.S} "$d/tests/"
cat screen.t0 terminal.t0 gs101.t0 >"$d/lab.t0"
sed '$d' status.t0 >>"$d/lab.t0"
sed '$d' reset.t0 >>"$d/lab.t0"
cat event.t0 receive.t0 echo.t0 session.t0 usb.t0 idle.t0 >>"$d/lab.t0"
# Sample between turns. The report travels through the ordinary record path.
sed -e '/^8 8 vector :linePlan/r tests/managed-report.t0' \
    -e '/^  rx 12 n bytes\$ " .free"/i\  rx 12 n bytes$ " .gc" =$ { | tx reportGC done<- } if' \
    -e '/^      run runTurn/i\      sessionHeap .active dup gcStats 0 :@ spaceUsed 8 * gcStats 1 :@' \
    -e 's/ publish if result/ publish if sessionHeap .active gcStats 0 @ != gcStats 2 @ + gcStats 2 :@ result/' \
    console.t0 >>"$d/lab.t0"
cat bulk.t0 enumerate.t0 >>"$d/lab.t0"
sed '$d' request.t0 >>"$d/lab.t0"
cat tests/console.t0 tests/gc-console.t0 tests/managed-meter.t0 >"$d/meter.t0"
(cd "$d"; BOARD=sample SCREEN=paint sh build.sh lab.t0 meter.t0)
echo '{ | showUSB { | showReset } && { | showRequest } && } { | 0 } ifelse' >>"$d/lab.t0"
# With an empty FDT the exact candidate must stop at handoff.
sed -i 's/^        expected=42$/        expected=0/' "$d/tests/cpu.py"
(cd "$d"; sh build.sh lab.t0; cmp out/Image out/candidate; sha256sum out/boot.img)
