set -eu
d=out/client-test
mkdir -p "$d"/tests
cp build.* pack.py entry.S prelude.t0 memory.t0 handoff.t0 main.t0 cpu-linux.sh audio-client.* "$d/"
cp -r src "$d/"
cp tests/{cpu.py,tree.py,screen.py,enter.S,client.t0} "$d/tests/"
sed -i '/^report:$/r tests/client-mock.S' "$d/tests/enter.S"
cd "$d"
sed -i 's@../../work@../../../../work@g' cpu-linux.sh build.sh
sed -i "/^let data =/i words.audioQuery='audio_query';
/^const source = parts/i parts.push(read('audio-client.s'));" build.mjs
bash cpu-linux.sh audio-client.t0 tests/client.t0
