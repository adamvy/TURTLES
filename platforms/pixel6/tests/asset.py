from pathlib import Path
import hashlib, struct, subprocess
image = Path('out/Image').read_bytes()
boot = Path('out/boot.img').read_bytes()
assert struct.unpack_from('<Q',image,16)[0] == len(image) == 14372368 < 0x1000000
assert struct.unpack_from('<I',boot,8)[0] == len(image) and boot[4096:4096+len(image)] == image
assert Path('out',__import__('sys').argv[1] + '.img').read_bytes().startswith(boot)
elf = Path('out/Image.elf')
section = next(l.split() for l in subprocess.check_output(['readelf','-WS',elf],text=True).splitlines() if ' .asset ' in l)
assert section[8] == 'A' and int(section[4],16) == 0xc01000
off, size = (int(section[i],16) for i in (5,6))
assert elf.read_bytes()[off:off+size] == image[0xc01000:]
digest = hashlib.sha256(image[0xc01000:-21389]).hexdigest()
assert image[-21389]==0
assert digest == '012bed0f9e63f79329c0a4e8e33e64ce018083ca3626b9c0f17061c208b61230'
assert hashlib.sha256(image[-21388:]).hexdigest()=='71c40f3e9ae1c1b6b387da7cd41290d161573d64fe06118b439865fcd256a34a'
print(len(image),len(boot),size,digest,0x1000000-len(image))
