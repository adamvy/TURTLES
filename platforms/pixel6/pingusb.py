"""Ethernet-II in the 52-byte payload of an isolated T0 lab record."""
import os, struct, time

def checksum(b):
    b += bytes(len(b)%2)
    x=sum(v for v, in struct.iter_unpack('!H',b))
    while x>>16: x=(x&65535)+(x>>16)
    return struct.pack('!H',65535-x)

def run(send):
    seq=iter(range(3,21))
    def request(b,expected=0):
        t=time.monotonic()
        status,r=send(next(seq),b)
        print(b.hex(),'->',r.hex(),status,round(1000*(time.monotonic()-t),2),'ms',flush=True)
        assert status==expected
        return r
    def free():
        r=request(b'.free')
        assert r.endswith(b'\nt0> ')
        return int(r[:-5])
    start=free()
    a,b=bytes.fromhex('020000000001'),bytes.fromhex('020000000002')
    src,dst=bytes([192,0,2,1]),bytes([192,0,2,2])
    arp=bytes.fromhex('080600010800060400')
    assert request(b'\xff'*6+a+arp+b'\x01'+a+src+bytes(6)+dst)==a+b+arp+b'\x02'+b+dst+a+src
    ident=os.urandom(2)
    for i in range(1,9):
        body=ident+struct.pack('!H',i)+os.urandom(9+i%2)
        icmp=b'\x08\0\0\0'+body
        h=struct.pack('!BBHHHBBH',69,0,20+len(icmp),i,16384,54,1,0)+src+dst
        packet=b+a+b'\x08\0'+h[:10]+checksum(h)+h[12:]+icmp[:2]+checksum(icmp)+body
        if i==2: assert request(packet[:-1]+bytes([packet[-1]^1]),1)==b''
        r=request(packet)
        assert len(r)==len(packet) and r[:14]==a+b+b'\x08\0'
        assert r[14:24]==struct.pack('!BBHHHBB',69,0,len(r)-14,0,16384,64,1)
        assert r[26:36]==dst+src+b'\0\0' and r[38:]==body
        assert checksum(r[14:34])==checksum(r[34:])==bytes(2)
    assert request(b'.count')==b'8\nt0> '
    time.sleep(4)
    end=free()
    print('ARP, checksum drop and 8 ICMP replies verified. Arena',start,end,start-end)
    assert request(b'')==b'bye\nt0> '
