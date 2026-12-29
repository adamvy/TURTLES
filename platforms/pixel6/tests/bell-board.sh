set -eu
f=$1/handoff.t0
sed -i -e "s/'prevent-fw-load 92 0/'prevent-fw-load 92 'mbox-name 93 '#mbox-cells 94 'mboxes 95 'mbox-channels 96 'mbox-names 97 0/" \
 -e 's/name " aoc@19000000" =\$ name " aoc@94000000" =\$ |/name " aoc@19000000" =$ name " mbox@176a0000" =$ | { | 98 } { | name " aoc@94000000" =$/' \
 -e '/name " mbox@176a0000"/s/ifelse 8 vector :p/ifelse } ifelse 8 vector :p/' \
 -e 's/p len 93 = audioOptions 6/p len 98 = audioOptions 6/' \
 -e '/^} ::soundFlags$/r sound-mailbox.t0' -e 's/b p soundFlags }/b p soundFlags b p readBell }/' "$f"
grep -q 'mbox@176a0000.*98' "$f"
grep -q 'b p readBell' "$f"
