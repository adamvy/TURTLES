set -eu
unset T0_ASSET
for mode in interpreted compiled; do
  flags=()
  if [ "$mode" = compiled ]; then flags=(tests/dma-native.t0); fi
  bash cpu-linux.sh wifi-msg.t0 dma-page.t0 wifi-version.t0 "${flags[@]}" tests/dma.t0 tests/version.t0
done
