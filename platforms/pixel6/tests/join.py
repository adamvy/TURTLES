"""Compose the two previously tested Oriole builds. No execution on the phone."""
from pathlib import Path
from tempfile import TemporaryDirectory
from subprocess import run
from hashlib import sha256
import re,os,shutil
os.umask(0o077)
import sys
name=sys.argv[1] if len(sys.argv)>1 else 'meter'
phase=name
fit=name in ('prismfit','prismorbit','prismcache')
if fit: name='prismav'
assert name in ('prismav','rxmute','hardmute','meter','whole','travel','standby','zeroctrl')
d=Path('out/private-'+phase)
assert __debug__ and not (d/'out/ram.img').exists()
assert shutil.disk_usage('.').free>50*2**30+256*2**20 and shutil.disk_usage('/tmp').free>2**30
d.mkdir(exist_ok=True)
run(['python3','tests/halo-pack.py',str(d)],check=True)
run(['python3','tests/trim-map.py',str(d/'trim-data.t0')],check=True)
def new(src,dst,*changes):
    s=Path(src).read_text()
    for a,b in changes:
        assert a in s,a
        s=s.replace(a,b)
    (d/dst).write_text(s)
def rekey(s):
    return re.sub(r'\b(?:89|9[0-9]|10[0-5])\b',lambda m:str(int(m[0])+10),s)
s=rekey(Path('tests/amp-board.sh').read_text()).replace('aoc-board-cfg 88','mbox-names 97').replace('r amp-tree.t0','r '+str(d/'amp-tree.t0'))
(d/'amp-board.sh').write_text(s)
(d/'amp-tree.t0').write_text(rekey(Path('amp-tree.t0').read_text()))
new('sound-ready.t0','ready.t0',('27745984','27787676'),('base audioImage len + imageBase','base audioImage len + 41692 + imageBase'))
new('sound-header.t0','header.t0',('27745984','27787676'))
new('amp-spi.t0','spi.t0',('  0 79 { i |','  0 80 0 { i |'),('  } for\n  8 spiPins','  } runFrames\n  8 spiPins'))
(d/'halo.t0').write_text(Path('amp-halo.t0').read_text().split('{ :stop right let 0 :rc consoleFlags')[0])
(d/'amp.t0').write_text(''.join(p.read_text() for p in [Path('amp.t0'),d/'spi.t0',d/'trim-data.t0',Path('amp-trim.t0'),Path('amp-burst.t0'),d/'halo-data.t0',Path('amp-dsp.t0'),d/'halo.t0',Path('amp-tdm.t0'),Path('tests/dual.t0')]).replace('{ :done right |\n  1 10', Path('amp-power.t0').read_text()+'{ :done right |\n  1 10'))
(d/'start.t0').write_text(Path('tests/start-usb.t0').read_text()+Path('tests/tdm-usb.t0').read_text())
a,b=Path('amp-listen.t0').read_text().split('} ::listenFrame')
player=Path('sound-player.t0').read_text()
a+='} ::listenFrame'
if name!='meter':
    a=a.split('{ :fail n let 0 :v |')[0]+Path('cue.t0').read_text()
if name in ('travel','prismav'):
    a=Path('amp-excursion.t0').read_text()+a
    a=a.replace('1 41943676 ampRead firstState','-1 &ampRead sampleExcursion ! { | -12 exit<- } if\n      1 41943676 ampRead firstState')
    a=a.replace('n sceneReady !','n 15 mod 0 = { | n &ampRead sampleExcursion ! { | 0 fail<- } if } if\n  n sceneReady !')
    assert a.count('&ampRead sampleExcursion')==2
