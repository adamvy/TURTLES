set -euo pipefail
d=out/audio-probe
mkdir -p "$d"
cp audio-client.s "$d/"
sed -e 's@out/concert-v2@out/audio-probe@g' \
 -e 's@tests/concert-usb.t0@audio-client.t0 tests/client-usb.t0@' \
 -e 's/no-map 85 0/no-map 85 \x27aoc-board-id 86 \x27aoc-board-rev 87 \x27aoc-board-cfg 88 0/' \
 -e 's/| 86 }/| 89 }/' \
 -e '/^cd "\$d"$/i bash tests/client-board.sh "$d"' \
 -e "s/0 60 0 .*exercise.t0/clientReady ! \\& client 0 @ 0 = \\&' >>exercise.t0/" tests/concert-usb.sh >"$d/build-cpu.sh"
bash "$d/build-cpu.sh"
