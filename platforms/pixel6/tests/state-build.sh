set -eu
d=out/audio-state
mkdir -p "$d"
sed -e 's@out/audio-directory@out/audio-state@g' -e 's@/audio-directory/g@/audio-state/g@g' \
    -e 's@tests/directory-usb@tests/state-usb@' -e 's@readDirectory@ipcExchange@' \
    -e 's@audio-directory.t0 @audio-directory.t0 audio-queues.t0 audio-state.t0 @' \
    -e 's/directory-build/state-build/g' -e 's/\.caps \.dir /.caps .state .aoc /' tests/directory-build.sh >"$d/queue.sh"
bash "$d/queue.sh"
grep -q 'for command in .info .caps .state .aoc .result :quit' "$d/launch.sh"
grep -q 'audio-state' "$d/package-check.sh"
