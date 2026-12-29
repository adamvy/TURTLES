"""Score-specific comparison. Input is in-memory mono S16 at 48 kHz.
This test uses only the original T0 render and synthetic noise. No devices.
"""
from array import array
from hashlib import sha256
from math import cos, sin, pi, sqrt, sumprod
from random import Random
import wave

# Each 40 ms window is reduced to 20 non-overlapping 50 Hz bands.
def signature(samples):
    banks = [[trig(2*pi*f*i/120)*(1-cos(2*pi*i/120)) for i in range(120)]
             for f in range(6,46) for trig in (sin,cos)]
    x = [sum(samples[i:i+16])/16 for i in range(0,len(samples)-15,16)]
    for start in range(0,len(x)-119,60):
        segment=x[start:start+120]
        energy=[sumprod(segment,b)**2 for b in banks]
        bands=[sqrt(sum(energy[i:i+4])) for i in range(0,80,4)]
        total=max(1,sum(bands))
        yield [v/total for v in bands]

def centered(sig):
    return [v-avg for b in zip(*sig) for avg in [sum(b)/len(b)] for v in b]

def compare(reference,observed):
    ref=centered(reference)
    power=sumprod(ref,ref)
    def score(i):
        block=centered(observed[i:i+len(reference)])
        norm=sqrt(power*sumprod(block,block))
        return (sumprod(ref,block)/norm if norm>1e-9 else 0,i*20)
    return max(map(score,range(len(observed)-len(reference)+1)),default=(0,0))

if __name__=='__main__':
    with wave.open('out/tide.wav','rb') as w:
        assert (w.getnchannels(),w.getsampwidth(),w.getframerate())==(2,2,48000)
        raw=w.readframes(w.getnframes())
    assert sha256(raw).hexdigest()=='c8aa7efb96f41ab35a19ceeebbaad5b5e8e0528ecf14cac289adc86e238faf35'
    song=array('h',raw)[::2]
    part=song[20*800:140*800]
    ref=list(signature(part))
    rng=Random(915)
    noise=[rng.randint(-150,150) for _ in range(144000)]
    # Low gain, bass roll-off, reflection, additive noise and off-grid onset.
    trial=noise.copy()
    for i,v in enumerate(part):
        trial[i+20208]+=int((v-(part[i-24] if i>=24 else 0)+.25*(part[i-331] if i>=331 else 0))*.15)
    for name,data in [('filtered excerpt',trial),('noise',noise),('silence',[0]*144000),
                      ('other passage',song[432000:576000]),('reversed',trial[::-1])]:
        score,ms=compare(ref,list(signature(data)))
        print(name,round(score,3),'offset_ms',ms)
        if data is trial: assert score>.6 and abs(ms-421)<=20
        else: assert score<.5
