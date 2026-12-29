        data=m.memory(vm+0x160000,arena)
        samples=struct.unpack_from('<24Q',data,data.index(struct.pack('<Q',513918144)))
        print("RAM",samples)
        assert samples[4:9:2]==(328,328,328) and all(samples[1:9]) and samples[20]==1
        print("code bytes",m.memory(samples[14],4096).index(struct.pack("<II",2853897214,3596551104))+8)
        # Fixture contains no USB device. The handoff must stop before controller access.
        expected=0
