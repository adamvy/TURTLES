"""Replay the four physical pre-load transcripts with stock recovery evidence."""
from pathlib import Path
import re
assert __debug__
for phase in ('ready','layout','demand','header'):
    def read(kind):
        return Path(f'evidence/private-{phase}-{kind}.log').read_text()
    boot=read('boot')
    rec=read('records')
    assert 'current-slot b' in boot and 'Booting' in boot
    restored=boot.split('Booting')[-1]
    assert all(k in restored for k in ('ro.boot.slot_suffix=_b','Stock A5 verified','ro.boot.veritymode=enforcing'))
    assert 'USB handshake 2 0' in rec and 't0> bye' in rec
    rows=[list(map(int,s.split('/'))) for s in re.findall(r't0> ([-/0-9]+)  \[0,',rec)]
    info,caps,state,reply,result,ready,*extra=rows
    assert info[:5]==[2,63,127,131842,65536] and caps==[6,61,5,65536,2214592609,0]
    assert state[:4]==[4,7,35,1] and reply==[7,0,-15,3,3,0,0,0]
    assert result==[0,128,0,1,24,0,0,0]
    assert ready[:5]==[2 if phase=='ready' else 5,0,0,0,27745984]
    if phase=='demand': assert extra==[[0,1,1,1,0,0,0,1887872]]
    elif phase=='header': assert extra==[[1,1024,2827,1857656]]
    else: assert not extra
    print(phase, 'status us',state[4],'layout',ready,'extra',extra,'August B recovered')
