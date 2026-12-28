#!/bin/sh
# One owned Oriole. No flashing or accessory approval automation.
set -eu
cd "$(dirname "$0")"
mode=${1:---console}
name=console
case "$mode" in
    --console|--demo) ;;
    --ip) name=ip-usb ;;
    --rings) name=wifi-rings; mode=--console ;;
    --start) name=wifi-start; mode=--console ;;
    --ca7) name=wifi-ca7; mode=--console ;;
    --vars) name=wifi-vars; mode=--console ;;
    --local) name=wifi-local; mode=--console ;;
    --settled) name=wifi-settled; mode=--console ;;
    --receipt) name=wifi-receipt; mode=--console ;;
    --sliced) name=wifi-sliced; mode=--console ;;
    --whole) name=wifi-whole; mode=--console ;;
    --fast) name=wifi-fast; mode=--console ;;
    --piece) name=wifi-piece; mode=--console ;;
    --block) name=wifi-block; mode=--console ;;
    --halt) name=wifi-halt; mode=--console ;;
    --wake) name=wifi-wake; mode=--console ;;
    --banks) name=wifi-banks; mode=--console ;;
    --desc) name=wifi-desc; mode=--console ;;
    --rom) name=wifi-rom; mode=--console ;;
    --board) name=wifi-board; mode=--console ;;
    --cores) name=wifi-cores; mode=--console ;;
    --span) name=wifi-span; mode=--console ;;
    --chip) name=wifi-chip; mode=--console ;;
    --bars) name=wifi-bars; mode=--console ;;
    --enum) name=wifi-enum; mode=--console ;;
    --lane) name=wifi-lane; mode=--console ;;
    --train) name=wifi-train; mode=--console ;;
    --wl) name=wifi-wl; mode=--console ;;
    --rc) name=wifi-rc; mode=--console ;;
    --cal) name=wifi-cal; mode=--console ;;
    --pma) name=wifi-pma; mode=--console ;;
    --power) name=wifi-power; mode=--console ;;
    --active) name=wifi-active; mode=--console ;;
    --pads) name=wifi-pads; mode=--console ;;
    --parents) name=wifi-parents; mode=--console ;;
    --clocks) name=wifi-hub; mode=--console ;;
    --wifi) name=wifi-live; mode=--console ;;
    *) echo 'Use --console, --demo, --wifi, --rings, --start, --ca7, --vars, --local, --settled, --receipt, --sliced, --whole, --fast, --piece, --block, --halt, --wake, --banks, --desc, --rom, --board, --cores, --span, --chip, --bars, --enum, --lane, --train, --wl, --rc, --cal, --pma, --power, --active, --pads, --parents, --clocks or --ip' >&2; exit 2;;
esac
P="$HOME/Library/Android/sdk/platform-tools"
serial=${TURTLES_PIXEL_SERIAL:?Set the dedicated development phone serial}
case "$serial" in *[!A-Z0-9]*) echo 'Invalid development phone serial' >&2; exit 2;; esac
test -z "${PYTHONOPTIMIZE:-}"
slot=_b
if test "$(uname)" = Linux; then
    P=../../platform-tools
    if test "$name" != wifi-pads && test "$name" != wifi-active && test "$name" != wifi-power && test "$name" != wifi-pma && test "$name" != wifi-cal && test "$name" != wifi-rc && test "$name" != wifi-wl && test "$name" != wifi-train && test "$name" != wifi-lane && test "$name" != wifi-enum && test "$name" != wifi-bars && test "$name" != wifi-chip && test "$name" != wifi-span && test "$name" != wifi-cores && test "$name" != wifi-board && test "$name" != wifi-rom && test "$name" != wifi-desc && test "$name" != wifi-banks && test "$name" != wifi-wake && test "$name" != wifi-halt && test "$name" != wifi-block && test "$name" != wifi-piece && test "$name" != wifi-fast && test "$name" != wifi-whole && test "$name" != wifi-sliced && test "$name" != wifi-receipt && test "$name" != wifi-settled && test "$name" != wifi-local && test "$name" != wifi-vars && test "$name" != wifi-ca7 && test "$name" != wifi-start && test "$name" != wifi-rings; then slot=_a; fi
    python3 -c 'import ctypes,giraffe; ctypes.CDLL("libusb-1.0.so.0"); assert not list(giraffe.registry())'
else
    test -r /opt/homebrew/lib/libusb-1.0.dylib
fi
python3 preflight.py "$name" --image-only
if test "$("$P/adb" -s "$serial" get-state 2>/dev/null || true)" = device; then
    test "$("$P/adb" -s "$serial" shell getprop ro.product.device)" = oriole
    test "$("$P/adb" -s "$serial" shell getprop ro.boot.slot_suffix)" = "$slot"
    "$P/adb" -s "$serial" reboot bootloader
    sleep 8
fi
if ! python3 preflight.py "$name"; then
    if "$P/fastboot" devices | grep -q "^$serial[[:space:]]"; then "$P/fastboot" -s "$serial" reboot; fi
    exit 1
fi
"$P/fastboot" -s "$serial" boot "out/$name.img"
exec python3 -u link.py "$mode"
