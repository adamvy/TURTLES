set -eu
d=out/audio-directory
mkdir -p "$d"
sed '/^  rx .*\.caps/e cat tests/directory-usb.t0' tests/client-usb.t0 >"$d/console.t0"
grep -q 'readDirectory' "$d/console.t0"
sed -e 's/audio-probe/audio-directory/g' -e '/^cp audio-client.s/d' -e '$d' tests/client-build.sh >"$d/stage.sh"
bash "$d/stage.sh"
cat audio-{client,box,directory}.s >"$d/audio-client.s"
sed -i -e "s@tests/client-usb.t0@audio-box.t0 audio-directory.t0 $d/console.t0@" \
  -e '/^bash tests\/client-board.sh/a bash tests/directory-board.sh "$d"' "$d/build-cpu.sh"
bash "$d/build-cpu.sh"
sed -e 's/concert-v2/audio-directory/g' -e 's/usb-v2-stage/directory-build/g' tests/concert-pack.sh >"$d/package-check.sh"
sed -e 's/concert-v2/audio-directory/g' -e 's/^  for command .*/  for command in .info .caps .dir .result :quit; do/' tests/concert-boot.sh >"$d/launch.sh"
