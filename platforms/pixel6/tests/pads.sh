#!/bin/bash
set -eo pipefail
cd "$(dirname "$0")/.."
base=/work/pincheck
python3 tests/stock-pins.py
common=(gs101.t0 wifi.t0 wifi-clock.t0 wifi-hold.t0 wifi-pads.t0)
for tree in top33511424.dtb top33779330.dtb; do
  for i in {0..5}; do
    v="pins-$tree-$i.dtb"
    podman exec -w "$base" oriole-june fdtoverlay -i "$tree" -o "$v" "a$i.dtbo"
    echo "$v"
    BOARD="$base/$v" bash cpu-linux.sh "${common[@]}" tests/pads.t0
  done
done
for bad in swapped short pull; do
  podman exec -w "$base" oriole-june cp pins-top33511424.dtb-0.dtb bad.dtb
  case "$bad" in
    swapped) args=(/pcie@14520000 pinctrl-0 88 87 770 771 772);;
    short) args=(/pcie@14520000 pinctrl-0 87 88);;
    pull) args=(/pinctrl@14440000/pcie1_clkreq samsung,pin-pud 0);;
  esac
  podman exec -w "$base" oriole-june fdtput -t i bad.dtb "${args[@]}"
  echo "$bad"
  BOARD="$base/bad.dtb" bash cpu-linux.sh "${common[@]}" tests/pads-invalid.t0
done
