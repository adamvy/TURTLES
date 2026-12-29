set -eu
d=out/audio-options
mkdir -p "$d"
sed '/^  rx .*\.caps/e cat tests/options-usb.t0' tests/client-usb.t0 >"$d/console.t0"
sed -e 's/audio-probe/audio-options/g' -e '$d' tests/client-build.sh >"$d/stage.sh"
bash "$d/stage.sh"
sed -i -e "s@tests/client-usb.t0@sound-chip.t0 $d/console.t0@" \
 -e '/^bash tests\/client-board.sh/a bash tests/options-board.sh "$d"' \
 -e "/^echo 'clientReady/s/ >>exercise.t0/ >>exercise.t0\necho 'readSoundRevision ! \& 0 0 soundRevision ! \& 159666193 131072 soundRevision \& audioOptions 8 @ 17 = \& audioOptions 9 @ 18 = \&' >>exercise.t0/" "$d/build-cpu.sh"
bash "$d/build-cpu.sh"
sed -e 's/concert-v2/audio-options/g' -e 's/usb-v2-stage/options-build/g' tests/concert-pack.sh >"$d/package-check.sh"
sed -e 's/concert-v2/audio-options/g' -e 's/^  for command .*/  for command in .info .opts .rev :quit; do/' tests/concert-boot.sh >"$d/launch.sh"
