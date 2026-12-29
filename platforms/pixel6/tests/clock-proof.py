"""Verify measured milestones from the private records. Never boots the phone."""
from pathlib import Path
from subprocess import run
import re
assert __debug__
def report(phase):
    key='evidence/private-'+phase
    run(['sha256sum','--quiet','-c',key+'.sha256'],check=True)
    build,boot,records=[Path(key+'-'+n+'.log').read_text() for n in ('build','boot','records')]
    for el in ('EL1','EL2'):
        assert build.count(el+' 0x')==2 and build.count('native trace PASS')==4
    for token in ('Stock A5 verified','ro.boot.slot_suffix=_b','ro.boot.veritymode=enforcing'):
        assert boot.count(token)>=2
    assert 'bye  [0,' in records
    return {int(i):list(map(int,v.split('/'))) for i,v in re.findall(r'\[(\d+)\] t0> (-?\d+(?:/-?\d+)*)  \[0,',records)}
for phase,code in [('quiet',1),('locked',32),('order',37)]:
    r=report(phase)
    assert r[16][:2]==[9,2] and r[6][0]==9 and r[5][0]==7
    assert r[12][0]==code and r[11][3:5]==[1,8256]
    if phase!='order':
        assert r[12][1:3]==[2,2] and r[8][2]&18==2
        assert r[7][:3]==[5,16384,16384] and r[7][4:7]==[32768,0,32768]
    if phase=='locked':
        assert r[11][:3]==[0,2,1]
    if phase=='order':
        assert r[10]==r[9]==[1,15,1,0,0,1,0,0] and r[7][0]==2
    print(phase,'verified status',code,r[12][5],'us',r[11][5],'free bytes')
r=report('panel')
assert 'panel unavailable  [2,' in Path('evidence/private-panel-records.log').read_text()
assert r[9]==[0]*8 and r[8]==[0]*8 and 16 not in r
print('panel declined before playback, verified recovery')
r=report('dual')
assert r[12][:5]==[1,1,1,1,1] and r[11][4]==16518
assert r[10]==r[9]==[0,0,1,0,0,1,48000,0]
print('both pre-route YM checks and both 48000 Hz statuses passed')
r=report('rate')
assert r[12][:5]==[1,2,2,1,1] and r[11][:5]==[0,2,0,1,8256]
assert r[10][:5]==[0,0,1,0,0] and r[9][:5]==[0,0,1,0,1]
assert r[9][5]>r[10][5] and r[9][6]==r[10][6]==48000
assert r[7][4:7]==[32768,0,32768] and r[5][0]==7
print('clocked right channel 48 kHz, protection running, default calibration selected')
r=report('listen')
assert r[12][:3]==[2,960,3575033610] and r[12][5]==0
assert r[8]==[1,1,20,140,0,0] and r[9][:5]==[0,0,1,0,1]
assert r[9][6]==48000 and r[6][0]==5 and r[6][4]==r[6][6]==3088384
print('complete score, no skips, muted outside 20..139, no measured power')
r=report('meter')
assert r[8]==[3,2,1,1000,1,0] and r[6][0]==5 and r[6][4]==r[6][6]==32768
print('speaker sink bitmap 2, active, volume 1000, shutdown and recovery passed')
r=report('whole')
assert r[16][:2]==[9,2] and r[12][:3]==[2,960,3575033610] and not r[12][5]
assert 16000000<=r[12][4]<16100000 and 0<r[12][3]<r[11][5]
assert r[8][:2]==[1,1] and 800<=r[8][2]<2400 and r[8][3]==768000
assert r[8][4:]==[0,0] and r[9][:5]==[0,0,1,0,1] and r[9][6]==48000
assert r[9][5]>r[10][5] and r[6][:3]==[5,16384,16384] and r[5][0]==9 and r[4][0]==7
assert r[6][4]==r[6][6]==16384+4*(2400+768000) and r[6][5]==r[6][4]%16384
print('whole, offscreen, first note margin',(2400-r[8][2])/48,'ms, elapsed',r[12][4],'us, no measured power')
r=report('travel')
assert r[12][:3]==[-12,0,0] and r[8]==[1,0,0,0,0,0] and r[7]==[5974,5974,8,0]
assert r[9][:5]==[0,0,1,0,1] and r[9][6]==48000 and r[4][0]==7
assert r[6][0]==5 and r[6][4]==r[6][6]==16384+12800
print('muted stop, logger bit 8, no unmute, no rendered frames, recovered')
r=report('standby')
assert r[12]==[0]*6 and r[8]==[0]*5+[1] and r[6][0]==5
assert r[6][1:3]==[16384]*2 and r[6][4:7]==[16384,0,16384]
assert r[9][0:3]==r[10][0:3]==[0,0,1] and r[9][6]==r[10][6]==48000
assert r[9][5]>r[10][5] and r[4][0]==7
assert 'powerMuted' not in Path('out/private-standby/bench.t0').read_text()
print('standby, five zero peaks and five clear low-voltage words, no source-on')
r=report('zeroctrl')
assert r[12]==[0]*6 and r[8]==[0]*5+[1] and r[6][0]==5
assert 0<r[7][0]<r[7][1]<r[7][2]<r[7][3]<=16384 and all(x%4==0 for x in r[7])
assert r[6][1:3]==[16384]*2 and r[6][4:7]==[32768,0,32768]
assert r[9][:3]==r[10][:3]==[0,0,1] and r[9][6]==r[10][6]==48000 and r[4][0]==7
assert 'powerMuted' not in Path('out/private-zeroctrl/bench.t0').read_text()
print('silent PCM, bytes consumed before source-off',r[7],'five clear readings, stock recovery')
r=report('hardmute')
assert r[8]==[70,0,1,0,0,0] and r[12]==[0,5974,0,0,0,0]
assert r[7][0]>0 and r[7][1:]==[0,0,0] and r[6][0]==5
assert r[6][1:3]==[16384]*2 and r[6][4:7]==[16384,0,16384]
assert r[9][:3]==[0,0,1] and r[9][6]==48000 and r[4][0]==7
print('powered with both mutes, first low VMON before PCM, closed normally')
prior=r
r=report('rxmute')
for row in (7,8,9,10,12):
    assert r[row]==prior[row]
assert r[6][:3]==[5,16384,16384] and r[6][4:7]==[16384,0,16384] and r[4][0]==7
for name in ('hardmute','rxmute'):
    src=Path('out/private-'+name+'/bench.t0').read_text()
    routine=src.split('} ::watchMuted')[1].split('} ::listenScore')[0]
    assert 'watchMuted :rc' in routine and 'toggle ()' not in routine and 'playScore' not in routine
    assert '24576 16376 14080 chipField' not in src and 'poll listenScore :rc' in src
    assert ('8228 16 0 chipField' in src)==(name=='rxmute')
print('ASPRX order, digital mute, same first VMON flag, no source, stock recovered')
