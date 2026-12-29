def check_clock(m,base):
    import struct
    import hashlib
    frames,error,peak=struct.unpack('<QqQ',m.memory(base+540000000,24))
    print('presented',frames,'error',error,'peak transient arena',peak,flush=True)
    assert frames==960 and error==0
    digest=hashlib.sha256()
    for j in range(0,960,16):
        digest.update(m.memory(base+268435456+j*259200,16*259200))
    assert digest.hexdigest()=='624b0d48fd2aabb630a71c914184ab21be1c4a2101ac25349bdca146aa5dec29'
    print('frames',digest.hexdigest())
    sound=hashlib.sha256(m.memory(base+536870912,3072000)).hexdigest()
    assert sound=='c8aa7efb96f41ab35a19ceeebbaad5b5e8e0528ecf14cac289adc86e238faf35'
    print('PCM',sound)
