# Run from the project root. Keep historical evidence even on a failed build.
set -euC
umask 077
case "${1-}" in
    prismcache|prismorbit|prismfit|prismav|rxmute|hardmute|meter|whole|travel|standby|zeroctrl) ;;
    *) echo "unknown speaker phase" >&2; exit 2 ;;
esac
stem=private-$1
for path in out/"$stem" evidence/"$stem"{-*.log,.sha256}; do
    if test -e "$path" || test -L "$path"; then
        echo "existing phase, refusing to overwrite $path" >&2
        exit 3
    fi
done
python3 -u tests/join.py "$1" >"evidence/$stem-build.log" 2>&1
tail -3 "evidence/$stem-build.log"
