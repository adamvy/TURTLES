"""Private amplifier console. Does not launch or contain firmware."""
from pathlib import Path
from subprocess import run
from hashlib import sha256
import os,shutil,re
os.umask(0o077)
phase='calstatus'
commands='.info .pins .left .right .pins .info :quit'
d=Path('out/private-'+phase)
assert __debug__ and not (d/'out/ram.img').exists()
assert shutil.disk_usage('.').free>50.4*2**30
d.mkdir(exist_ok=True)
run(['python3','tests/trim-map.py',str(d/'trim-data.t0')],check=True)
run(['python3','tests/audio-abi.py'],check=True)
run(['python3','tests/halo-pack.py',str(d)],check=True)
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
(d/'console.t0').write_text(Path('tests/client-usb.t0').read_text().split('{ :done')[0]+script('tests/amp-usb.t0',('rx tx n |','rx tx n let 0 :s 0 :rc 0 :t |'),('  tx 2 " unavailable"',Path('tests/amp-dsp.t0').read_text()+'  tx 2 " unavailable"')))
execute('stage.sh',script('tests/client-build.sh',('out/audio-probe',str(d)),('bash "$d/build-cpu.sh"','')))
setup="""cp asset.ld "$d"
sed -i "s/2003d5')),5)/2003d5')),60)/" "$d/tests/cpu.py"
bash tests/amp-board.sh "$d"
sed -i 's@mode-test@afterglow-amp@g' "$d/cpu-linux.sh"
"""
execute('amp.sh',script(d/'build-cpu.sh',('unset T0_ASSET T0_RADIO T0_PIPE_TEST','unset T0_RADIO T0_PIPE_TEST\nexport T0_ASSET='+str((d/'halo.bin').resolve())),('tests/client-usb.t0','amp.t0 amp-spi.t0 '+str(d/'trim-data.t0')+' amp-trim.t0 amp-burst.t0 '+str(d/'halo-data.t0')+' amp-dsp.t0 amp-halo.t0 '+str(d/'console.t0')),("BOARD=sample bash cpu-linux.sh exercise.t0", """sed -i -e '/^} ::ampRelease/r ../../tests/amp-sim.t0' -e 's/^    i 48 >=/    i spiSim\\n    i 48 >=/' exercise.t0
sed -i -e '/^.* :trimFields$/r oracle.t0' -e '/^32 4 vector :factory/,/^} ::ampTrim/{s/ ampRead/ mockRead/g;s/ ampWrite/ mockWrite/g;}' exercise.t0
sed -i -e '/^.* :haloRegions$/r ../../tests/halo-sim.t0' -e '/^4 4 vector :preload/,/^} ::preloadDSP/{s/ ampRead/ haloGet/g;s/ ampWrite/ haloPut/g;s/ burstBegin/ pipeBegin/g;s/ burstEnd/ pipeEnd/g;s/ burstWord/ pipeWord/g;}' exercise.t0
sed -i -e '/^.* :haloAreas$/r ../../tests/dsp-sim.t0' -e '/^6 4 vector :chipState/,/^} ::checkProtection/{s/ ampRead/ chipGet/g;s/ ampWrite/ chipPut/g;}' exercise.t0
cat ../../tests/amp-check.t0 oracle-check.t0 ../../tests/halo-check.t0 ../../tests/dsp-check.t0 >>exercise.t0
BOARD=sample bash cpu-linux.sh exercise.t0"""),('cd "$d"',setup+'cd "$d"'),('clientReady ! & client 0 @ 0 = &','clientReady ! & client 0 @ 0 = & ampBanks ! &')))
assert (d/'out/Image').read_bytes()[12587008:]==(d/'halo.bin').read_bytes()
label=d.name
execute('package-check.sh',script('tests/concert-pack.sh',('concert-v2',label),('mode-test','afterglow-amp'),('usb-v2-stage',label+'-build')))
launch=script('tests/concert-boot.sh',('concert-v2',label))
launch=re.sub('  for command in .*; do','  for command in '+commands+'; do',launch)
assert commands in launch
(d/'link.py').write_text(script('link.py',('45000 if station and data==b".firmware" else 7000','20000 if data in (b".left",b".right") else 7000')))
(d/'launch.sh').write_text(launch.replace('python3 -u link.py --console','PYTHONPATH=. python3 -u "$dir/link.py" --console'))
for f in ('ram.img','Image','Image.elf','ram.compact','entry.o','boot.img'):
    path=d/'out'/f
    old=sha256(path.read_bytes()).digest()
    run(['fallocate','-d',str(path)],check=True)
    assert sha256(path.read_bytes()).digest()==old
print(label,sha256((d/'out/ram.img').read_bytes()).hexdigest())
