"""Local QEMU/TCG only. No guest OS, USB passthrough, NIC or disks."""
import json
import os
import re
import selectors
import socket
import subprocess
import sys
import time
from pathlib import Path
import struct

QEMU = os.environ.get("QEMU", "qemu-system-aarch64")


class Machine:
    def __init__(self, folder, args, fds=()):
        self.fds=fds
        self.folder = folder
        self.args = [QEMU, "-accel", "tcg", "-nodefaults", "-display", "none", "-nic", "none",
                     "-cpu", "cortex-a53", "-smp", "1", "-qmp", "stdio", "-S", *args]

    def __enter__(self):
        self.proc = subprocess.Popen(self.args, cwd=self.folder, stdin=subprocess.PIPE,
                                     stdout=subprocess.PIPE, bufsize=0, pass_fds=self.fds)
        self.wait = selectors.DefaultSelector()
        self.wait.register(self.proc.stdout, selectors.EVENT_READ)
        self.buf = b""
        try:
            self.read()
            self.qmp("qmp_capabilities")
            return self
        except BaseException:
            self.close()
            raise

    def read(self):
        while b"\n" not in self.buf:
            if not self.wait.select(8):
                raise TimeoutError("QMP read timed out")
            data = os.read(self.proc.stdout.fileno(), 65536)
            if not data:
                raise RuntimeError("QEMU stopped")
            self.buf += data
        line, self.buf = self.buf.split(b"\n",1)
        return json.loads(line)

    def qmp(self, command, **args):
        self.proc.stdin.write(json.dumps(dict(execute=command, arguments=args)).encode()+b"\n")
        while True:
            response=self.read()
            if "return" in response:
                return response["return"]
            if "error" in response:
                raise RuntimeError(response["error"])

    def memory(self, addr, size):
        self.qmp("pmemsave", val=addr, size=size, filename="dump.raw")
        raw = (self.folder/"dump.raw").read_bytes()
        if len(raw)!=size:
            raise RuntimeError("short QEMU memory dump")
        return raw

    def until_parked(self, park, trap, timeout=25):
        deadline = time.monotonic()+timeout
        self.qmp("cont")
        while time.monotonic()<deadline:
            time.sleep(.03)
            state=self.qmp("human-monitor-command",**{"command-line":"info registers"})
            pc=int(re.search(r"PC=([0-9a-fA-F]+)",state)[1],16)
            if pc == park+4 or pc == trap+4:
                self.qmp("stop")
                return pc
        raise TimeoutError(state[:800])

    def close(self):
        if self.proc.poll() is None:
            try:
                self.qmp("quit")
            except (OSError, RuntimeError, TimeoutError):
                self.proc.terminate()
        try:
            self.proc.wait(timeout=3)
        except subprocess.TimeoutExpired:
            self.proc.kill()
            self.proc.wait()
        self.wait.close()
        self.proc.stdout.close()
        self.proc.stdin.close()

    def __exit__(self,*exc):
        self.close()


def loader(name, address, cpu=False):
    return ["-device",f"loader,file={name},addr={address:#x},force-raw=on"+(",cpu-num=0" if cpu else "")]


