"""Match only Glass Tide. No recorded samples or spectral data are saved."""
from array import array
from hashlib import sha256
from pathlib import Path
from math import sqrt, sumprod
from runpy import run_path
import ctypes as c, wave, subprocess as sp, statistics
m=run_path('tests/score-match.py')
with wave.open('out/tide.wav','rb') as w:
    raw=w.readframes(w.getnframes())
assert sha256(raw).hexdigest()=='c8aa7efb96f41ab35a19ceeebbaad5b5e8e0528ecf14cac289adc86e238faf35'
song=array('h',raw)[::2]

def transform(a,sign):
    lib=c.CDLL('libfftw3.so.3')
    lib.fftw_plan_dft_1d.argtypes=[c.c_int,c.c_void_p,c.c_void_p,c.c_int,c.c_uint]
    lib.fftw_plan_dft_1d.restype=c.c_void_p
    p=lib.fftw_plan_dft_1d(len(a)//2,a,a,sign,64)
    assert p
    lib.fftw_execute(c.c_void_p(p))
    lib.fftw_destroy_plan(c.c_void_p(p))

def match(ref,y):
    # Four-second pieces. Lag from phase agreement across 300 to 4500 Hz.
    n=131072
    def fft(x):
        z=(c.c_double*(2*n))()
        for i in range(len(x)//4): z[2*i]=sum(x[4*i:4*i+4])
        transform(z,-1)
        return z
    a,b=fft(ref),fft(y)
    z=(c.c_double*(2*n))()
    for i in range(n*300//12000,n*4500//12000):
        j=2*i
        v=complex(b[j],b[j+1])*complex(a[j],-a[j+1])
        v/=max(1,abs(v))
        z[j]=v.real
        z[j+1]=v.imag
    transform(z,1)
    # Search for at most four seconds of lead-in. No lag hints from video.
    power=[z[2*i]**2+z[2*i+1]**2 for i in range(n)]
    return power[:48000],max(1,statistics.mean(power[60000:96000]))

def peak(curve,window):
    power,floor=curve
    idx=max(window,key=power.__getitem__)
    return round(idx/12,2),round(sqrt(power[idx]/floor),1)

def sound(samples):
    assert 16*48000<=len(samples)<=20*48000
    curves=[]
    for sec in (0,4,8,12):
        i=sec*48000
        curves.append(match(song[i:i+192000],samples[i:i+384000]))
    hits=[peak(c,range(48000)) for c in curves]
    # The third passage repeats two seconds later. Use three independent
    # audio peaks to resolve one alias. Keep the same noise threshold.
    anchor=statistics.median(t for t,z in hits)
    if sum(z>8 and abs(t-anchor)<10 for t,z in hits)==3:
        print('Independent audio peaks',hits)
        i=round(anchor*12)
        hits=[peak(c,range(max(0,i-119),min(48000,i+120))) for c in curves]
    print('Glass Tide audio lags ms and peak/background ratios',hits,flush=True)
    return hits

def visual(clip):
    def frames(crop,*src):
        by=sp.check_output(['ffmpeg','-v','error','-nostdin',*src,'-an','-vf',crop+'scale=9:18:flags=area','-pix_fmt','gray','-fps_mode','passthrough','-f','rawvideo','pipe:1'])
        return [by[i:i+162] for i in range(0,len(by),162)]
    ref=frames('','-f','rawvideo','-pix_fmt','bgr0','-s','180x360','-framerate','60','-i','out/glow.bgr')
    obs=frames('crop=148:300:100:280,','-i',str(clip))
    assert len(ref)==960 and len(obs)>=480
    hits=[]
    for sec in (1,5,9,13):
        start=sec*30
        strength,k=m['compare'](ref[2*start:2*start+120:2],obs[start:start+180])
        hits.append((round(k/20*1000/30,1),round(strength,3)))
    print('Afterglow video lags ms and scores',hits,flush=True)
    return hits

if __name__=='__main__':
    from random import Random
    rng=Random(37)
    noise=array('h',(rng.randrange(-140,141) for i in range(18*48000)))
    trial=noise[:]
    for i,v in enumerate(song):
        trial[i+50000]+=int(.08*(v-(song[i-14] if i>=14 else 0)))
    assert all(abs(t-1041.67)<2 and z>8 for t,z in sound(trial))
    assert not any(z>8 for t,z in sound(noise))
    visual(Path('evidence/private-prism2-phone.webm'))
