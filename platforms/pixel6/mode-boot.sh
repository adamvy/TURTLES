#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
P=../../platform-tools
serial=${TURTLES_PIXEL_SERIAL:?Set the dedicated development phone serial}
case "$serial" in *[!A-Z0-9]*) echo 'Invalid development phone serial' >&2; exit 2;; esac
name=wifi-mode
test -z "${PYTHONOPTIMIZE:-}"
python3 preflight.py "$name" --image-only
test "$(cat /sys/class/video4linux/video0/name)" = 'Insta360 Link 2C Pro: Insta360 '
test "$(readlink -f "${TURTLES_CAMERA:?Select the dedicated phone camera}")" = /dev/video0
test -r /dev/video0
"$P/adb" -s "$serial" reboot bootloader
for i in {1..25}; do
  if "$P/fastboot" devices | grep -q "^$serial[[:space:]]\+fastboot"; then break; fi
  sleep 1
done
if ! python3 preflight.py "$name"; then
  if "$P/fastboot" devices | grep -q "^$serial[[:space:]]\+fastboot"; then "$P/fastboot" -s "$serial" reboot; fi
  exit 1
fi
ffmpeg -nostdin -loglevel error -f v4l2 -input_format mjpeg -video_size 1920x1080 -i /dev/video0 -t 40 -vf 'crop=750:460:585:406,fps=2' evidence/mode-%03d.png &
cam=$!
sleep 2
if ! kill -0 "$cam"; then "$P/fastboot" -s "$serial" reboot; exit 2; fi
date -u
time timeout 45 "$P/fastboot" -s "$serial" boot "out/$name.img"
wait "$cam"
