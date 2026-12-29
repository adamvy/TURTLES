set -eu
d=out/box-test
mkdir -p "$d"
sed -e 's@out/client-test@out/box-test@' \
    -e '/^cp -r src/a cat audio-box.s >>"$d/audio-client.s"; cp audio-box.t0 tests/box.t0 "$d/"' \
    -e '/^cd "\$d"/i sed -i "/b.ne report_fault/{0,/b.ne report_fault/r tests/box-mock.S\n}" "$d/tests/enter.S"' \
    -e "s/words.audioQuery=/words.audioPages='audio_pages'; words.audioQuery=/" \
    -e 's/audio-client.t0 tests\/client.t0/audio-client.t0 tests\/client.t0 audio-box.t0 box.t0/' tests/client-test.sh >"$d/run.sh"
bash "$d/run.sh"
