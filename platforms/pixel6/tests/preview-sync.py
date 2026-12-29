"""Check the saved offline WebM against both raw T0 streams. No device input."""
from array import array
from hashlib import sha256, file_digest
from runpy import run_path
from subprocess import check_output
from wave import open as wav

assert __debug__
m=run_path('tests/score-match.py')
clip='evidence/Afterglow-Glass-Tide.webm'
def decode(*args):
    return check_output(['ffmpeg','-nostdin','-v','error',*args,'pipe:1'])
def pictures(*args):
    raw=decode(*args,'-an','-vf','scale=9:18:flags=area','-pix_fmt','gray','-fps_mode','passthrough','-f','rawvideo')
    assert len(raw)==162*960
    return [raw[i:i+162] for i in range(0,len(raw),162)]
with open('out/glow.bgr','rb') as f:
    assert file_digest(f,'sha256').hexdigest()=='624b0d48fd2aabb630a71c914184ab21be1c4a2101ac25349bdca146aa5dec29'
with wav('out/tide.wav','rb') as w:
    raw=w.readframes(w.getnframes())
assert sha256(raw).hexdigest()=='c8aa7efb96f41ab35a19ceeebbaad5b5e8e0528ecf14cac289adc86e238faf35'
src=pictures('-f','rawvideo','-pix_fmt','bgr0','-s','180x360','-framerate','60','-i','out/glow.bgr')
dst=pictures('-i',clip)
samples=array('h',decode('-i',clip,'-vn','-ac','1','-ar','48000','-f','s16le'))
assert len(samples)==768000
rows=check_output(['ffprobe','-v','error','-show_entries','frame=media_type,best_effort_timestamp_time,nb_samples',
                   '-of','csv=p=0',clip],text=True)
v=a=0
for row in rows.splitlines():
    kind,pts,*rest=row.split(',')
    if kind=='video':
        assert abs(float(pts)-v/60)<.001
        v+=1
    else:
        assert kind=='audio' and abs(float(pts)-a/48000)<.001
        a+=int(rest[0])
assert (v,a)==(960,768000)
print('Offline WebM, decoded PTS within 1 ms of the sample and scene clocks',v,a)
ref=list(m['signature'](array('h',raw)[::2]))
song=list(m['signature'](samples))

def lag(template,block,pad,hz):
    # compare returns a peak and its index in units of 20 ms.
    strength,offset=m['compare'](template,block)
    return strength,(offset//20-pad)*1000/hz

for t in (1,5,9,13):
    vi,ai=t*60,t*50
    image=src[vi:vi+60]
    sound=ref[ai:ai+99]
    for delay,frames in ((0,0),(120,0),(-80,0),(0,6),(0,-6)):
        start=ai-25-delay//20
        vs,vt=lag(image,dst[vi-30-frames:vi+90-frames],30,60)
        au,at=lag(sound,song[start:start+149],25,50)
        print(t,'s, injected audio delay',delay,'ms, video delay',frames,'frames, scores',round(vs,3),'audio',round(au,3),'measured ms',round(at-vt,2))
        assert min(vs,au)>.8 and abs(at-delay)<=20 and abs(vt-frames*1000/60)<1
        assert abs(at-vt-(delay-frames*1000/60))<=20
    assert lag(image,[dst[vi]]*120,30,60)[0]<.2
    assert lag(sound,[[0]*20]*149,25,50)[0]==0
