"""Only the private driver layout uses this dedicated page."""
from pathlib import Path
import sys
d=Path(sys.argv[1])
assert d.parent==Path('out') and d.name.startswith('private-')
p=d/'src/arm/identity.t0'
s=p.read_text()
target='  fence 1\n} () :tablesReady'
assert s.count(target)==1
p.write_text(s.replace(target,'  base 380928 + xn + 1803 + t 1629 :@\n'+target))
p=d/'tests/cpu.py'
s=p.read_text()
s=s.replace('if 81<=page<86:', 'if page==93: attr=0x6000000000070b\n            if 81<=page<86:')
assert 'page==93:' in s
s=s.replace('        expected=42', '''        assert m.memory(base+0x5d000,4096)==(image[0xc01000:0xc02000] if b"audioImage prepareHeader &" in payload else bytes(4096))
        print("exact 4 KiB coherent header, NC XN PASS")
        expected=42''')
p.write_text(s)
