set -eu
umask 077
d=out/mobile3
test "$(grep -c 'native trace PASS' evidence/mobile3-cpu.log)" = 6
cmp "$d/out/boot.img" ../../work/mode-test/out/boot.img
sed -e 's@../../work/os@../../../../work/os@' -e "s/^name=sys.argv.*/name='observe'/" package.py > "$d/package.py"
(cd "$d"; python3 package.py)
cp "$d/out/boot.img" "$d/out/observe.compact"
hash=$(sha256sum "$d/out/observe.img"|cut -d' ' -f1)
sed -e "s/'wifi-rings',/'observe','wifi-rings',/g" -e "s/^expected={/expected={'observe':'$hash',/" -e "s/^img=Path.*/img=Path('out\/mobile3\/out\/observe.img').read_bytes()/" -e "s/^compact=Path.*/compact=Path('out\/mobile3\/out\/observe.compact')/" -e "s/^assert name in expected/assert name=='observe' and name in expected/" preflight.py >"$d/check.py"
