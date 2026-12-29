set -eu
unset T0_ASSET
d=out/backend-lab
mkdir -p "$d"/tests
cp build.* pack.py entry.S prelude.t0 memory.t0 handoff.t0 main.t0 cpu-linux.sh net.t0 net-ping.t0 wifi-msg.t0 wifi-completion.t0 dma-page.t0 gs101-s2.t0 wifi-{join,data,flow,bss,station,control}.t0 "$d/"
cp -r src "$d/"
cat wifi-backing.t0 >>"$d/prelude.t0"
cp tests/{cpu.py,tree.py,screen.py,enter.S,station*.t0,backend*.t0,complete*.t0} "$d/tests/"
sed -n '1,/^} ::shadowMap/p' tests/dma.t0 >"$d/tests/shadow.t0"
sed -n "1,5p;29,37p;/^1024 4 vector :wireOut/p;/^{ stale let /,/^} ::exchangeFixture/p" tests/station.t0 >"$d/tests/shared.t0"
cd "$d"
sed -i 's@\.\./\.\./work@../../../../work@g' cpu-linux.sh build.sh
for mode in interpreted compiled; do
  flags=()
  if [ "$mode" = compiled ]; then flags=(tests/station-native.t0 tests/backend-native.t0); fi
  bash cpu-linux.sh net.t0 net-ping.t0 wifi-msg.t0 dma-page.t0 gs101-s2.t0 wifi-join.t0 wifi-data.t0 wifi-flow.t0 wifi-bss.t0 wifi-station.t0 wifi-control.t0 tests/shadow.t0 "${flags[@]}" tests/shared.t0 tests/backend.t0
done
bash cpu-linux.sh wifi-completion.t0 tests/complete.t0
bash cpu-linux.sh wifi-completion.t0 tests/complete-native.t0 tests/complete.t0
