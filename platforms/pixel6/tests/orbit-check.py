"""Regenerate the 240 affected frames in isolation. Check every pixel and note."""
from pathlib import Path
import hashlib, os, subprocess, shutil
out=Path('out/ring-test')
assert __debug__ and not out.exists() and shutil.disk_usage('.').free>50*2**30+256*2**20
out.mkdir()
(out/'tests').mkdir()
for pattern in ('build.*','pack.py','entry.S','*.t0','*.s','cpu-linux.sh'):
    for p in Path('.').glob(pattern): shutil.copy(p,out)
shutil.copytree('src',out/'src')
for name in ('tree.py','screen.py','enter.S'): shutil.copy('tests/'+name,out/'tests')
for name in ('build.sh','cpu-linux.sh'):
    p=out/name
    p.write_text(p.read_text().replace('../../work','../../../../work').replace('mode-test','ring-test'))
scene=Path('Afterglow.t0').read_text()
a,b=scene.index('{ cx cy t side let'),scene.index('} ::orbit')+len('} ::orbit')
(out/'Afterglow.t0').write_text(scene[:a]+Path('orbit.t0').read_text()+scene[b:])
(out/'tests/render.t0').write_text(Path('tests/render.t0').read_text().replace('0 960 0 &render','645 240 0 &render'))
with open('../../work/mode-test/out/concert.raw','rb') as f:
    f.seek(645*262416)
    hashes=[]
    for i in range(240):
        raw=f.read(262416)
        assert len(raw)==262416
        hashes.append(hashlib.sha256(raw[:262400]).hexdigest())
src=Path('tests/cpu.py').read_text().replace(')),5)', ')),180)')
assert 'expected=42' in src and ')),180)' in src
src=src.replace('        expected=42','''        expected=42
        import hashlib
        refs='''+repr(hashes)+'''
        for j in range(645,885,16):
            raw=m.memory(base+268435456+j*262416,16*262416)
            for k in range(16):
                assert hashlib.sha256(raw[k*262416:k*262416+262400]).hexdigest()==refs[j+k-645],j+k
        print('240 original frames and 192000 stereo sample pairs identical')''')
(out/'tests/cpu.py').write_text(src)
env=os.environ.copy()
for name in ('T0_ASSET','T0_RADIO','T0_USB_BOOT','T0_PIPE_TEST'): env.pop(name,None)
env['T0_GLOW']='1'
subprocess.run('bash cpu-linux.sh sound.t0 tracker.t0 score.t0 graphics.t0 Afterglow.t0 concert.t0 tests/render.t0'.split(),cwd=out,check=True,env=env)
