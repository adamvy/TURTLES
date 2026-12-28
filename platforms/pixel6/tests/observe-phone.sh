set -euo pipefail
umask 077
export PYTHONPATH=.
P=../../platform-tools
serial=${TURTLES_PIXEL_SERIAL:?Set the dedicated development phone serial}
case "$serial" in *[!A-Z0-9]*) echo 'Invalid development phone serial' >&2; exit 2;; esac
d=out/mobile3
tag=mobile3-$(date -u +%Y%m%dT%H%M%S)
log=evidence/$tag-phone.log
test ! -e "$log"
ulimit -c 0
python3 giraffe.py --august | grep -E "^Stock |^ro.boot.slot_suffix"
python3 -B -c "import station_target as s,station_probe; s.current_peer(); station_probe.interface()"
cmp ../../72-turtles-t0.rules /etc/udev/rules.d/72-turtles-t0.rules
python3 -c 'import ctypes,giraffe; ctypes.CDLL("libusb-1.0.so.0"); assert not list(giraffe.registry())'
python3 "$d/check.py" observe --image-only
"$P/adb" -s "$serial" reboot bootloader
sleep 8
if ! python3 "$d/check.py" observe; then
    if "$P/fastboot" devices | grep -q "^$serial[[:space:]]"; then "$P/fastboot" -s "$serial" reboot; fi
    exit 1
fi
date -u
"$P/fastboot" -s "$serial" boot "$d/out/observe.img"
rc=0
echo "Booting. Keep the cable connected until the safe-to-unplug message."
python3 -Bu link.py --walk 2>&1 | tee "$log" || rc=$?
date -u
echo "Reconnect the Pixel for the recovery check."
timeout 180 "$P/adb" -s "$serial" wait-for-device
for i in {1..65}; do
    if [ "$("$P/adb" -s "$serial" shell getprop sys.boot_completed)" = 1 ]; then break; fi
    sleep 2
done
python3 giraffe.py --august | tee evidence/$tag-recovery.log
date -u
exit "$rc"
