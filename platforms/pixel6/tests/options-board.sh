set -eu
d=$1
sed -i -e "s/'aoc-board-cfg 88 0/'aoc-board-cfg 88 'force-vnom 89 'gnss-type 90 'wifi-chip 91 'prevent-fw-load 92 0/" \
 -e 's/| { | 89 }/| name " gsa-ns" =$ | { | 93 }/' \
 -e '/^} ::audioRoutes$/r sound-options.t0' \
 -e '/^  .* soundBoard } if$/a\  d 2 = live \& { | b p soundFlags } if' "$d/handoff.t0"
grep -q "gsa-ns.*93" "$d/handoff.t0"
grep -q "b p soundFlags" "$d/handoff.t0"
