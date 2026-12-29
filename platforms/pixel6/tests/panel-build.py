"""Private bind image plus screen, same verified audio source and SHA gates."""
from pathlib import Path
from tempfile import TemporaryDirectory
from subprocess import run
from hashlib import sha256
import os,shutil
os.umask(0o077)
name='prism'
d=Path('out/private-'+name)
# Only the three 27 MiB test copies and a sparse final image pair on disk.
limit=50*2**30
assert __debug__ and not (d/'out').exists() and shutil.disk_usage('.').free>limit+256*2**20
assert shutil.disk_usage('/tmp').free>2**30
d.mkdir(exist_ok=True)
def edit(src,*changes):
    s=Path(src).read_text()
    for a,b in changes:
        assert s.count(a)==1,a
        s=s.replace(a,b)
    return s
(d/'panel.t0').write_text(Path('screen.t0').read_text().split('// Five 22-bit')[0]+Path('panel.t0').read_text())
(d/'player.t0').write_text(edit('sound-player.t0',
  ('{ n |\n  n afterglow performance','{ :fail n |\n  n afterglow movie len { | publishFrame ! { | 0 fail<- } if } if performance'),
  ('  h pcm clockState 0 resetConcert','  h pcm clockState 0 resetConcert')))
(d/'start.t0').write_text(edit('tests/start-usb.t0',
  ('    0 3 { i | s','    attachPanel ! { | tx 2 " panel " panelCheck 0 @ >$ +$ " /" +$ panelCheck 1 @ >$ +$ message done<- } if\n    0 3 { i | s')))
s=edit('tests/private-audio.py',("phase='bind'","phase='"+name+"'"),
  ('51*2**30','50*2**30+256*2**20'),
  ("Path('tests/start-usb.t0')","(d/'start.t0')"),
  ('sound-clock.t0 sound-player.t0',f'sound-clock.t0 {d}/panel.t0 {d}/player.t0'),
  ('python3 tests/header-setup.py "$d"',r'''python3 tests/header-setup.py "$d"
cat present.s >>"$d/display.s"
sed -i "s/runFrames:'run_frames'/runFrames:'run_frames',present4:'present4'/" "$d/build.mjs"
sed -i '/^  fence 1$/i\\  base 33554432 + 4206886912 > { | 0 bad<- } if\\n  0 3 { i | 4206886912 i 2097152 * + xn + 1801 + t i 1494 + :@ } for' "$d/src/arm/identity.t0"
sed -i '/^            want=0x60000000000401/a\\            if 982<=i<=985: want=0x600000fac00709+(i-982)*2097152' "$d/tests/cpu.py"'''))
(d/'panel-build.py').write_text(s)
with TemporaryDirectory(dir='/tmp',prefix='t0-panel-') as tmp:
    out=d/'out'
    out.symlink_to(tmp)
    try:
        run(['python3','-u',str(d/'panel-build.py')],check=True)
        assert shutil.disk_usage('.').free>limit+128*2**20
    finally:
        assert out.is_symlink() and out.readlink()==Path(tmp)
        out.unlink()
    out.mkdir(mode=0o700)
    for src in Path(tmp).iterdir():
        if src.name not in ['ram.compact','ram.img','ram-public.pem','symbols.json','payload.bin']: continue
        dest=out/src.name
        run(['cp','--sparse=always','--reflink=never',str(src),str(dest)],check=True)
        assert sha256(dest.read_bytes()).digest()==sha256(src.read_bytes()).digest()
print('Verified panel image',sha256((out/'ram.img').read_bytes()).hexdigest())