if name=='prismav':
    src=Path('screen.t0').read_text().split('// Five 22-bit')[0]+Path('panel.t0').read_text()
    player=src+player.replace('{ n |\n  n afterglow performance','{ :fail n |\n  n afterglow movie len { | publishFrame ! { | 0 fail<- } if } if performance')
    assert 'publishFrame !' in player
    a=a.replace('} ::sampleExcursion','} ::sampleExcursion\n'+Path('amp-level.t0').read_text()).replace('&ampRead sampleExcursion','&ampRead monitorSpeaker')
    start=d/'start.t0'
    start.write_text(start.read_text().replace('    0 3 { i | s','    attachPanel ! { | tx 2 " panel unavailable" message done<- } if\n    0 3 { i | s'))
    assert 'attachPanel !' in start.read_text()
    if phase=='prismcache':
        scene=Path('Afterglow.t0').read_text()
        i,j=scene.index('{ cx cy t side let'),scene.index('} ::orbit')+len('} ::orbit')
        variant=scene[:i]+Path('orbit.t0').read_text()+scene[j:]
        assert Path('evidence/orbit-test.log').read_text().count('240 original frames and 192000 stereo sample pairs identical')==2
        assert Path('out/ring-test/Afterglow.t0').read_text()==variant
        (d/'scenes.t0').write_text(variant)
    if fit:
        clock=Path('sound-clock.t0').read_text()
        if phase=='prismorbit': clock='&orbit compileTree\n'+clock
        clock=clock.replace('  used s 2 @ !=','  s 2 @ :previous\n  used s 2 @ !=').replace('  scene s 3 @ >=','  used previous now s 4 @ panelTime :scene\n  scene s 3 @ > { | timings 5 @ 1 + timings 5 :@ } if\n  scene s 3 @ >=')
        clock=clock.replace('2 :lead |','2 :lead 0 :previous |')
        (d/'clock.t0').write_text(Path('cadence.t0').read_text()+clock)
        a=a.replace('let 0 :v |\n  liveProtection','let 0 :v ticks :check |\n  liveProtection').replace('  n sceneReady !','  check 2 peakTime ticks :check\n  n sceneReady !').replace('  1 41943932 ampRead :v','  check 3 peakTime 1 41943932 ampRead :v')
        player=player.replace('let arenaLeft :before |','let arenaLeft :before ticks :begin |').replace('us &sceneReady pumpConcert :status','us &sceneReady pumpConcert :status begin 4 peakTime')
        assert 'ticks :check' in a and 'begin 4 peakTime' in player
        start.write_text(start.read_text().replace(' .reply',' .timing').replace('responseInfo','timings'))
(d/'play.t0').write_text(player.replace('} ::sceneReady','} ::sceneReady\n'+a)+b)
if name=='meter':
    control=Path('sound-control.t0').read_text()
    a='cmd 4 @ 206 != bytes 28 != | cmd 4 @ 201 != bytes 10 != | & cmd 5 @ |'
    assert control.count(a)==1
    (d/'ctrl.t0').write_text(Path('sound-meter.t0').read_text()+control.replace(a,a+' cmd levelRequest ! &'))
    (d/'play.t0').write_text((d/'play.t0').read_text()+Path('tests/meter.t0').read_text())
