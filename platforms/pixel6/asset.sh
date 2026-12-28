set -eu
T0_ASSET=../../work/os/vendor/google_devices/oriole/proprietary/vendor/firmware/fw_bcmdhd.bin
echo "012bed0f9e63f79329c0a4e8e33e64ce018083ca3626b9c0f17061c208b61230  $T0_ASSET" | sha256sum -c -
cal=$(dirname "$T0_ASSET")/bcmdhd.cal_ROW
echo "e61a7b10d47eaa888738b1f8a41599459a68aab434d927e3be67694e88395867  $cal" | sha256sum -c -
mkdir -p out
T0_ASSET="$cal" BOARD=/work/pincheck/pins-top33511424.dtb-0.dtb bash cpu-linux.sh pack-row.t0 tests/row.t0
echo "71c40f3e9ae1c1b6b387da7cd41290d161573d64fe06118b439865fcd256a34a  ../../work/mode-test/out/row.pack" | sha256sum -c -
{ cat "$T0_ASSET"; printf "\000"; cat ../../work/mode-test/out/row.pack; } >out/row.bin
T0_ASSET=out/row.bin
export T0_ASSET
"$@"
