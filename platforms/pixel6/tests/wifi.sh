set -eu
d=out/profile.dtb
cp out/large.dtb "$d"
r=/pcie@14520000
cell() { fdtput -t x "$d" "$r" "$@"; }
cell num-lanes 1
cell max-link-speed 2
cell pcie-clk-num 0
cell phy-clk-num 0
cell s2mpu 59
cell pcie,wlan-gpio 78 2 1
cell vreg1-supply 71
cell vreg2-supply 72
fdtput -t s "$d" "$r" status okay
fdtput -t s "$d" "$r" use-phy-isol-en true
fdtput -c "$d" "$r/wlan"
fdtput -t s "$d" "$r/wlan" compatible android,bcmdhd_wlan
fdtput -t x "$d" "$r/wlan" ch-num 1
fdtput -t x "$d" "$r/wlan" wl_reg_on 78 2 1
BOARD="$d" SCREEN=paint sh build.sh screen.t0 gs101.t0 wifi.t0 wifi-clock.t0 tests/wifi.t0
cell ranges 82000000 0 60000000 0 60000000 0
BOARD="$d" SCREEN=paint sh build.sh screen.t0 gs101.t0 wifi.t0 wifi-clock.t0 tests/wifi-short.t0
