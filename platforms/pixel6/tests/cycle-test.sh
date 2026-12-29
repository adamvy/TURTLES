set -eu
d=out/cycle-test
mkdir -p "$d"
sed '/^{ k | k stateCall }/,$d' tests/state.t0 >"$d/peer.t0"
cat tests/cycle.t0 >>"$d/peer.t0"
sed -e 's@out/state-test@out/cycle-test@g' -e 's@tests/state.t0@out/cycle-test/peer.t0@' \
 -e 's/audio-state.t0 /audio-state.t0 sound-auth.t0 sound-cycle.t0 /g' tests/state-test.sh >"$d/run.sh"
bash "$d/run.sh"
