set -eu
dir=out/usb-ram
test "$(grep -c 'code bytes 2116' evidence/usb-ram-cpu.log)" = 2
test "$(grep -c 'native trace PASS' evidence/usb-ram-cpu.log)" = 2
cmp "$dir"/out/boot.img ../../work/mode-test/out/boot.img
sed -e 's@../../work/os@../../../../work/os@' -e "s/^name=sys.argv.*/name='ram'/" package.py > "$dir"/package.py
(cd "$dir"; python3 package.py)
cp "$dir"/out/boot.img "$dir"/out/ram.compact
digest=$(sha256sum "$dir"/out/ram.img | cut -d' ' -f1)
sed -e "s/'wifi-rings',/'ram','wifi-rings',/g" -e "s/^expected={/expected={'ram':'$digest',/" -e "s/^img=Path.*/img=Path('out\/usb-ram\/out\/ram.img').read_bytes()/" -e "s/^compact=Path.*/compact=Path('out\/usb-ram\/out\/ram.compact')/" -e "s/^assert name in expected/assert name=='ram' and name in expected/" preflight.py > "$dir"/ram-preflight.py
PYTHONPATH=. python3 "$dir"/ram-preflight.py ram --image-only