out=Path('out').resolve()
symbols=json.loads((out/'symbols.json').read_text())
boot=(out/'boot.img').read_bytes()
magic,n=struct.unpack_from('<8sI',boot)
assert magic==b'ANDROID!'
image=boot[4096:4096+n]
payload=(out/'payload.bin').read_bytes()
assert 0xc01000<=len(image)<=0x1000000 and image[4096:4096+len(payload)]==payload
assert not image[4096+len(payload):0xc01000].strip(b'\0')
assert struct.unpack_from('<II6QII',image)==(0x14000010,0,0,len(image),10,0,0,0,0x644d5241,0)
terminal=os.getenv('TERMINAL')
if terminal:
    # Force a VM exit or a synchronous BRK at the final success instruction.
    i=symbols['vm_fix_table']-8
    assert struct.unpack_from('<I',payload,i)[0]==0xd2800540
    # Abort case uses an unaligned exclusive load from this local RAM copy.
    code={'vm':struct.pack('<I',0x14000000+((symbols['vm_failed']-i)//4)),
          'sync':struct.pack('<I',0xd4200000),'abort':struct.pack('<II',0x30000000,0xc85f7c00)}[terminal]
    image=image[:4096+i]+code+image[4096+i+len(code):]
(out/'candidate').write_bytes(image)
for el,base in [(1,0x80000000),(2,0x82000000)]:
    dtb=0x88000000
    vm=base+4096
    fw=(out/'fw').read_bytes()+struct.pack('<3Q',dtb,base,0x3c1|(el<<2))
    (out/'test-fw').write_bytes(fw)
    # Minimal empty root, FDT_END and an external guard.
    header=struct.pack('>10I',0xd00dfeed,72,56,72,40,17,16,0,0,16)
    blob=header+bytes(16)+struct.pack('>4I',1,0,2,9)+b'G'*24
    if os.getenv('BOARD'):
        import tree as fixture
        blob=fixture.blob() if os.getenv('BOARD')=='sample' else Path(os.getenv('BOARD')).read_bytes()
    (out/'tree').write_bytes(blob)
    args=['-machine','none','-m','4G']+loader('test-fw',0x1000000,True)+loader('candidate',base)+loader('tree',dtb)
    if os.getenv('SCREEN'):
        from screen import attach
        args+=attach(out,loader)
    start=vm+symbols["arena"]
    capacity=symbols["arena_limit"]-symbols["arena"]
    failure='prim_halt_vm' if os.getenv('EXPECT_HALT') else os.getenv('EXPECT_ERROR')
    halt=vm+symbols[failure] if failure else 0
    trace=f'{start:#x}+{capacity:#x}'+(f',{halt:#x}+4' if halt else '')
    args+=['-d','in_asm','-dfilter',trace,'-D','jit.log']
    with Machine(out,args) as m:
        park=vm+symbols['park']
        pc=m.until_parked(park,base+image.index(bytes.fromhex('7f2003d5')),5)
        assert struct.unpack('<Q',m.memory(vm+0x5a000,8))[0]&4101 == 4101
        root=struct.unpack('<512Q',m.memory(vm+0x50000,4096))
        assert root[:2]==(0x60000000000401,0x60000040000401)
        assert root[2:4]==(vm+0x51003,vm+0x52003) and not any(root[4:])
        l2=struct.unpack('<1024Q',m.memory(vm+0x51000,8192))
        l3=struct.unpack('<1024Q',m.memory(vm+0x53000,8192))
        for i,d in enumerate(l2):
            pos=i-(base-0x80000000)//2097152
            want=0x60000000000401+0x80000000+i*2097152
            if pos in (0,6): want=vm+0x53003+(pos//6)*4096
            if 1<=pos<=5: want=base+pos*2097152+0x705
            assert d==want,(i,hex(d),hex(want))
        for i,d in enumerate(l3):
            page=i if i<512 else i+2560
            attr=0x707 if page<=3072 else 0x60000000000403
            if b"1 :sharedBoot" in payload and 353<=page<512: attr=0x6000000000070b
            if 81<=page<86: attr=0x60000000000787
            assert d==base+4096*page+attr,(i,hex(d))
        assert m.memory(dtb,len(blob))==blob
        state=m.qmp('human-monitor-command',**{'command-line':'info registers'})
        def reg(n):
            return int(re.search(f'X{n}=([0-9a-fA-F]+)',state)[1],16)
        arena=reg(23)-start
        assert 0 <= arena <= capacity and arena % 8 == 0
        result,tree=struct.unpack('<QQ',m.memory(vm+symbols['result'],16))
        if len(image)==0xc01000+24556:
            raw=image[-24556:]
            lines=(x.split(b"#")[0] for x in raw.replace(b"\r",b"").split(b"\n"))
            ref=b"".join(x+b"\0" for x in lines if x).ljust(21388,b"\0")
            data=m.memory(start,arena)
            assert len(ref)==21388 and data.count(ref)==2
            (out/"row.pack").write_bytes(data[data.index(ref):data.index(ref)+len(ref)])
        expected=42
        if halt: expected=0
        if result==42:
            assert reg(18)==0 and int(re.search(r'SP=([0-9a-fA-F]+)',state)[1],16)==0
        if terminal:
            expected=0
            addr,=struct.unpack('<Q',m.memory(base+1024,8))
            v={'vm':11,'sync':22,'abort':33}[terminal]
            assert struct.unpack('<12Q',m.memory(addr,96))==(0,0,0,0,0,v,v,0,0,v,v,0)
            assert m.memory(vm+8,8)==bytes(8)
            print('terminal',terminal,'PASS')
        if os.getenv('SCREEN'):
            from screen import verify
            expected=verify(m)
        assert pc==park+4 and result==expected and tree==dtb,(hex(pc),result,hex(tree),m.qmp('human-monitor-command',**{'command-line':'info registers'}))
    jit=(out/'jit.log').read_text()
    assert '0x' in jit and not re.search(r'\bw?sp\b',jit,re.I)
    if halt:
        assert f'{halt:#x}:' in jit
        print(f'EL{el} {failure} PASS')
        continue
    print(f'EL{el} {base:#x} packed entry, FDT handoff, interpreted + compiled 42, native trace PASS, result {result}, arena {arena} B')
