# Inserted inside the isolated ARM fixture while its VM is parked.
        ram=m.memory(vm+0x160000,arena)
        def record(marker,n):
            return struct.unpack_from(f"<{n}Q",ram,ram.index(struct.pack("<Q",marker)))
        stats=record(198230471,32)
        sizes=record(345123567,9)
        tr=record(845276381,16)
        print("stats",stats)
        print("sizes",sizes)
        print("tree",tr)
        mode=os.environ["TREE_MODE"]
        assert tr[4:8]==(56,25,28,56) and tr[10]==206
        assert tr[1:4]==((64,16,32) if mode in ("tree","loop") else (64,64,80))
        print("copy bytes",m.memory(stats[23],2048).index(struct.pack("<II",2853897214,3596551104))+8)
        if mode!="loop": assert sizes[1:5]==((104,136,8296,32872) if mode=="control" else (104,)*4)
        for ix,sites in zip((8,9,11,12),(0,1,3,0) if mode in ("tree","loop") else (1,1,6,1)):
            buf=m.memory(tr[ix],1024)
            end=buf.index(struct.pack("<II",2853897214,3596551104))+8
            actual=buf[:end].count(struct.pack("<I",3594453024))
            assert actual==sites,(ix,actual,sites)
            print("native bytes / handler sites",ix,end,actual)
        lp=record(547344594,32)
        print("loop",lp)
        for ix in (1,2,5):
            buf=m.memory(lp[ix],2048)
            print("body bytes",ix,buf.index(struct.pack("<II",2853897214,3596551104))+8)
        if mode=="loop":
            assert sizes[1:5]==(40,)*4 and lp[28:]==(32,)*4
            assert lp[26]==32 and lp[27]>32
            assert stats[8:9]+stats[12:13]+stats[18:19]==(32,)*3
            assert lp[7:26:4]==(48,)*5
