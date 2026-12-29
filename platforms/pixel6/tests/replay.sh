# Use the verified RAM image and recovery script. Only the result log is new.
set -euC
umask 077
d=out/private-prismcache
test "$(df --output=avail -B1 . |tail -1)" -gt 53955526656
sha256sum -c --quiet evidence/private-prismcache.sha256
echo "7612ae89d7b7e6f2f611ebe533ba9cb4f4057c2a5b9e84b668838e9c4ef0a038  $d/ram-preflight.py" |sha256sum -c -
echo "a6e671f86fbba2574563fe8051cda1974f30499995ac7d350e46c9588f408df3  $d/out/ram.img" |sha256sum -c -
case "$1" in
    --check) bash -n "$d/launch.sh"; exit ;;
    --listen) log=evidence/listen-$(date -u +%Y%m%d-%H%M%S) ;;
    --meter) log=evidence/private-prismair ;;
    *) exit 2 ;;
esac
for f in "$log"-*; do test ! -e "$f" && test ! -L "$f" || exit 3; done
sed "s@evidence/private-prismcache-records.log@$log-records.log@g" "$d/launch.sh" >"$log-run.sh"
sed "s@$log-records.log@evidence/private-prismcache-records.log@g" "$log-run.sh" |cmp "$d/launch.sh" -
echo "Evidence $log. Watch the display in roughly 65 seconds. The four scenes change at 2.75, 6.75, 10.75 and 14.75 seconds."
if test "$1" = --meter; then
    python3 -B tests/observe-song.py "$log" >"$log-camera.log" 2>&1 & meter=$!
fi
rc=0
bash "$log-run.sh" >"$log-boot.log" 2>&1 || rc=$?
if test "$1" = --meter; then wait "$meter" || rc=4; tail -9 "$log-camera.log"; fi
tail -3 "$log-boot.log"
test "$rc" = 0 || exit "$rc"
test "$(grep -c 'Stock A5 verified' "$log-boot.log")" = 2
grep -F '[12] t0> 2/960/3575033610/' "$log-records.log" |grep -F '/0  [0,'
grep -F '[8] t0> 1/1/960/768000/' "$log-records.log"
grep -F '/3097984/1408/3097984/0' "$log-records.log"
