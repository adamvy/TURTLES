"""Local Oriole firmware format and API check only. No signature authority."""
from pathlib import Path
import hashlib,re,struct,subprocess

kernel=Path('../../work/kernel/private/google-modules/aoc')
firmware=Path('../../work/os/vendor/google_devices/oriole/proprietary/vendor/firmware')
fw=(firmware/'aoc.bin').read_bytes()
magic,gen,_,size=struct.unpack_from('<4I',fw,1024)
assert magic==0x434f41 and gen in (1,2) and size+4096==len(fw)
magic,release,_,ipc,_,_,offset,loader,table,n=struct.unpack_from('<10I',fw,4096)
assert magic==0xaabbccdd and release==1 and 0<size<=ipc<48*1024**2-144
assert offset+loader<size and table+n<size and n%16==0
config=1024+32+(32 if gen==1 else 64)+32+256
bl,bz,io,iz=struct.unpack_from('<4H',fw,config+16)
assert io<256 and io+iz<=256 and iz%8==0 and bl+bz<=256
api=(kernel/'aoc-interface-gs101.h').read_text()
array=api.split('uuid_array[AOC_UUID_ENTRIES][AOC_UUID_SIZE] = {',1)[1].split('};',1)[0]
uuids=bytes(int(x,16) for x in re.findall(r'0x[0-9a-fA-F]{2}',array))
signatures=fw[4096+table:4096+table+n]
def entries(a): return [a[i:i+16] for i in range(0,len(a),16)]
# AocInterfaceCheck advances only for a hit at the running cursor.
# The actual firmware contains two sorted runs rather than one global sort.
assert len(uuids)==258*16
cursor=0
provided=entries(signatures)
for uid in entries(uuids):
    hit=provided.index(uid,cursor)
    if hit==cursor: cursor+=1
missing=set(entries(uuids))-set(entries(signatures))
print('AoC',fw[4144:4208].split(b'\0')[0].decode(),'size',len(fw),'SHA256',hashlib.sha256(fw).hexdigest())
print('Gen',gen,'loader',loader,'IPC offset',ipc,'driver signatures',len(uuids)//16,'firmware',n//16,'missing',len(missing))
assert not missing
for name in ['cs35l41-dsp1-spk-prot.wmfw','cs35l41-dsp1-spk-prot.bin','R-cs35l41-dsp1-spk-prot.bin']:
    print(name,(firmware/name).stat().st_size)

# Compare to the locally verified A5 factory vendor partition without mounting it.
for name in ['aoc.bin','cs35l41-dsp1-spk-prot.wmfw','cs35l41-dsp1-spk-prot.bin','R-cs35l41-dsp1-spk-prot.bin']:
    raw=subprocess.check_output(['debugfs','-R','cat /firmware/'+name,'../../recovery/a5/vendor.img'],stderr=subprocess.DEVNULL)
    assert raw and raw==(firmware/name).read_bytes()
print('August stock firmware + protection assets identical')
