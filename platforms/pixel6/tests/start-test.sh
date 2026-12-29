set -eu
d=out/start-test
mkdir -p "$d"
sed '/^{ k | k stateCall }/,$d' tests/state.t0 >"$d/peer.t0"
sed '/^testIPC testHeader testRing soundOpen/,$d' tests/pcm-path.t0 >>"$d/peer.t0"
sed '/^testIPC testHeader testRing ctl/,$d' tests/concert-control.t0 >>"$d/peer.t0"
cat tests/start.t0 >>"$d/peer.t0"
sed -e 's@out/state-test@out/start-test@g' -e 's@tests/state.t0@out/start-test/peer.t0@' \
 -e 's/audio-state.t0 /audio-state.t0 sound.t0 sound-control.t0 sound-auth.t0 sound-cycle.t0 sound-start.t0 /g' tests/state-test.sh >"$d/run.sh"
bash "$d/run.sh"
