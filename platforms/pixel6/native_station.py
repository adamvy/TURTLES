"""One native station trial. No host EAPOL processing, no credential logging."""
import os, resource, time
from station_target import current_peer, station_name
from station_probe import start

def run(send,walk=False):
    resource.setrlimit(resource.RLIMIT_CORE,(0,0))
    seq=2
    def ask(tag, data, expected=None):
        nonlocal seq
        seq+=1
        t=time.monotonic()
        status,reply=send(seq,data)
        if status or not reply.endswith(b'\nt0> '):
            raise RuntimeError('Station rejected '+tag)
        result=reply[:-5]
        if result==b'bye' and tag=='stop': return
        if not result.isdigit() or len(result)>10: raise RuntimeError('Invalid station status')
        value=int(result)
        print(tag,value,round((time.monotonic()-t)*1000,1),'ms',flush=True)
        if expected is not None and value!=expected: raise RuntimeError('Stopped at '+tag)
        time.sleep(.18)
        return value

    peer=current_peer()
    for word,val in (('profile',11),('gates',255),('hold',1),('bind',7),('streams',7),('vars',21388)):
        ask(word,b'.'+word.encode(),val)
    for offset in (0,48):
        ask('entropy',bytes([0,offset])+os.urandom(48),offset+48)
    local=bytearray(os.urandom(6))
    local[0]=local[0]&252|2
    ask('identity',bytes([0,96])+os.urandom(32)+local+peer,128)
    ssid=station_name()
    ask('network',bytes([0,1])+ssid,1)
    target,confirm=start(bytes(local))
    ask('nonce',bytes([0,2])+os.urandom(32)+target[:8],1)
    if current_peer()!=peer: raise RuntimeError('Station changed')
    # Two fixed binary records sent directly to this RAM session only.
    secret=bytearray(station_name(ssid))
    try:
        size=len(secret)
        secret.extend(bytes(63-size))
        ask('provision',bytes([0,3])+secret[:32],2)
        duration=ask('PBKDF2_us',bytes([0,4])+secret[32:]+bytes([size]))
    finally:
        secret[:]=bytes(len(secret))
    if not duration: raise RuntimeError('Profile unavailable')
    if walk:
        ask('release',b'.walk',1)
        return lambda: observe(confirm)
    status=ask('firmware',b'.firmware')
    seen,received,replied=confirm()
    print('Wi-Fi neighbor',seen,'ICMP in',received,'out',replied,flush=True)
    remaining=ask('arena_free',b'.free')
    auth=ask('handshake_us',b'.authUs')
    rtt=ask('rtt_us' if status==171 else 'step',b'.rc')
    ask('stop',b'')
    if status!=171 or not seen or min(received,replied)<6 or not auth or not rtt:
        raise RuntimeError('Station completion unconfirmed')
    print('Native station PASS',flush=True)

def observe(confirm):
    from giraffe import registry
    start=time.monotonic()
    while list(registry()) and time.monotonic()-start<4: time.sleep(.1)
    if list(registry()): raise RuntimeError('USB still present')
    print('USB absent. Safe to unplug now. Reconnect in 45 seconds.',flush=True)
    previous=0
    while time.monotonic()-start<60:
        if list(registry()): raise RuntimeError('USB reattached')
        neighbor,x,y=confirm()
        if x!=previous:
            print('Wi-Fi neighbor',neighbor,'ICMP in',x,'out',y,'after',round(time.monotonic()-start,2),'s',flush=True)
            if not neighbor or x!=previous+1 or y!=x: raise RuntimeError('Unattributed ICMP activity')
            previous=x
            if x==10:
                print('Native station PASS with USB absent',flush=True)
                return
        time.sleep(.25)
    raise RuntimeError('Mobile sample incomplete')
