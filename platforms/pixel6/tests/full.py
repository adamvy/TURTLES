        data=m.memory(vm+0x160000,arena)
        record=struct.unpack_from('<16Q',data,data.index(struct.pack('<Q',822169341)))
        print("full",record)
        paired=os.getenv("TREE_MODE")=="pairs"
        if paired: assert record[6:15:2]==(5144,)*5
        for address in record[1:3]:
            buf=m.memory(address,4096)
            size=buf.index(struct.pack("<II",2853897214,3596551104))+8
            sites=buf[:size].count(struct.pack('<I',3594453024))
            print("native bytes / handler sites",size,sites)
            if address==record[1]:assert sites==(5 if paired else 1)
        blob=bytearray(1763971)
        for i in range(14):
            struct.pack_into('<I',blob,131072*i,i+73)
            struct.pack_into('<I',blob,min(131072*(i+1),1763968)-4,4294967295-i)
        blob[-3:]=bytes([17,29,255])
        assert data.count(blob)==2
        print("both 1,763,971-byte buffers match")
