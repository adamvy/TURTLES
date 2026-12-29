"""One host handle to the ARM fixture over private stdio. No physical USB."""
import os,struct,subprocess,sys,select,time
from pathlib import Path
Path('out').mkdir(exist_ok=True)
console_mode='--numeric' not in sys.argv
extra=['tests/console-panel.t0','console.t0'] if console_mode else []
subprocess.run(['sh','build.sh','echo.t0','session.t0',*extra,'tests/pipe.t0'],
               env=dict(os.environ,T0_PIPE_TEST='1',PACK_ONLY='1',T0_ASSET=''),check=True)
p=subprocess.Popen([os.getenv('QEMU','qemu-system-aarch64'),'-machine','virt','-cpu','cortex-a53','-accel','tcg',
    '-m','2G','-nodefaults','-nic','none','-display','none','-monitor','none','-serial','stdio',
    '-device','loader,file=out/Image,addr=0x80000000,cpu-num=0,force-raw=on'],
    bufsize=0,stdin=subprocess.PIPE,stdout=subprocess.PIPE)
def frame(seq,op,data,status=0):
    return struct.pack('<2sBBIBB2x52s',b'T0',2,op,seq,len(data),status,data)
def transfer(seq,op,data,bad=False):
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
    assert reply==frame(seq,op+128,reply[12:12+reply[8]],reply[9]),reply
    return reply[9],reply[12:12+reply[8]]
def exchange(seq,op,data,answer,status=0,bad=False):
    reply=transfer(seq,op,data,bad)
    assert reply==(status,answer),(seq,reply,answer)
    print(seq,op,status,repr(answer),flush=True)
try:
    exchange(1,1,b'',b'T0/2 ECHO LINE\nt0> ')
    nonce=os.urandom(32)
    exchange(2,2,nonce,nonce)
    if console_mode:
        if '--stress' in sys.argv:
            for i,line in enumerate([b'3 :labN',b'{ x | x labN * } ::labTimes',b'4 :labN'],3):
                exchange(i,3,line,b't0> ')
            exchange(6,3,b'14 labTimes print',b'42\nt0> ')
            def free(seq):
                status,data=transfer(seq,3,b'.free')
                assert status==0
                return int(data.splitlines()[0])
            before=free(7)
            start=time.monotonic()
            for seq in range(8,2056):
                assert transfer(seq,3,b'14 labTimes print')==(0,b'42\nt0> '),seq
            after=free(2056)
            print('2048 framed calls PASS, seconds',time.monotonic()-start,'stationary bytes',before-after)
            assert after==before
            start=time.monotonic()
            for i in range(2048):
                seq=2057+i
                if i%8==7:
                    assert transfer(seq,3,b'100 2 + labMissing')==(1,b'error unknown word\nt0> ')
                else:
                    line=f'{i} labTimes 2 - print'.encode()
                    assert transfer(seq,3,line)==(0,f'{3*i-2}\nt0> '.encode()),seq
                    if i%128==0:
                        assert transfer(seq,3,line)==(0,f'{3*i-2}\nt0> '.encode())
            end=free(4105)
            print('2048 mixed calls PASS, seconds',time.monotonic()-start,'stationary bytes',after-end)
            assert end==after
            exchange(4106,3,b'labN print',b'4\nt0> ')
            # A replayed push must execute exactly once. A new command
            # with the same ID must be rejected without changing the stack.
            exchange(4107,3,b'37',b't0> ')
            exchange(4107,3,b'37',b't0> ')
            exchange(4107,3,b'99',b'',8)
            exchange(4108,3,b'5 + print',b'42\nt0> ')
            exchange(4109,3,b'print',b'expected a result before output\nt0> ',4)
            sys.exit(0)
        sys.path.insert(0,str(Path.cwd()))
        import console
        console.run(lambda seq,data: transfer(seq,3,data),True)
        sys.exit(0)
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
