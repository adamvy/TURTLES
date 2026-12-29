set -euo pipefail
umask 077
unset T0_RADIO T0_USB_BOOT T0_PIPE_TEST
test "$(df --output=avail -B1 .|tail -1)" -gt 55834574848
export T0_ASSET="$PWD/../../work/os/vendor/google_devices/oriole/proprietary/vendor/firmware/aoc.bin"
python3 tests/audio-abi.py
echo "7366658ca1984ff6ff5de7917e88ec9fb83f3f5b0510ec1d985d3c1088d93d89  $T0_ASSET" | sha256sum -c -
d=out/private-aoc
mkdir -p "$d"/tests
cp build.* pack.py asset.ld entry.S *.t0 *.s cpu-linux.sh "$d/"
cp -r src tests "$d/"
cd "$d"
# Give the 15,158,976-byte asset a distinct, CPU-only layout. Reserve room
# before the event page and keep the normal tree/overlap checks intact.
sed -i 's/0x1000000/0x2000000/' asset.ld
sed -i 's/imageBase 16777216 + :pageBase/imageBase 33554432 + :pageBase/;s/imageBytes 16777216 >/imageBytes 33554432 >/' handoff.t0
sed -i 's/len(image)<=0x1000000/len(image)<=0x2000000/' tests/cpu.py
sed -i 's@../../work@../../../../work@g;s@mode-test@afterglow-private@g' cpu-linux.sh build.sh
T0_GLOW=1 BOARD=sample bash cpu-linux.sh sound.t0 sound-boot.t0 tracker.t0 score.t0 graphics.t0 Afterglow.t0 concert.t0 tests/sound-boot.t0
cmp "$T0_ASSET" <(tail -c +12587009 out/Image)
stat -c "%n %s" out/Image out/boot.img
