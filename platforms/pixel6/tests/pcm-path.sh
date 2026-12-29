set -euo pipefail
d=out/pcm
mkdir -p "$d"/tests
cp build.* pack.py entry.S *.t0 *.s cpu-linux.sh "$d/"
cp -r src tests "$d/"
cd "$d"
sed -i 's@../../work@../../../../work@g' cpu-linux.sh build.sh
sed -i "s/2003d5')),5)/2003d5')),180)/" tests/cpu.py
sed '/^testIPC testHeader testRing soundOpen/r tests/concert-control.t0
/^testIPC testHeader testRing soundOpen/d' tests/pcm-path.t0 >check.t0
cat >>check.t0 <<'T0'
{ n | n concert n consume } ::concertStream
0 960 0 &concertStream runFrames
failed 0 @ 0 = & testHeader 19 @ 3072000 = & testHeader 20 @ 3072000 = &
testHeader testRing soundRoom 1792 = &
srcCmd 2 1 0 soundSource & srcCmd peerAck &
ctl 19 @ 3 = & ctl 20 @ 3 = & ctl 12 @ 3 = & ctl 13 @ 3 = &
T0
unset T0_ASSET T0_RADIO T0_USB_BOOT T0_PIPE_TEST
T0_GLOW=1 bash cpu-linux.sh sound.t0 tracker.t0 score.t0 graphics.t0 Afterglow.t0 concert.t0 sound-control.t0 check.t0
