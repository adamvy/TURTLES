"""Extract only verified factory DTs. Never read a physical device."""
from pathlib import Path
import hashlib,struct
root=Path(__file__).resolve().parents[3]
trees=root/'work/pincheck'
trees.mkdir(exist_ok=True)
def save(p,b):
 assert b[:4]==bytes.fromhex('d00dfeed') and int.from_bytes(b[4:8],'big')==len(b)
 if p.exists():assert p.read_bytes()==b
 else:p.write_bytes(b)
def image(name):
 p=root/'recovery/a5'/name
 b=p.read_bytes()
 assert hashlib.sha256(b).hexdigest()==hashes[name]
 return b
hashes={'dtbo.img':'8bb1705658b00b1555ba0b3e749abc39de4dbd913c2ae98590423f87c3143abd',
        'vendor_boot.img':'2150d434358182d02b1f4ba6fe33851cca2fc0de547110102636fadb58b4e588'}
b=image('vendor_boot.img')
page=struct.unpack_from('<I',b,12)[0]
align=lambda n: (n+page-1)//page*page
start=align(struct.unpack_from('<I',b,2096)[0])+align(struct.unpack_from('<I',b,24)[0])
end=start+struct.unpack_from('<I',b,2100)[0]
for index in (33511424,33779330):
 assert index==start
 size=int.from_bytes(b[start+4:start+8],'big')
 save(trees/f'top{start}.dtb',b[start:start+size])
 start+=size
assert start==end
d=image('dtbo.img')
magic,_,_,stride,count,start=struct.unpack_from('>6I',d)
assert magic==0xd7b7ab1e and count==18
oriole={p.read_bytes() for p in (root/'work/kernel/out/raviole/dist').glob('gs101-oriole*.dtbo')}
assert len(oriole)==6
for i in range(6):
 size,pos=struct.unpack_from('>II',d,start+i*stride)
 blob=d[pos:pos+size]
 oriole.remove(blob)
 save(trees/f'a{i}.dtbo',blob)
print('Verified two A5 base trees and six matched Oriole overlays')
