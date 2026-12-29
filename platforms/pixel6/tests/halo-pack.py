"""A5-only local protection asset. HALO region rules from snd_soc_wm_adsp."""
from pathlib import Path
import struct,hashlib,os,sys
os.umask(0o077)
d=Path(sys.argv[1])
assert __debug__ and d.parent==Path('out') and d.name.startswith('private-')
vendor=Path('../../work/os/vendor/google_devices/oriole/proprietary/vendor/firmware')
stem='cs35l41-dsp1-spk-prot'
fw,left,right=[(vendor/n).read_bytes() for n in (stem+'.wmfw',stem+'.bin','R-'+stem+'.bin')]
assert [hashlib.sha256(f).hexdigest() for f in [fw,left,right]]==[
'cfee644db22850bb4a6ddae98144ba73c0756f98939d7bb5f905ae2b8468a525',
'4b237795c876d5a3dc6708223525647821587acf67100449217b7bf229f36252',
'd6bc07fba542c1c68262c953f6a3070bf4561b1b76e6e1cbad1af86894c65154']
assert fw[:4]==b'WMFW' and fw[10:12]==bytes([4,3])
def emit(dest,t,word,off,start,n):
    base,stride,capacity={16:(0x3800000,5,20460),17:(0x2000000,3,12276),
                          18:(0x2c00000,3,6132),6:(0x3400000,4,8184)}[t]
    addr=(base+stride*word)&~3
    addr+=off
    assert addr%4==start%4==n%4==0 and base<=addr<addr+n<=base+capacity
    dest.extend([addr,start,n//4])
regions=[]
p=40
while p<len(fw):
    raw,n=struct.unpack_from('<II',fw,p)
    t=raw>>24
    if t in (16,17,18): emit(regions,t,raw&0xffffff,0,p+8,n)
    else: assert t in (0xff,0xf2)
    p+=8+n
assert p==len(fw) and len(regions)==18 and regions[:3]==[0x2000000,104,18]
# Convert HALO packed X to its 24-bit unpacked words for the algorithm directory.
xm=b''.join(fw[i:i+4][::-1] for i in range(104,176,4))
words=[int.from_bytes(xm[i:i+3],'little') for i in range(0,72,3)]
assert words[9:16]==[2,0xcd,0x1d3100,148,77,14,2025] and words[22]==0xbedead
p0=len(fw)
for blob in [left,right]:
    assert blob[:4]==b'WMDR'
    p=16
    while p<len(blob):
        off,t,alg,v,rate,n=struct.unpack_from('<HHIIII',blob,p)
        if t in (18,6):
            assert alg==words[10] and v>>8==words[11]
            emit(regions,t,words[14],off,p0+p+20,n)
        else: assert t in (0xfe00,0xfc00)
        p+=(n+23)&~3
    assert p==len(blob)
    p0+=len(blob)
assert len(regions)==30 and p0==41692
(d/'halo.bin').write_bytes(fw+left+right)
(d/'halo-data.t0').write_text('[ '+' '.join(map(str,regions))+' ] :haloRegions\n')
print('HALO mapped words',regions[2::3])
# Resolve just the public status controls as in wm_coeff_parse_coeff v3.
assert words[5]==480 and words[12]==148
def text(p,w):
    n=int.from_bytes(fw[p:p+w],'little')
    return fw[p+w:p+w+n].decode(),p+((n+w+3)&~3)
observed=[]
controls={}
for start in (30228,31184,33292):
    aid=struct.unpack_from('<I',fw,start+8)[0]
    name,p=text(start+12,1)
    _,p=text(p,2)
    count=struct.unpack_from('<I',fw,p)[0];p+=4
    for i in range(count):
        off,t,n=struct.unpack_from('<HHI',fw,p)
        label,q=text(p+8,1)
        _,q=text(q,1)
        _,q=text(q,2)
        size=struct.unpack_from('<I',fw,q+4)[0]
        if label.startswith('BDLOG_') and 67<=off<=71:
            assert aid==0xcd and t==5 and size==4 and struct.unpack_from('<HH',fw,q)==(4,7)
            observed.append((label,0x2800000+4*(words[12]+off)))
        if label in ['HALO_STATE','CSPL_STATE','CAL_R_SELECTED','CAL_SET_STATUS','HALO_HEARTBEAT','GLOBAL_SAMPLE_RATE_HW','FIRMWARE_STATE','CSPL_ENABLE','CSPL_ERRORNO','CAL_STATUS','SPK_OUTPUT_POWER']:
            assert t==5 and size==4
            controls[label]=0x2800000+4*({0x400a4:words[5],0xcd:words[12]}[aid]+off)
        p+=8+n
    assert p==start+8+struct.unpack_from('<I',fw,start+4)[0]
assert observed==list(zip(['BDLOG_MAX_EXC','BDLOG_OVER_TEMP_COUNT','BDLOG_OVER_EXC_COUNT',
    'BDLOG_ABNORMAL_MUTE','BDLOG_VMON_LOW_FLAG'],range(41943900,41943920,4)))
assert controls=={'HALO_STATE':41944960,'CSPL_STATE':41943640,'CAL_R_SELECTED':41943672,'CAL_SET_STATUS':41943676,
 'HALO_HEARTBEAT':41944964,'GLOBAL_SAMPLE_RATE_HW':41944988,'FIRMWARE_STATE':41944996,
 'CSPL_ENABLE':41943632,'CSPL_ERRORNO':41943644,'CAL_STATUS':41943664,'SPK_OUTPUT_POWER':41943932}
# Apply the packed YM writes and then the three unpacked words. Compare
# against each DSP's own 24 bit view before it can change any coefficients.
def packed(index):
    reg,off,n=regions[index*3:index*3+3]
    data=fw+left+right
    return reg-0x2c00000,b''.join(data[k:k+4][::-1] for k in range(off,off+n*4,4))
checks=[]
for j in (6,8):
    base,y=packed(4)
    assert base==0 and len(y)==6132
    a,z=packed(j)
    assert a%3==len(z)%3==0 and a+len(z)<=len(y)
    y=y[:a]+z+y[a+len(z):]
    reg,off,n=regions[(j+1)*3:(j+2)*3]
    k=(reg-0x3400000)//4
    assert n==3 and k+n<=2044
    unpacked=[int.from_bytes(y[i:i+3],'little') for i in range(0,len(y),3)]
    unpacked[k:k+n]=struct.unpack_from('>3I',fw+left+right,off)
    v=0
    for w in unpacked:
        assert 0<=w<2**24
        v=(v*65599+w)&0xffffffff
    checks.append(v)
assert all(checks) and len(set(checks))==2
with (d/'halo-data.t0').open('a') as f:
    f.write('[ '+' '.join(map(str,checks))+' ] :tuningChecks\n')
