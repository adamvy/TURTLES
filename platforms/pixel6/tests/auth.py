"""Synthetic only. No filesystem or wireless input."""
import hashlib,hmac
import station_auth as a
local=bytes([2,1,2,3,4,5])
peer=bytes([4,1,2,3,4,5])
a.current_peer=lambda:peer
a.station_name=lambda s:b'password' if s==b'IEEE' else None
a.os.urandom=lambda n:bytes([3])*n
request=b'TK01'+bytes([2])+bytes(range(8))+bytes([4])*32+local+peer+bytes(7)
for i in (0,4,45,52,63):
    bad=bytearray(request)
    bad[i]=255
    try: a.respond(bytes(bad),b'IEEE',peer,local)
    except ValueError: pass
    else: raise AssertionError('bad challenge')
state,reply=a.respond(request,b'IEEE',peer,local)
pmk=bytes.fromhex('f42c6fc52df0ebef9ebb4b90b38a5f902e83fe1b135a70e23aed762e9710a12e')
ctx=b'Pairwise key expansion\0'+local+peer+bytes([3])*32+bytes([4])*32+b'\0'
kck=hmac.new(pmk,ctx,hashlib.sha1).digest()[:16]
wire=bytes.fromhex('0203007502010a0000')+bytes(range(8))+bytes([3])*32+bytes(49)+b'\x16'+a.RSN
assert len(wire)==121 and reply==b'TK02'+bytes([3])*32+hmac.new(kck,wire,hashlib.sha1).digest()[:16]+bytes(12)
print('Synthetic WPA2-CCMP M2 PASS, five malformed challenges rejected')

kek=bytes(range(16))
sample=bytes.fromhex('00112233445566778899aabbccddeeff')
wrapped=bytes.fromhex('1fa68b0a8112b447aef34bd8fb5a7b829d3e862371d2cfe5')
assert a.wrap_cipher(kek,wrapped)==sample and a.wrap_cipher(kek,sample,True)==wrapped
try: a.wrap_cipher(kek,bytes(24))
except ValueError: pass
else: raise AssertionError('Incorrect integrity accepted')
print('EVP RFC 3394 test vector and integrity PASS')
ptk=state[3]
assert ptk[:16]==kck
plain=a.RSN+b'\xdd\x16\x00\x0f\xac\x01\x01\x00'+bytes([7])*16+b'\xdd\0'
cipher=a.wrap_cipher(ptk[16:32],plain,True)
hdr=bytes.fromhex('020300970213ca0010')+bytes([5])*8+bytes([4])*32+bytes(32)
raw=hdr+bytes(16)+bytes([0,len(cipher)])+cipher
m3=hdr+hmac.digest(kck,raw,'sha1')[:16]+raw[97:]
full=a.RSN+m3
parts=[b'TK03'+bytes([j,22,0,len(full)])+full[j*56:j*56+56].ljust(56,b'\0') for j in range(4)]
stream=iter(parts[1:])
answer=a.receive(state,parts[0],lambda:next(stream))
wire4=bytes.fromhex('0203005f02030a0000')+bytes([5])*8+bytes(82)
assert answer==b'TK04'+hmac.digest(kck,wire4,'sha1')[:16]+ptk[32:]+b'\1'+bytes([7])*16+bytes(11)
for i in (0,3,5,10,21,71,83,98,110):
    bad=bytearray(m3)
    bad[i]^=1
    try: a.finish(state,a.RSN,bytes(bad))
    except ValueError: pass
    else: raise AssertionError('invalid M3')
for bad in (a.RSN,plain+plain,bytes(48),plain[:-8],plain[22:],plain[:29]+b'\1'+plain[30:]):
    try: a.group_key(bad,a.RSN)
    except ValueError: pass
    else: raise AssertionError('invalid GTK')
print('Synthetic M3 integrity, GTK and M4 PASS, fifteen malformed cases rejected')

