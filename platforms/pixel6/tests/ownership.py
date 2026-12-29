# The exact live phandle, no-map and size checks in sound-tree.t0 are mandatory.
# Also reject a duplicate or intersecting reserved entry, FDT reservation or initrd.
from pathlib import Path
import sys
d=Path(sys.argv[1])
assert d.parent==Path('out') and d.name.startswith('private-')
p=d/'handoff.t0'
s=p.read_text()
def edit(a,b):
    global s
    assert s.count(a)==1,a
    s=s.replace(a,b)
edit('3 8 vector :pageState','''3 8 vector :pageState
1 4 vector :audioReserve
{ a end | a end 2483027968 2533359616 overlaps } ::intersectsAudio''')
edit('a a n + conflict | { | 0 done<-','a a n + conflict | a a n + intersectsAudio | { | 0 done<-')
edit('a end conflict ! & leave<-','a end conflict ! & a end intersectsAudio ! & leave<-')
edit('      | a a n + conflict {','''      | a a n + intersectsAudio {
        | live name " aoc@94000000" =$ & a 2483027968 = & n 50331648 = &
        b p 85 @ sizeAt 0 = & audioReserve 0 once & ! { | 0 leave<- } if
      } if
      a a n + conflict {''')
p.write_text(s)
