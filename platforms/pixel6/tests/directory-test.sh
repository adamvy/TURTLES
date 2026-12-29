set -eu
d=out/directory-test
mkdir -p "$d/tests"
cp build.* pack.py entry.S prelude.t0 memory.t0 handoff.t0 main.t0 cpu-linux.sh audio-{client,box,directory}.t0 "$d/"
cp -r src "$d/"
cat audio-{client,box,directory}.s >"$d/audio-client.s"
cp tests/{cpu.py,tree.py,screen.py,enter.S,client.t0} "$d/tests/"
sed '/^    cmp x10, #6$/e cat tests/directory-mock.S' tests/box-mock.S >"$d/mock.S"
sed '/^report:$/r tests/client-mock.S' tests/enter.S | sed "0,/b.ne report_fault/{/b.ne report_fault/r $d/mock.S
}" >"$d/tests/enter.S"
sed '/^{ addr | addr audioPages } closeBox/e cat tests/inspect-only.t0 tests/dir-failure.t0 tests/directory.t0' tests/box.t0 >"$d/test.t0"
cd "$d"
sed -i 's@../../work@../../../../work@g' cpu-linux.sh build.sh
sed -i "/^let data =/i words.audioDirectory='audio_directory'; words.audioPages='audio_pages'; words.audioQuery='audio_query';
/^const source = parts/i parts.push(read('audio-client.s'));" build.mjs
bash cpu-linux.sh audio-client.t0 tests/client.t0 audio-box.t0 audio-directory.t0 test.t0
