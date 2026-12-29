set -eu
P=../../platform-tools
serial=${TURTLES_PIXEL_SERIAL:?Set the dedicated development phone serial}
case "$serial" in *[!A-Z0-9]*) echo 'Invalid development phone serial' >&2; exit 2;; esac
dir=out/concert-v2
export PYTHONPATH=.
test ! -e evidence/concert-v2-records.log
cmp ../../72-turtles-t0.rules /etc/udev/rules.d/72-turtles-t0.rules
python3 -c 'import ctypes,giraffe; ctypes.CDLL("libusb-1.0.so.0"); assert not list(giraffe.registry())'
python3 "$dir"/ram-preflight.py ram --image-only
"$P/adb" -s "$serial" reboot bootloader
sleep 8
if ! python3 "$dir"/ram-preflight.py ram; then
    if "$P/fastboot" devices | grep -q "^$serial[[:space:]]"; then "$P/fastboot" -s "$serial" reboot; fi
    exit 1
fi
date -u
"$P/fastboot" -s "$serial" boot "$dir"/out/ram.img
set -o pipefail
log=evidence/concert-v2-records.log
rc=0
{
  for i in {1..215}; do grep -qF '[18] t0>' "$log" 2>/dev/null && break; sleep .5; done
  grep -qF '[18] t0>' "$log" || exit 1
  for command in .info $(printf ".play %.0s" {1..16}) :quit; do
    echo "$command" >&2
    echo "$command"
    sleep .08
  done
} | python3 -u link.py --console 2>&1 | tee "$log" || rc=$?
date -u
timeout 140 "$P/adb" -s "$serial" wait-for-device
for i in {1..65}; do
    if [ "$("$P/adb" -s "$serial" shell getprop sys.boot_completed)" = 1 ]; then break; fi
    sleep 2
done
python3 giraffe.py --august
date -u
exit "$rc"
