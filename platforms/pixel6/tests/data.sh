set -eu
unset T0_ASSET
d=out/data-lab
mkdir -p "$d"/tests
cp build.* pack.py entry.S prelude.t0 memory.t0 handoff.t0 main.t0 cpu-linux.sh net.t0 wifi-msg.t0 dma-page.t0 wifi-{join,data,flow}.t0 "$d/"
cp -r src "$d/"
cp tests/{cpu.py,tree.py,screen.py,enter.S,data*.t0} "$d/tests/"
sed -n '1,/^} ::shadowMap/p' tests/dma.t0 >"$d/tests/shadow.t0"
cd "$d"
sed -i 's@\.\./\.\./work@../../../../work@g' cpu-linux.sh build.sh
for mode in interpreted compiled; do
  flags=()
  if [ "$mode" = compiled ]; then flags=(tests/data-native.t0); fi
  bash cpu-linux.sh net.t0 wifi-msg.t0 dma-page.t0 wifi-join.t0 wifi-data.t0 wifi-flow.t0 tests/shadow.t0 "${flags[@]}" tests/data.t0
done
