set -eu
d=out/audio-box
mkdir -p "$d"
sed -e '/^  rx .*\.caps/e cat tests/box-usb.t0' tests/client-usb.t0 >"$d/console.t0"
grep -q 'openBox' "$d/console.t0"
sed -e 's/audio-probe/audio-box/g' -e 's@^cp audio-client.s .*@cat audio-client.s audio-box.s >"$d/audio-client.s"@' \
    -e 's@audio-client.t0 tests/client-usb.t0@audio-client.t0 audio-box.t0 out/audio-box/console.t0@' \
    -e '/^bash .*build-cpu/i sed -i "/^bash tests\\/client-board.sh/a bash tests/box-board.sh" "$d/build-cpu.sh"' tests/client-build.sh >"$d/build.sh.stage"
bash "$d/build.sh.stage"
sed -e 's/concert-v2/audio-box/g' -e 's/usb-v2-stage/box-build/g' tests/concert-pack.sh >"$d/package-check.sh"
sed -e 's/concert-v2/audio-box/g' -e 's/^  for command .*/  for command in .info .caps .box :quit; do/' tests/concert-boot.sh >"$d/launch.sh"
