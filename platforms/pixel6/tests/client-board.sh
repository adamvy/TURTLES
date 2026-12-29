set -eu
d=$1
sed -i "/^let data =/i words.audioQuery='audio_query';
/^const source = parts/i parts.push(read('audio-client.s'));" "$d/build.mjs"
sed -i -e '/^} ::treeUSB$/r sound-board.t0' \
 -e "s/watchdog_cl0@10060000 9 0 end/watchdog_cl0@10060000 9 'trusty 10 'spi@10D60000 11 0 end/" \
 -e '/^ .*audioNode } if$/a\  d 2 = section 10 >= | { | b d section p live soundBoard } if\n  section 10 >= { | 1 leave<- } if' "$d/handoff.t0"
grep -q 'p live soundBoard' "$d/handoff.t0"
