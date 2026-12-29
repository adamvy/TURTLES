"""Verify the signed AoC lifecycle from physical USB transcripts only."""
from pathlib import Path
from hashlib import sha256
import re,sys
assert __debug__
for phase in sys.argv[1:] or ['paced','start','setup','reply','silence','score','bind']:
    assert re.fullmatch('[a-z0-9-]+',phase)
    def read(kind):
        return Path(f'evidence/private-{phase}-{kind}.log').read_text()
    boot,rec=read('boot'),read('records')
    digest=sha256(Path(f'out/private-{phase}/out/ram.img').read_bytes()).hexdigest()
    assert 'private-'+phase+' '+digest in read('build')
    assert 'current-slot b' in boot and boot.count('Booting')==1
    assert all(s in boot.split('Booting')[1] for s in (
        'Stock A5 verified','ro.boot.slot_suffix=_b','ro.boot.veritymode=enforcing'))
    assert 'USB handshake 2 0' in rec and 't0> bye' in rec and 'Error' not in rec
    rows=[list(map(int,x.split('/'))) for x in re.findall(r't0> ([-/0-9]+)  \[0,',rec)]
    info,caps,*progress,load,channel,close=rows
    assert info[:5]==[2,63,127,131842,65536] and caps==[6,61,5,65536,2214592609,0]
    assert load[0]==9 and load[3:]==[2147483738,0,0,1,0]
    n=6 if phase=='paced' else 8
    assert channel==[7,0,-15,n,n,0,0,0] and close==[0,128,0,1,24,0,0,0]
    if phase=='paced': assert progress==[load]
    else:
        assert progress[0][:2]==[9,2] and progress[0][3:]==[2,69,1,0,0]
        assert progress[1][:5]==[92,4096,0,64,64]
        if phase in ('setup','reply'):
            assert progress[2][:2]==[1,2] and progress[2][3:]==[1,0,1,1]
        if phase=='reply': assert progress[3]==[28,0,4,28,288,0]
        if phase in ('silence','score','bind'):
            assert progress[2][:2]==[1,3] and progress[2][3:]==[1,1,1,1]
            assert progress[3]==[0]*6
        if phase=='silence':
            assert progress[4][:3]==[4,16384,16384] and progress[4][4:]==[16384,0,16384,16384]
        if phase=='score':
            assert progress[4][:2]==[-3,1] and progress[4][4]>=500000
            assert progress[5][:3]==[4,16384,16384] and progress[5][4:]==[29184,12800,29184,0]
        if phase=='bind':
            score,stream=progress[4:]
            assert score[:3]==[2,960,3575033610] and score[5]==0 and score[3]<progress[1][-1]
            assert 15900000<=score[4]<=16100000 and stream[:3]==[5,16384,16384]
            assert stream[4]==stream[6] and stream[4]-stream[2]==3072000 and stream[5]==8192
            print('render fps',960000000/score[4],'sample frames',(stream[4]-stream[2])//4)
    print(phase,'copy and auth us',load[1:3],'results',progress,'recovered August B')
