"""Single lab attachment. Require matching registry properties and serial before bulk."""
import ctypes as c, os, struct, time, sys
if not __debug__: raise SystemExit('Use Python with assertions enabled')
if sys.argv[1:] not in ([],['--station'],['--walk'],['--console'],['--demo'],['--ip']): raise SystemExit('Use --console, --demo or --ip')
interactive=len(sys.argv)>1
from watch import devices, snapshot
linux=sys.platform=='linux'
if linux: from giraffe import registry
usb = c.CDLL('libusb-1.0.so.0' if linux else '/opt/homebrew/lib/libusb-1.0.dylib')
usb.libusb_get_bus_number.restype=c.c_uint8
usb.libusb_get_device_list.restype = c.c_ssize_t
usb.libusb_get_device_address.restype=c.c_uint8
descriptor=bytes([18,1,0,2,0,0,0,64,9,18,1,0,0,2,0,1,2,1])
def matching():
    if linux: return [d for d in registry() if d['USB Product Name']=='TURTLES T0' and d['USB Serial Number']=='T01']
    return [d for d in devices(snapshot()) if d['USB Product Name']=='TURTLES T0' and d['USB Serial Number']=='T01']
def frame(seq,op,data,status=0):
    return struct.pack('<2sBBIBB2x52s',b'T0',2,op,seq,len(data),status,data)
def transfer(ep,buf,timeout=1500):
    count=c.c_int()
    before=time.monotonic_ns()
    result=usb.libusb_bulk_transfer(h,ep,buf,64,c.byref(count),timeout)
    if not interactive: print("transfer",ep,(time.monotonic_ns()-before)/1e6,"ms",result,count.value,flush=True)
    assert result==0 and count.value==64,(ep,result,count.value)
def exchange(seq,op,data,expected,status=0):
    transfer(1,c.create_string_buffer(frame(seq,op,data)))
    buf=c.create_string_buffer(64)
    transfer(129,buf)
    assert buf.raw==frame(seq,op+128,expected,status),(seq,status)
    print("USB handshake",seq,status,flush=True)
assert not list(registry() if linux else devices(snapshot())) and usb.libusb_init(None)==0
start=time.monotonic()
while not (found:=matching()):
    assert time.monotonic()-start<105,'enumeration timeout'
    time.sleep(.03)
print('Enumeration after %.3f s'%(time.monotonic()-start),flush=True)
print(found,flush=True)
h=c.c_void_p()
listing=c.POINTER(c.c_void_p)()
previous=None
for tick in range(810):
    rows=matching()
    if not rows:
        if linux and tick<100: time.sleep(.015); continue
        raise RuntimeError('detached before claim')
    assert len(rows)==1
    row=rows[0]
    state=(row['kUSBCurrentConfiguration'],row['UsbExclusiveOwner'])
    if not tick or state!=previous: print(tick,state,flush=True)
    previous=state
    if state[0]!=1 or state[1]:
        time.sleep(.015)
        continue
    if linux:
        node=f"/dev/bus/usb/{row['bus']:03d}/{row['USB Address']:03d}"
        if not os.access(node,os.R_OK|os.W_OK):
            if tick>=100: raise PermissionError(node)
            time.sleep(.015)
            continue
        print('Local read/write verified',node,flush=True)
    count=usb.libusb_get_device_list(None,c.byref(listing))
    assert count>=0,('list',count)
    targets=[]
    for i in range(count):
        dev=c.c_void_p(listing[i])
        desc=c.create_string_buffer(18)
        if usb.libusb_get_device_descriptor(dev,desc)==0 and struct.unpack_from('<HH',desc,8)==(4617,1):
            assert desc.raw==descriptor,desc.raw.hex()
            assert usb.libusb_get_device_address(dev)==row['USB Address']
            if linux: assert usb.libusb_get_bus_number(dev)==row['bus']
            targets.append(dev)
    if targets:
        assert len(targets)==1 and len(matching())==1
        result=usb.libusb_open(targets[0],c.byref(h))
        usb.libusb_free_device_list(listing,1)
        print('listed after',tick,'open',result,flush=True)
        assert result==0 and h,('open',result)
        break
    usb.libusb_free_device_list(listing,1)
    time.sleep(.02)
else:
    raise RuntimeError('registry device absent from libusb list')
try:
    # The host already obtained both string descriptors during enumeration.
    now,=matching()
    assert now['USB Address']==row['USB Address'] and now['kUSBCurrentConfiguration']==1
    if linux: assert now['bus']==row['bus'] and not now['UsbExclusiveOwner']
    print('validated cached device descriptor, product, serial and address',now,flush=True)
    cfg=c.c_int()
    assert usb.libusb_get_configuration(h,c.byref(cfg))==0 and cfg.value==1
    result=usb.libusb_claim_interface(h,0)
    assert result==0,('claim',result)
    claimed=True
    print('claimed',flush=True)
    exchange(1,1,b'',b'T0/2 ECHO LINE\nt0> ')
    nonce=os.urandom(32)
    exchange(2,2,nonce,nonce)
    if interactive:
        import console
        station=sys.argv[1] in ('--station','--walk')
        def send(seq,data):
            packet=c.create_string_buffer(frame(seq,3,data),64)
            try:
                transfer(1,packet)
            finally:
                c.memset(packet,0,64)
            buf=c.create_string_buffer(64)
            transfer(129,buf,45000 if station and data==b".firmware" else 7000)
            n,status=buf.raw[8:10]
            payload=buf.raw[12:12+n]
            assert n<=52 and buf.raw==frame(seq,131,payload,status)
            return status,payload
        if sys.argv[1]=='--ip':
            import pingusb
            pingusb.run(send)
        elif station:
            import native_station
            post=native_station.run(send,sys.argv[1]=='--walk')
        else:
            console.run(send,sys.argv[1]=='--demo')
    else:
        exchange(3,3,b'37',b't0> ')
        exchange(4,3,b'notDefinedYet',b'error unknown word\nt0> ',1)
        exchange(5,3,b'5 + print',b'42\nt0> ')
        if os.environ.get('T0_TIMING')=='1':
            exchange(6,3,b'6 7 * print',b'42\nt0> ')
            transfer(1,c.create_string_buffer(frame(7,4,b'')))
            buf=c.create_string_buffer(64)
            transfer(129,buf)
            assert buf.raw==frame(7,132,buf.raw[12:])
            remaining,*us=struct.unpack('<13I',buf.raw[12:])
            assert remaining>0 and us==sorted(us) and us[-1]>0
            print('arena remaining',remaining,'elapsed us',us,flush=True)
        else:
            start=time.monotonic()
            print('Idle on the same claimed handle',flush=True)
            time.sleep(126)
            elapsed=time.monotonic()-start
            assert elapsed>125
            print('Idle seconds',elapsed,flush=True)
            exchange(6,3,b'6 7 * print',b'42\nt0> ')
            # Choose a fresh expression only after the idle round trip has passed.
            a,b=struct.unpack('<HH',os.urandom(4))
            line=f'{a} {b} + print'.encode()
            print('live input',line,flush=True)
            exchange(7,3,line,f'{a+b}\nt0> '.encode())
finally:
    if locals().get("claimed"):usb.libusb_release_interface(h,0)
    usb.libusb_close(h)
    usb.libusb_exit(None)

if locals().get('post'): post()
