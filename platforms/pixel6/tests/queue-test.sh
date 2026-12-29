set -eu
d=out/queue-test
mkdir -p "$d"
sed -e '/^dir_next:$/r tests/queue-mock.S' -e '/^    mov w0, #88$/r tests/queue-table.S' \
 -e 's/^    cmp x3, #88/    cmp x3, #128/' tests/directory-mock.S >"$d/firmware.S"
sed -e 's@out/directory-test@out/queue-test@' \
 -e 's@tests/directory-mock.S@out/queue-test/firmware.S@' \
 -e 's@tests/inspect-only.t0 tests/dir-failure.t0 tests/directory.t0@tests/queue.t0@' \
 -e '/^cp build/s/ audio-{client/ audio-queues.t0 audio-{client/' \
 -e 's@audio-directory.t0 test.t0@audio-directory.t0 audio-queues.t0 test.t0@' tests/directory-test.sh > "$d/test.sh"
bash "$d/test.sh"
