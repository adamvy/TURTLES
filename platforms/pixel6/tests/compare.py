from pathlib import Path
import re,struct
log=Path('evidence/concert-v2-records.log').read_text()
rows=[tuple(map(int,x)) for x in re.findall(r't0> (\d+)/(\d+)/(\d+)/(\d+)  \[0,',log)]
print('USB reports',len(rows))
audio=video=0
with open('../../work/mode-test/out/concert.raw','rb') as capture:
    for n in range(960):
        raw=capture.read(262416)
        audio=(audio+struct.unpack_from('<I',raw,259200+n*157%800*4)[0])%2**32
        video=(video+struct.unpack_from('<I',raw,n*3791%64800*4)[0])%2**32
        if n%60==59:
            j=n//60
            print(n+1,audio,video,rows[j] if j<len(rows) else None)
            if j<len(rows): assert rows[j][1:3]==(audio,video)
assert len(rows)==16
print('960 paired Pixel and CPU sample checks in 16 cumulative groups PASS')
print('Total render including synth, us',sum(x[0] for x in rows))
