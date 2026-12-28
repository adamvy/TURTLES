"""Fake scanout and read-only display state in isolated QEMU RAM."""
import os,struct
from tree import DMA,DECON,FB,SIZE
case=os.getenv('SCREEN')
def attach(out,loader):
    plane=bytearray(4096)
    for bank in (0,1024):
        for off,val in [(8,0xff100000),(16,0x09600438),(24,0x09600438),(64,FB)]:
            struct.pack_into('<I',plane,bank+off,val)
    if case=='shadow':
        struct.pack_into('<I',plane,1024+64,FB+4096)
    trigger=0xffff if case=='trigger' else 0x3060
    (out/'plane').write_bytes(plane)
    (out/'trigger').write_bytes(struct.pack('<I',trigger))
    return loader('plane',DMA)+loader('trigger',DECON+48)
def verify(m):
    expected=bytearray(SIZE)
    if case=='paint':
        glyphs=['1111100111000100101111','0010001000100100100001','0010001000100111101111',
                '0010001000100000101000','0010000111000000101111']
        for y in range(168):
            row='0'+(['0'*22]+glyphs+['0'*22])[y//24]+'0'
            for col,on in enumerate(row):
                colour=0xff071428 if on=='0' else (0xff43f4c3 if col<=12 else 0xffffd658)
                i=((1116+y)*1080+252+24*col)*4
                expected[i:i+96]=struct.pack('<I',colour)*24
    actual=m.memory(FB,SIZE)
    assert actual==expected,('scanout mismatch',sum(x!=0 for x in actual),sum(x!=0 for x in expected))
    trigger=struct.unpack('<I',m.memory(DECON+48,4))[0]
    assert trigger==dict(paint=0x3061,trigger=0xffff).get(case,0x3060)
    return 42 if case=='paint' else 0
