"""One bounded camera run. Video only on disk. No microphone data in logs."""
import re, os, time, resource, sys
from pathlib import Path
from array import array
import subprocess as sp
import avmeter

resource.setrlimit(resource.RLIMIT_CORE,(0,0))
os.umask(0o077)
assert __debug__
check=sys.argv[1:]==['--check']
control=sys.argv[1:]==['--control']
if control:
    clip=Path('evidence/private-prismcache-phone.webm')
    inputs=['-i',str(clip),'-f','lavfi','-i','amovie=out/tide.wav,pan=mono|c0=c0,volume=-36dB,adelay=41600S,apad=whole_len=931200']
    target=['-f','null','-']
    duration='19.4'
elif check:
    inputs=['-f','lavfi','-i','testsrc2=s=1920x1080:r=30','-f','lavfi','-i','anullsrc=r=48000:cl=mono']
    target=['-f','null','-']
    duration='1'
else:
    assert sys.argv[1:] in (['evidence/private-prismav'],['evidence/private-prismfit'],['evidence/private-prismair'])
    base=sys.argv[1]
    cam=os.environ['TURTLES_CAMERA']
    mic=os.environ['TURTLES_MIC']
    assert Path(cam).is_char_device()
    sources=sp.check_output(['pactl','list','short','sources'],text=True)
    assert sum(line.split()[1]==mic for line in sources.splitlines())==1
    clip=Path(base+'-phone.webm')
    assert not clip.exists()
    log=Path(base+'-records.log')
    for _ in range(1450):
        if log.exists() and '[16] t0>' in log.read_text():break
        time.sleep(.1)
    else: raise SystemExit('No playback request')
    time.sleep(9.75)
    assert '[15] t0>' not in log.read_text()
    inputs=['-thread_queue_size','48','-f','v4l2','-timestamps','abs','-input_format','mjpeg','-framerate','30','-video_size','1920x1080','-i',cam,
            '-thread_queue_size','160','-f','pulse','-sample_rate','48000','-channels','1','-fragment_size','1920','-i',mic]
    target=['-c:v','libvpx-vp9','-deadline','realtime','-cpu-used','6','-threads','4','-row-mt','1','-b:v','1800k','-pix_fmt','yuv420p',str(clip)]
    duration='19.4'
crop='' if control else 'crop=750:460:585:406,transpose=2,'
args=['ffmpeg','-nostdin','-nostats','-n','-copyts',*inputs,
      '-map','0:v','-an','-vf',crop+'settb=1/1000000,showinfo,setpts=PTS-STARTPTS,fps=30',
      '-t',duration,*target,'-map','1:a','-vn','-af','asettb=1/1000000,ashowinfo,asetpts=N/SR/TB',
      '-t',duration,'-c:a','pcm_s16le','-f','s16le','pipe:1']
start=time.time()
p=sp.run(args,stdout=sp.PIPE,stderr=sp.PIPE,timeout=25)
print('Capture duration',round(time.time()-start,3),'s, status',p.returncode,flush=True)
if p.returncode: raise SystemExit('Capture stopped')
pcm=array('h',p.stdout)
def stamps(kind):
    return [int(x) for x in re.findall(rb'Parsed_'+kind+rb'_\d+[^\n]*?\bn:\s*\d+\s+pts:\s*(-?\d+)',p.stderr)]
v,a=stamps(b'showinfo'),stamps(b'ashowinfo')
del p
print('Received timestamps',len(v),len(a),'and mono sample count',len(pcm),flush=True)
if check:
    assert len(v)>=30 and len(a)>=46 and not any(pcm) and len(pcm)==48000
    raise SystemExit
print('Nonzero sample counts per four seconds', [sum(x!=0 for x in pcm[i:i+192000]) for i in range(0,len(pcm),192000)])
hits=avmeter.sound(pcm)
del pcm
shots=avmeter.visual(clip)
assert v and a and (control or (abs(v[0]-start*1e6)<5e6 and abs(a[0]-start*1e6)<5e6))
base_ms=(a[0]-v[0])/1000
print('First audio minus first video timestamp ms',base_ms)
print('Input spans ms',(v[-1]-v[0])/1000,(a[-1]-a[0])/1000)
print('Apparent audio minus video ms', [round(t+base_ms-q,1) for (t,z),(q,s) in zip(hits,shots) if z>8 and s>.7])

lag=[t+base_ms-q for (t,z),(q,s) in zip(hits,shots) if z>8 and s>.7]
ok=len(lag)==4 and max(abs(d) for d in lag)<50 and max(t for t,z in hits)-min(t for t,z in hits)<10
if control:
    assert ok and max(abs(d) for d in lag)<1
    print('Known digital reference only. Timing control PASS')
else:
    print('All four acoustic sections matched within 50 ms',ok)
