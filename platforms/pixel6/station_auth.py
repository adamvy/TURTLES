"""Single live WPA2-PSK/CCMP challenge. No passphrase, PMK, KCK or KEK leaves this helper."""
import hashlib, hmac, os, struct
from station_target import current_peer, station_name
RSN=bytes.fromhex('30140100000fac040100000fac040100000fac020000')

def derive(pmk, peer, local, anonce, snonce):
    context=b'Pairwise key expansion\0'+b''.join(sorted([peer,local])+sorted([anonce,snonce]))
    return b''.join(hmac.digest(pmk,context+bytes([i]),'sha1') for i in range(3))[:48]

def message2(kck, version, replay, snonce):
    packet=struct.pack('!BBHBHH',version,3,95+len(RSN),2,266,0)
    packet+=replay+snonce+bytes(48)+struct.pack('!H',len(RSN))+RSN
    return hmac.digest(kck,packet,'sha1')[:16]

def respond(record,ssid,peer,local):
    if (len(record)!=64 or record[:4]!=b'TK01' or record[4] not in (1,2)
            or record[45:]!=local+peer+bytes(7) or not any(record[13:45])
            or local[0]&3!=2 or current_peer()!=peer):
        raise ValueError('Station mismatch')
    snonce=os.urandom(32)
    pmk=hashlib.pbkdf2_hmac('sha1',station_name(ssid),ssid,4096,32)
    ptk=derive(pmk,peer,local,record[13:45],snonce)
    state=record[4],record[5:13],record[13:45],ptk
    return state,b'TK02'+snonce+message2(ptk[:16],record[4],record[5:13],snonce)+bytes(12)

def wrap_cipher(key, data, encrypt=False):
    """RFC 3394 via the system OpenSSL EVP interface. Encryption for fixtures only."""
    import ctypes as c
    if len(key)!=16 or len(data)%8 or not (16 if encrypt else 24)<=len(data)<=512:
        raise ValueError('Invalid key data size')
    lib=c.CDLL('libcrypto.so.3')
    ptr,num=c.c_void_p,c.c_int
    def bind(name,result,*args):
        f=getattr(lib,'EVP_'+name)
        f.argtypes=args
        f.restype=result
        return f
    ctx=bind('CIPHER_CTX_new',ptr)()
    if not ctx: raise MemoryError
    try:
        bind('CIPHER_CTX_set_flags',None,ptr,num)(ctx,1)
        alg=bind('aes_128_wrap',ptr)()
        init=bind('CipherInit_ex',num,ptr,ptr,ptr,ptr,ptr,num)
        update=bind('CipherUpdate',num,ptr,ptr,ptr,ptr,num)
        finish=bind('CipherFinal_ex',num,ptr,ptr,ptr)
        buf=c.create_string_buffer(len(data)+32)
        n,m=num(),num()
        if (not alg or init(ctx,alg,None,key,None,encrypt)!=1 or
            update(ctx,buf,c.byref(n),data,len(data))!=1 or
            finish(ctx,c.byref(buf,n.value),c.byref(m))!=1 or
            n.value+m.value!=len(data)+(8 if encrypt else -8)):
            raise ValueError('Key data integrity')
        return buf.raw[:n.value+m.value]
    finally:
        bind('CIPHER_CTX_free',None,ptr)(ctx)

def group_key(plain,rsn):
    at=0
    seen=False
    gtk=None
    while at<len(plain):
        if plain[at]==221 and not any(plain[at+1:]): break
        if at+2>len(plain): raise ValueError('Truncated IE')
        end=at+2+plain[at+1]
        if end>len(plain): raise ValueError('IE length')
        item=plain[at:end]
        if item[0]==48:
            if seen or item!=rsn: raise ValueError('RSN mismatch')
            seen=True
        elif item[:6]==b'\xdd\x16\x00\x0f\xac\x01':
            if gtk or item[6]&0xf8 or item[7] or item[6]&3 not in (1,2):
                raise ValueError('Invalid GTK')
            gtk=bytes([item[6]&3])+item[8:]
        elif item[:5]==b'\xdd'+item[1:2]+b'\x00\x0f\xac':
            raise ValueError('Unsupported KDE')
        at=end
    if not seen or not gtk: raise ValueError('Missing RSN or GTK')
    return gtk
def finish(state, rsn, wire):
    version,replay,anonce,ptk=state
    if (len(wire)<123 or wire[:2]!=bytes([version,3]) or
            int.from_bytes(wire[2:4],'big')!=len(wire)-4 or
            wire[4:9]!=bytes.fromhex('0213ca0010') or wire[9:17]<=replay or
            wire[17:49]!=anonce or any(wire[71:81]) or
            int.from_bytes(wire[97:99],'big')!=len(wire)-99):
        raise ValueError('M3 fields')
    expected=hmac.digest(ptk[:16],wire[:81]+bytes(16)+wire[97:],'sha1')[:16]
    if not hmac.compare_digest(expected,wire[81:97]):
        raise ValueError('M3 MIC')
    if len(rsn) not in (22,28) or rsn[0]!=48 or rsn[1]!=len(rsn)-2 or rsn[2:20]!=RSN[2:20] or rsn[20]&64:
        raise ValueError('RSN profile')
    gtk=group_key(wrap_cipher(ptk[16:32],wire[99:]),rsn)
    m4=bytes([version,3,0,95,2,3,10,0,0])+wire[9:17]+bytes(82)
    mic=hmac.digest(ptk[:16],m4,'sha1')[:16]
    return b'TK04'+mic+ptk[32:48]+gtk+bytes(11)

def receive(state,first,read):
    size=int.from_bytes(first[6:8],'big')
    n=first[5]
    if not state or n not in (22,28) or not 123+n<=size<=512:
        raise ValueError('M3 envelope')
    chunks=[]
    for j in range((size+55)//56):
        packet=read() if j else first
        if len(packet)!=64 or packet[:5]!=b'TK03'+bytes([j]) or packet[5:8]!=first[5:8]:
            raise ValueError('M3 fragment')
        chunks.append(packet[8:])
    data=b''.join(chunks)
    if any(data[size:]): raise ValueError('M3 padding')
    return finish(state,data[:n],data[n:size])

