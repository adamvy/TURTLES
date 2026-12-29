set -eu
d=out/audio-queue
mkdir -p "$d"
sed -e 's@out/audio-directory@out/audio-queue@g' -e 's@/audio-directory/g@/audio-queue/g@g' \
    -e 's@tests/directory-usb@tests/queue-usb@' -e 's@readDirectory@ipcSession@' \
    -e 's@audio-directory.t0 @audio-directory.t0 audio-queues.t0 @' \
    -e 's/directory-build/queue-build/g' -e 's/\.caps \.dir /.caps .ipc /' tests/directory-build.sh >"$d/queue.sh"
bash "$d/queue.sh"
grep -q 'for command in .info .caps .ipc .result :quit' "$d/launch.sh"
grep -q 'audio-queue' "$d/package-check.sh"
