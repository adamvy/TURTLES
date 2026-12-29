"""Check the captured physical transaction chain separately from CPU fixtures."""
from pathlib import Path
import re
for run in ('probe', 'box', 'directory', 'queue', 'state', 'status', 'options'):
    d=Path('evidence')/('audio-'+run)
    log=Path(str(d)+'-boot.log').read_text()
    records=Path(str(d)+'-records.log').read_text()
    assert 'current-slot b' in log and 'Booting' in log
    assert 'ro.boot.slot_suffix=_b' in log.split('Booting')[-1]
    assert log.split('Booting')[-1].count('Stock A5 verified') == 1
    assert 'ro.boot.veritymode=enforcing' in log.split('Booting')[-1]
    assert 'USB handshake 2 0' in records and 't0> bye' in records
    rows=[list(map(int,s.split('/'))) for s in re.findall(r't0> ([-/0-9]+)  \[0,',records)]
    assert rows[0][:5]==[2,63,127,131842,65536]
    if run=='options':
        assert rows[1]==[1,1,0,0,0,0,1] and rows[2][:4]==[1,159666176,1,17]
    else:
        assert rows[1]==[6,61,5,65536,2214592609,0]
    if run=='box':
        assert rows[2][:3]==[4,0,0]
    if run=='directory':
        assert rows[2][:4]==[2,3,128,5] and rows[3]==[0,32,32,-7,0]
    if run in ('queue','state','status'):
        assert rows[2][:4]==[4,7,34 if run=='queue' else 35,1]
        assert rows[-1]==[0,128,0,1,24,0,0,0]
    if run=='state':
        assert rows[3][:5]==[5,0,-15,3,2]
    if run=='status':
        assert rows[3]==[7,0,-15,3,3,0,0,0]
    print(run, 'verified capture and recovery', rows[2:])
