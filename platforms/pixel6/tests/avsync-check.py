def check_band(m,base):
    import struct
    last=struct.unpack('<64800I',m.memory(base+268435456+959*259200,259200))
    expected=bytearray(8)
    for i in range(0,len(last),180):
        expected.extend((bytes(720)+b''.join(struct.pack('<I',v|0xff000000)*4 for v in last[i:i+180])+bytes(720))*4)
    expected.extend(bytes(8))
    assert m.memory(base+541065216,len(expected))==expected
    print('Last scaled frame and both guards match the verified scene')
