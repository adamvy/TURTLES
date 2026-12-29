"""Build and package an offline private test only. No phone launch."""
from pathlib import Path
from subprocess import run
from hashlib import sha256
import os,shutil
os.umask(0o077)
phase='bind'
commands='.info .caps .start .services .setup .reply .score .stream .load .aoc .result :quit'
d=Path('out/private-'+phase)
assert __debug__ and not (d/'out/ram.img').exists()
# Prior builds used 197 MiB. Require a full GiB above the 50 GiB reserve.
assert shutil.disk_usage('.').free>51*2**30
vendor=Path('../../work/os/vendor/google_devices/oriole/proprietary/vendor/firmware/aoc.bin').resolve()
fw=vendor.read_bytes()
assert sha256(fw).hexdigest()=='7366658ca1984ff6ff5de7917e88ec9fb83f3f5b0510ec1d985d3c1088d93d89'
run(['python3','tests/audio-abi.py'],check=True)
d.mkdir(exist_ok=True)
def script(path,*changes):
    s=Path(path).read_text()
    for a,b in changes:
        assert a in s,a
        s=s.replace(a,b)
    return s
def execute(name,s):
    path=d/name
    path.write_text(s)
    run(['bash',str(path)],check=True)
extra=Path('tests/start-usb.t0').read_text()+Path('tests/verify-usb.t0').read_text()
tail=Path('tests/state-usb.t0').read_text()
extra+=tail[tail.index('  rx 12 n bytes$ " .aoc"'):]
needle='  rx 12 n bytes$ " .caps"'
(d/'console.t0').write_text(script('tests/client-usb.t0',(needle,extra+needle)))
(d/'audio-client.s').write_text(''.join(Path('audio-'+name+'.s').read_text() for name in ('client','box','directory')))
execute('stage.sh',script('tests/client-build.sh',('out/audio-probe',str(d)),('cp audio-client.s "$d/"',''),('bash "$d/build-cpu.sh"','')))
files='audio-box.t0 audio-directory.t0 audio-queues.t0 audio-state.t0 sound-chip.t0 sound-boot.t0 sound-load.t0 sound-ready.t0 sound-header.t0 sound-auth.t0 sound-cycle.t0 sound-verify.t0 sound-control.t0 sound-start.t0 sound-setup.t0 sound-clock.t0 sound-player.t0 sound-stream.t0 sound-start-board.t0'
setup="""bash tests/directory-board.sh "$d"
bash tests/options-board.sh "$d"
bash tests/bell-board.sh "$d"
cp asset.ld "$d"
python3 tests/ownership.py "$d"
cp tests/stream.t0 tests/bell.t0 tests/verify.t0 tests/auth.t0 tests/header.t0 "$d/tests/"
python3 tests/header-setup.py "$d"
sed -i 's/0x1000000/0x2000000/' "$d/asset.ld"
sed -i 's/imageBase 16777216 + :pageBase/imageBase 33554432 + :pageBase/;s/imageBytes 16777216 >/imageBytes 33554432 >/' "$d/handoff.t0"
sed -i 's/len(image)<=0x1000000/len(image)<=0x2000000/' "$d/tests/cpu.py"
sed -i "s/2003d5')),5)/2003d5')),120)/" "$d/tests/cpu.py"
sed -i 's@mode-test@afterglow-private@g' "$d/cpu-linux.sh"
"""
execute('build.sh.cpu',script(d/'build-cpu.sh',('unset T0_ASSET T0_RADIO T0_PIPE_TEST','unset T0_RADIO T0_PIPE_TEST\nexport T0_ASSET='+str(vendor)),('tests/client-usb.t0',files+' '+str(d/'console.t0')),('cd "$d"',setup+'cd "$d"'),('BOARD=sample bash cpu-linux.sh exercise.t0','BOARD=sample bash cpu-linux.sh exercise.t0 tests/header.t0 tests/auth.t0 tests/verify.t0 tests/bell.t0 tests/stream.t0'),('clientReady ! & client 0 @ 0 = &','clientReady ! & client 0 @ 0 = & soundReady ! & claimedLayout ! & preparePage & claimedLayout & preparePage ! & audioImage bootAsset & audioImage soundImage &')))
image=(d/'out/Image').read_bytes()
assert len(image)==27745984 and image[12587008:]==fw
assert (d/'out/boot.img').read_bytes()[4096:4096+len(image)]==image
if os.environ.get('CHECK_ONLY')=='1': raise SystemExit(0)
label=d.name
execute('package-check.sh',script('tests/concert-pack.sh',('concert-v2',label),('mode-test','afterglow-private'),('usb-v2-stage',label+'-build')))
launch=script('tests/concert-boot.sh',('concert-v2',label))
import re
launch=re.sub('  for command in .*; do','  for command in '+commands+'; do',launch)
assert commands in launch
(d/'link.py').write_text(script('link.py',('45000 if station and data==b".firmware" else 7000','41000 if data.startswith(b".start") else 7000'),('            packet=c.create_string_buffer(frame(seq,3,data),64)','''            if data==b".start":
                seed=os.urandom(4)
                assert any(seed)
                data+=seed
            packet=c.create_string_buffer(frame(seq,3,data),64)''')))
assert 'python3 -u link.py --console' in launch
(d/'launch.sh').write_text(launch.replace('python3 -u link.py --console','PYTHONPATH=. python3 -u "$dir/link.py" --console'))
print(label,sha256((d/'out/ram.img').read_bytes()).hexdigest())