else:
    shutil.copyfile('sound-control.t0',d/'ctrl.t0')
    patch="""sed -i 's/} poll playScore :rc/} poll listenScore :rc/;s/clockState 0 resetConcert/clockState 0 cueScore/;s/us &sceneReady pumpConcert/us songStep/;s/-7 :status/hush drop -7 :status/' bench.t0
grep -q 'us songStep' bench.t0
grep -q 'clockState 0 cueScore' bench.t0
grep -q 'poll listenScore' bench.t0"""
if name=='meter':
    patch="""sed -i 's/} poll playScore :rc/} poll ctrl up down signal nap meterOnly :rc/' bench.t0
grep -q 'nap meterOnly :rc' bench.t0"""
if name in ('standby','zeroctrl'):
    (d/'play.t0').write_text(player+Path('amp-listen.t0').read_text().split('} ::selected')[0]+
        '} ::selected\n'+Path('tests/standby.t0').read_text())
    flag=int(name=='zeroctrl')
    patch="""sed -i 's/} poll playScore :rc/} poll %d standby :rc/; /^.* ::hush$/,/^} ::powerMuted$/{ /^.* ::hush$/!d; }' bench.t0
grep -q 'poll %d standby :rc' bench.t0
if grep -q powerMuted bench.t0; then exit 1; fi""" % (flag,flag)
if name in ('hardmute','rxmute'):
    quiet=Path('amp-listen.t0').read_text().split('} ::liveProtection')[0]+'} ::liveProtection\n'
    b=b.replace('1 prepareSpeaker :rc','1 prepareSpeaker :rc rc 1 = { | hush ! { | 68 :rc } if } if')
    b=b.replace('rc 1 = {\n        | powerMuted','rc 1 = { | 0 &ampRead checkMuted :rc } if\n      rc 1 = {\n        | powerMuted')
    b=b.replace('h pcm toggle poll playScore :on','watchMuted :rc')
    b=b.replace('rc firstState 0 :@ on','rc firstState 0 :@ 1')
    assert 'toggle ()' not in b and 'playScore' not in b and 'watchMuted :rc' in b and '0 &ampRead checkMuted' in b
    (d/'play.t0').write_text(player+quiet+Path('tests/hardmute.t0').read_text()+b)
    patch="""sed -i 's/} poll playScore :rc/} poll listenScore :rc/' bench.t0
grep -q 'poll listenScore' bench.t0
if grep -Eq '8228 16 0 chipField|24576 16376 14080 chipField' bench.t0; then exit 1; fi"""
if name=='rxmute':
    quiet=quiet.replace('{ :bad |',Path('tests/hardmute-rx.t0').read_text()+'{ :bad |')
    quiet=quiet.replace('  1 8216 49 33 chipField','  routeMuted ! { | hush drop 0 bad<- } if\n  1 8216 49 33 chipField')
    meter=Path('tests/hardmute.t0').read_text().replace('16 bitAnd 16 !=','16 bitAnd n 0 = 16 * !=')
    b=b.replace('58 :rc','hush drop 58 :rc')
    assert quiet.count('routeMuted')==2 and '16 bitAnd n 0 =' in meter
    (d/'play.t0').write_text(player+quiet+meter+b)
    patch=patch.replace('8228 16 0 chipField|','')
    sample=Path('tests/quiet.t0').read_text().replace('tdmBank 2057 @ 16 =','tdmBank 2057 @ 0 =')
    (d/'rx-check.t0').write_text(sample)
