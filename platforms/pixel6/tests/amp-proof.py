"""Validate archived physical T0 console records and post-boot checks."""
from pathlib import Path
from subprocess import run
import re,sys
checks={'id2':[[1,3,536870912,219712,178]]*2,'trim':[[1,3,536870912,219712,178]]*2,
        'burst':[[1,n,0,219712,178] for n in [8262,8256]],
        'dsp':[[1,n,0,2,0,0,0,1] for n in [8262,8256]]}
assert __debug__
for k in sys.argv[1:] or checks:
    base='evidence/private-'+k
    run(['sha256sum','--quiet','-c',base+'.sha256'],check=True)
    text=Path(base+'-records.log').read_text()
    boot=Path(base+'-boot.log').read_text()
    assert 'validated cached device descriptor' in text and 'bye  [0,' in text
    for pattern in ['Stock A5 verified','ro.boot.slot_suffix=_b','ro.boot.veritymode=enforcing','ro.product.device=oriole']:
        assert boot.count(pattern)>=2,pattern
    records=[list(map(int,s.split('/'))) for s in re.findall(r't0> ([0-9/]+)  \[0,',text)]
    a,b,l,r,c,z=records
    assert a[:4]==z[:4]==[127,127,0,0] and b==c==[0]*5
    assert [l[:-1],r[:-1]]==checks[k] and 0<z[-1]<=a[-1]
    print(k,'left/right us',l[-1],r[-1],'arena delta',a[-1]-z[-1],'left',z[-1])
