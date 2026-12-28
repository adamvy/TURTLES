"""One host handle to the ARM fixture over private stdio. No physical USB."""
import os,struct,subprocess,sys,select,time
from pathlib import Path
Path('out').mkdir(exist_ok=True)
subprocess.run(['node','build.mjs','echo.t0','session.t0','tests/pipe.t0'],
               env=dict(os.environ,T0_PIPE_TEST='1'),check=True)
p=subprocess.Popen(['qemu-system-aarch64','-machine','virt','-cpu','cortex-a53','-accel','tcg',
    '-m','2G','-nodefaults','-nic','none','-display','none','-monitor','none','-serial','stdio',
    '-device','loader,file=out/pipe.bin,addr=0x80000000,cpu-num=0,force-raw=on'],
    bufsize=0,stdin=subprocess.PIPE,stdout=subprocess.PIPE)
def frame(seq,op,data,status=0):
    return struct.pack('<2sBBIBB2x52s',b'T0',2,op,seq,len(data),status,data)
def exchange(seq,op,data,answer,status=0,bad=False):
    request=frame(seq,op,data)
    if bad:
        request=request[:-1]+b'!'
    assert p.stdin.write(request)==64
    reply=b''
    while len(reply)<64:
        assert select.select([p.stdout],[],[],5)[0],('timeout',seq,reply)
        chunk=p.stdout.read(64-len(reply))
        assert chunk,('EOF',seq)
        reply+=chunk
    assert reply==frame(seq,op+128,answer,status),(seq,reply,answer)
    print(seq,op,status,repr(answer),flush=True)
try:
    exchange(1,1,b'',b'T0/2 ECHO LINE\nt0> ')
    nonce=os.urandom(32)
    exchange(2,2,nonce,nonce)
    exchange(3,3,b'37',b't0> ')
    exchange(3,3,b'37',b't0> ')
    exchange(3,3,b'38',b'',8)
    exchange(4,3,b'notDefinedYet',b'error unknown word\nt0> ',1)
    exchange(5,3,b'5 + print',b'42\nt0> ')
    start=time.monotonic()
    if '--quick' not in sys.argv:
        print('Idle on one handle',flush=True)
        assert not select.select([p.stdout],[],[],126)[0]
        assert time.monotonic()-start>125
    print('Idle seconds',time.monotonic()-start,flush=True)
    exchange(6,3,b'6 7 * print',b'42\nt0> ')
    exchange(7,3,b'print',b'error stack underflow\nt0> ',4)
    exchange(8,3,b'73',b'',7,True)
    exchange(8,3,b'17',b't0> ')
    exchange(9,3,b'9 + nope',b'error unknown word\nt0> ',1)
    exchange(10,3,b'2 * print',b'34\nt0> ')
    print('ARM pipe PASS',flush=True)
finally:
    p.terminate()
    p.wait(timeout=5)
