import os,sys,subprocess
from pathlib import Path
from tree import blob,FB
for case,options in [
    ('shadow',{}),('trigger',{}),('wrong-board',dict(board='google,GS101 Raven')),
    ('nested-reservation',dict(extra=(FB+4,128))),('reserved-image',dict(reserve=(0x80000000,0x4000000))),
    ('short-pitch',dict(simple=True,step=4316)),('wrong-reg',dict(dpp=1)),
    ('disabled',dict(disabled=True)),('duplicate',dict(dup=True)),('initrd',dict(initrd=FB)),
    ('bad-length',{}),('paint',dict(sc=2,simple=True))]:
    data=blob(**options)
    if case=='bad-length':
        data=data[:36]+bytes.fromhex('fffffff0')+data[40:]
    path=Path('out/check.dtb')
    path.write_bytes(data)
    subprocess.run([sys.executable,'tests/cpu.py'],env=dict(os.environ,SCREEN=case,BOARD=str(path)),
                   check=True,stdout=subprocess.DEVNULL)
    print(case,'PASS',flush=True)
