"""Use the existing RAM-only emulator and original independent frame/PCM hashes."""
from pathlib import Path
from subprocess import run
p=Path('out/cue')
p.mkdir(exist_ok=True)
def make(name,src,*changes):
    s=Path(src).read_text()
    for a,b in changes:
        assert a in s,a
        s=s.replace(a,b)
    (p/name).write_text(s)
make('pcm.t0','tests/pcm-path.t0',('2048 4 vector','4352 4 vector'),('7168 testIPC','16384 testIPC'))
make('clock.t0','tests/clock.t0',('768000 4 heard','770400 4 heard'),
     ('&recordScene pumpConcert','songStep'),('1920 =','1926 ='),('1921 0','1927 0'),
     ('testHeader testRing playhead 0 resetConcert','primeTest'),('3069952','3079552'))
make('clock-check.py','tests/clock-check.py',
     ('sound=hashlib.sha256(m.memory(base+536870912,3072000))',
      "assert not any(m.memory(base+536870912,9600))\n    sound=hashlib.sha256(m.memory(base+536870912+9600,3072000))"))
make('run.sh','tests/avsync.sh',('out/avsync','out/cue'),('tests/pcm-path.t0','out/cue/pcm.t0'),
     ('tests/clock.t0','out/cue/clock.t0'),('tests/clock-check.py','out/cue/clock-check.py'),
     ('cat tests/gate.t0','cat cue.t0 tests/cue.t0'),
     ('2 @ 20 = & firstState 3 @ 140 = & firstState 4 @ 120 =',
      '2 @ 800 = & firstState 3 @ 768000 = & firstState 4 @ 960 ='))
run(['bash',str(p/'run.sh')],check=True)
