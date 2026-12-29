"""Regenerate local trim descriptors from the matched Cirrus driver. No device data."""
from pathlib import Path
import hashlib,re,sys
src=Path('../../work/kernel/private/google-modules/amplifiers/cs35l41/cs35l41-tables.c').read_bytes()
assert hashlib.sha256(src).hexdigest()=='bd83660d906abddd3ef305aa009e4cea9fb0e7f6896113b045084283fee5c71d'
def table(n):
    body=src.decode().split(f'otp_map_{n}[')[1].split('};')[0]
    t=[tuple(int(x,0) for x in m) for m in re.findall(r'{(0x[0-9a-fA-F]+),\s*(\d+),\s*(\d+)}',body)]
    # The C declaration has 100 slots. The last is a zero-initialized sentinel.
    assert body.count('{')==100 and len(t)==99 and sum(w for _,_,w in t)==688
    assert all(r%4==0 and r<=0x17044 and 0<w<=24 and 0<=s<=32-w for r,s,w in t)
    return t
a,b=table(1),table(2)
assert [(i,x,y) for i,(x,y) in enumerate(zip(a,b)) if x!=y]==[(93,(0,0,1),(0x4000,11,1))]
out=Path(sys.argv[1])
assert out.parent.parent==Path('out') and out.name=='trim-data.t0'
out.write_text('[ '+' '.join(str(r*1024+s*32+w) for r,s,w in b)+' ] :trimFields\n')
# Independent whole-bitstream oracle with unrelated bits initially set.
raw=bytes((i*157+13)%256 for i in range(128))
test=['24000 4 vector :mockBank','[ '+' '.join(str(int.from_bytes(raw[i:i+4],'little')) for i in range(0,128,4))+' ] :fakeOTP']
test+=['{ right reg | reg 1024 >= reg 1152 < & { | fakeOTP reg 1024 - 4 / @ } { | mockBank reg 4 / @ } ifelse } ::mockRead',
       '{ right reg value | value mockBank reg 4 / :@ } ::mockWrite']
(out.parent/'oracle.t0').write_text('\n'.join(test)+'\n')
test=['219712 ampID 2 :@ 178 ampID 3 :@']
for k,fields in enumerate([a,b],1):
    bits=int.from_bytes(raw,'little')>>80
    bank={r:0xaaaaaaaa for r,_,_ in b if r}
    for r,s,w in fields:
        mask=(1<<w)-1
        if r: bank[r]=(bank[r]&~(mask<<s))|((bits&mask)<<s)
        bits>>=w
    if k==1: test+=['[ '+' '.join(str(r//4) for r in bank)+' ] :fakeRegs']
    test+=['0 fakeRegs len 1 - { i | 2863311530 mockBank fakeRegs i @ :@ } for',
           f'{k} mockBank 4 :@ 0 ampTrim 1 = & mockBank 16 @ 51 = &']
    test += [f'mockBank {r//4} @ {v} = &' for r,v in bank.items()]
test+=['0 mockBank 4 :@ 0 ampTrim 8 = & 176 ampID 3 :@ 0 ampTrim 6 = &']
(out.parent/'oracle-check.t0').write_text('\n'.join(test)+'\n')
