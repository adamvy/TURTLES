#!/bin/bash
set -eo pipefail
cd "$(dirname "$0")/.."
extra=(); label=rings-empty
if [[ -n ${T0_ASSET:-} ]]; then extra=(tests/asset.t0); label=rings; fi
for mode in interp compiled phy;  do
  flags=()
  if test "$mode" = compiled; then flags=(tests/train-native.t0); fi
  if test "$mode" = phy; then flags=(tests/cal-native.t0 tests/wl-native.t0); fi
  BOARD=/work/pincheck/pins-top33511424.dtb-0.dtb bash cpu-linux.sh gs101.t0 screen.t0 status.t0 reset.t0 event.t0 receive.t0 echo.t0 session.t0 usb.t0 terminal.t0 idle.t0 console.t0 wifi.t0 wifi-clock.t0 wifi-hold.t0 wifi-pmu.t0 wifi-mode.t0 wifi-pads.t0 wifi-lock.t0 wifi-ready.t0 wifi-table.t0 wifi-train.t0 wifi-cal.t0 wifi-wl.t0 wifi-live.t0 tests/pads-line.t0 tests/power.t0 tests/pma.t0 "${flags[@]}" tests/cal.t0 tests/cal-cycle.t0 tests/cal-held.t0 tests/root.t0 tests/wl.t0 tests/train.t0 "${extra[@]}" |tee "evidence/$label-$mode.log"
done
sed 's/level wifiPhyPower/level 390479556 1 4 mockRequest/' wifi-live.t0 >out/test-live.t0
BOARD=/work/pincheck/pins-top33511424.dtb-0.dtb bash cpu-linux.sh gs101.t0 screen.t0 status.t0 reset.t0 event.t0 receive.t0 echo.t0 session.t0 usb.t0 terminal.t0 idle.t0 console.t0 wifi.t0 wifi-clock.t0 wifi-hold.t0 wifi-pmu.t0 wifi-mode.t0 wifi-pads.t0 wifi-lock.t0 wifi-ready.t0 wifi-table.t0 wifi-train.t0 wifi-cal.t0 wifi-wl.t0 tests/train-power.t0 out/test-live.t0 tests/pads-line.t0 tests/power.t0 tests/pma.t0 tests/cal.t0 tests/cal-cycle.t0 tests/cal-held.t0 tests/root.t0 tests/wl.t0 tests/train.t0 tests/train-line.t0 "${extra[@]}" |tee evidence/$label-line.log