display=('python3 tests/header-setup.py "$d"',r'''python3 tests/header-setup.py "$d"
cat present.s >>"$d/display.s"
sed -i "s/runFrames:'run_frames'/runFrames:'run_frames',present4:'present4'/" "$d/build.mjs"
sed -i '/^  fence 1$/i\\  base 33554432 + 4206886912 > { | 0 bad<- } if\\n  0 3 { i | 4206886912 i 2097152 * + xn + 1801 + t i 1494 + :@ } for' "$d/src/arm/identity.t0"
sed -i '/^            want=0x60000000000401/a\\            if 982<=i<=985: want=0x600000fac00709+(i-982)*2097152' "$d/tests/cpu.py"''')
new('tests/private-audio.py','join-build.py',
    ("script(d/'build-cpu.sh',","script(d/'build-cpu.sh',('Afterglow.t0','"+str(d/"scenes.t0")+"'),") if phase=='prismcache' else ('# Prior builds','# Prior builds'),
    ('sound-clock.t0',str(d/'clock.t0') if fit else 'sound-clock.t0'),('.reply .score','.timing .score' if fit else '.reply .score'),("phase='bind'","phase='"+name+"'"),
    ("phase='prismav'","phase='"+phase+"'") if fit else ('# Prior builds','# Prior builds'),
    display if name=='prismav' else ('# Prior builds','# Prior builds'),
    ('51*2**30','50*2**30+256*2**20'),('.score .stream','.score .chip .before .after .first .faults .stream'),
    ("Path('tests/start-usb.t0')","(d/'start.t0')"),('sound-ready.t0 sound-header.t0',str(d/'ready.t0')+' '+str(d/'header.t0')),
    ('sound-control.t0',str(d/'ctrl.t0')),('sound-player.t0',str(d/'play.t0')),('sound-stream.t0 sound-start-board.t0',str(d/'amp.t0')+' sound-stream.t0 sound-start-board.t0'),
    ('bash tests/bell-board.sh "$d"', '''bash tests/bell-board.sh "$d"
bash "$d/amp-board.sh" "$d"
sed -i 's/imageBytes 12587008 - 1 dst view/15158976 1 dst view/' "$d/handoff.t0"
cp tests/cadence.t0 tests/level-start.t0 tests/tdm-check.t0 tests/quiet.t0 tests/level.t0 tests/excursion.t0 tests/hardmute-check.t0 tests/hardmute-rx-check.t0 "$d/tests/"'''),
    ('str(vendor)',"str((d/'out/assets.bin').resolve())"),('d.mkdir(exist_ok=True)',"""d.mkdir(exist_ok=True)
fw+=(d/'halo.bin').read_bytes()
(d/'out/assets.bin').write_bytes(fw)"""),('len(image)==27745984','len(image)==27787676'),
    ("('cd \"$d\"',setup",'''('cp bench.t0 exercise.t0',"""cp bench.t0 exercise.t0
sed -i -e '/^.* ::stopHalo$/r tests/tdm-check.t0' -e '/^} ::stopHalo/,/^} ::clockOff/{s/ ampRead/ inputRead/g;s/ ampWrite/ inputWrite/g;}' exercise.t0
sed -i '/^} ::sceneReady/,/^} ::selected/{s/ ampRead/ inputRead/g;s/ ampWrite/ inputWrite/g;}' exercise.t0
''' +patch+'''"""),('cd "$d"',setup'''),
    ("tests/stream.t0'),","tests/stream.t0"+dict(prismav=" tests/excursion.t0 tests/level-start.t0"+(" tests/cadence.t0" if fit else ""),rxmute=" tests/hardmute-check.t0 tests/hardmute-rx-check.t0",hardmute=" tests/hardmute-check.t0",meter=" tests/level.t0",travel=" tests/excursion.t0",whole="",standby="",zeroctrl="")[name]+"'),"),
    ('audioImage soundImage &','audioImage soundImage & 1 tdmInput & tdmBank 2817 @ 1296 = & tdmBank 4608 @ 196608 = & tdmBank 2054 @ 14080 = & tdmBank 6144 @ 9848 = & tdmBank 4616 @ 1 = & 0 tdmInput & tdmBank 4616 @ 256 = & 1 tdmBank 2054 :@ 0 tdmInput & tdmBank 2054 @ 14080 = & pathStep 1 @ 1 = & 1 tdmBank 2053 :@ 0 tdmInput ! & '+' '.join((d/'rx-check.t0' if name=='rxmute' else Path('tests/quiet.t0')).read_text().split())))
# Keep large build intermediates in a private RAM directory. Retain a
# verified sparse copy of the final images in the project.
with TemporaryDirectory(prefix='t0-amp-',dir='/tmp') as tmp:
    out=d/'out'
    assert not out.exists()
    out.symlink_to(tmp)
    try:
        run(['python3','-u',str(d/'join-build.py')],check=True)
        assert shutil.disk_usage('.').free>50*2**30+128*2**20
    finally:
        assert out.is_symlink() and out.readlink()==Path(tmp)
        out.unlink()
    out.mkdir(mode=0o700)
    for src in Path(tmp).iterdir():
        if src.name in ['assets.bin','entry.o','Image','Image.elf','boot.img']: continue
        assert src.is_file() and not src.is_symlink()
        dest=out/src.name
        run(['cp','--reflink=never','--sparse=always',str(src),str(dest)],check=True)
        assert sha256(src.read_bytes()).digest()==sha256(dest.read_bytes()).digest()
print('Verified sparse copy',sha256((out/'ram.img').read_bytes()).hexdigest())
