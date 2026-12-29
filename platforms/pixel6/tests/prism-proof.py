"""Replay the closed Pixel display trials without accessing the device."""
from pathlib import Path
from subprocess import check_output,run
from re import findall
assert __debug__
def logs(name,build=None):
    key='evidence/private-'+(build or name)
    run(['sha256sum','--quiet','-c',key+'.sha256'],check=True)
    assert Path(key+'-build.log').read_text().count('native trace PASS')==4
    key='evidence/private-'+name
    boot=Path(key+'-boot.log').read_text()
    assert boot.count('Stock A5 verified')==2
    for flag in ('ro.boot.slot_suffix=_b','ro.boot.veritymode=enforcing','sys.boot_completed=1'):
        assert boot.count(flag)==2
    data=Path(key+'-records.log').read_text()
    assert 'USB handshake 2 0' in data and 'bye  [0,' in data
    return {int(i):list(map(int,v.split('/'))) for i,v in findall(r'\[(\d+)\] t0> (-?\d+(?:/-?\d+)*)  \[0,',data)}
def video(name):
    fmt=check_output(['ffprobe','-v','error','-count_frames','-show_entries',
      'stream=codec_type,nb_read_frames','-of','csv=p=0','evidence/private-'+name+'-phone.webm'],text=True)
    assert len(fmt.splitlines())==1 and fmt.startswith('video,') and int(fmt.split(',')[1])>=480
    return int(fmt.split(',')[1])
for name in ('prism','prism2'):
    r=logs(name,'prism')
    assert r[12][:3]==[2,960,3575033610] and r[12][5]==0
    assert r[11][0]==5 and r[11][4]==r[11][6]==3088384
    print(name,r[12][4],'us, requested 960 presentations, zero skips, recovered')
print('Silent phone footage',video('prism2'),'camera frames')

def concert(name,draws,checksum,skips):
    r=logs(name)
    assert r[12][:3]==[2,draws,checksum] and r[12][5]==skips
    assert r[8][:4]==[1,1,960,768000] and r[8][4:]==[0,65]
    assert r[9][:3]==[0,0,1] and r[9][6:]==[48000,0]
    assert r[7][0]==5974 and 5974<r[7][1]<16777215 and r[7][2]==8 and r[7][3]>0
    assert r[6][0]==5 and r[6][4:]==[3097984,1408,3097984,0]
    assert r[4][0]==7 and r[11][5]>r[12][3]
    print(name,draws,'presentations, total us',r[12][4],'skips',skips,'peak bytes',r[12][3],
          'after',r[11][5],'camera frames',video(name),'digital drain and recovery confirmed')
    if name!='prismav':
        assert r[13][0]==480 and r[13][5]==skips
        print('PCM steps min/max, protection, display, pump us, missed updates',r[13])
concert('prismav',944,3483962886,16)
concert('prismfit',944,3506958157,16)
assert 'Nonzero sample counts per four seconds [0, 0, 0, 0, 0]' in Path('evidence/private-prismfit-camera.log').read_text()
print('No verified acoustic match')
run(['sha256sum','--quiet','-c','evidence/private-prismorbit.sha256'],check=True)
failed=Path('evidence/private-prismorbit-boot.log').read_text()
assert '(129, -7, 0)' in failed and failed.count('Stock A5 verified')==2
assert Path('evidence/orbit-test.log').read_text().count('240 original frames and 192000 stereo sample pairs identical')==2
concert('prismcache',960,3575033610,0)
assert '&orbit compileTree' not in Path('out/private-prismcache/bench.t0').read_text()
run(['sha256sum','--quiet','-c','evidence/private-prismair.sha256'],check=True)
air=logs('prismair','prismcache')
assert air[12]==[2,960,3575033610,305800,16049525,0] and air[6][4:]==[3097984,1408,3097984,0]
assert air[8]==[1,1,960,768000,0,65] and air[7]==[5974,58379,8,7]
assert Path('evidence/private-prismair-route.log').read_text().count('mute False corked False volume 100% reported state RUNNING')==9
assert 'Nonzero sample counts per four seconds [0, 0, 0, 0, 0]' in Path('evidence/private-prismair-camera.log').read_text()
assert 'Timing control PASS' in Path('evidence/prismair-reference.log').read_text()
print('prismair',video('prismair'),'silent video frames, 960 presentations and digital drain verified. No acoustic evidence.')
