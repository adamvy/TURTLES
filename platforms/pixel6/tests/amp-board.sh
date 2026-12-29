set -eu
d=$1
sed -i -e '/^} ::audioRoutes$/r amp-tree.t0' \
 -e "s/aoc-board-cfg 88 0/aoc-board-cfg 88 'cs-gpios 89 'num-cs 90 'samsung,spi-fifosize 93 'dma-mode 95 'spi-max-frequency 96 'reset-gpios 97 'VA-supply 98 'cirrus,right-channel-amp 99 'cirrus,boost-ind-nanohenry 101 'cirrus,boost-cap-microfarad 102 'cirrus,boost-peak-milliamp 103 'cirrus,asp-sdout-hiz 104 0/" \
 -e "s/'spi@10D60000 11 0 end/'spi@10D60000 11 'pinctrl@10C40000 12 0 end/" \
 -e '/^ .*audioNode } if$/a\  live section 8 = section 11 >= | \& { | b d section name p ampNode } if' \
 -e 's/section 9 = { | 72 }/section 11 = { | 105 } { | section 9 = { | 72 }/' \
 -e 's/ifelse 8 vector :p$/ifelse } ifelse 8 vector :p/' \
 -e 's/| i top = d 0 =/| flags 6 @ ampDT 12 :@ flags 7 @ ampDT 13 :@ i top = d 0 =/' "$d/handoff.t0"
grep -q 'name p ampNode } if' "$d/handoff.t0"
