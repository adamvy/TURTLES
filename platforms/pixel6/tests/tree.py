"""Synthetic, stock-shaped GS101 FDT v17, not data from a phone."""
from struct import pack

FB = 0xfac00000
DMA = 0x1c0b0000
DECON = 0x1c300000
DTB = 0x88000000
LOAD = 0x80000000
SIZE = 1080 * 2400 * 4


def cells(*args):
    return pack(">" + "I"*len(args), *args)


def blob(board="google,GS101 Oriole", soc="google,GS101", sc=1, base=FB,
         step=4320, fmt="a8r8g8b8", mem=0x80000000, reserve=None, method="smc",
         simple=False, extra=None, dpp=DMA, abl=0x1000000, initrd=0x8a000000,
         dup=False, decon=DECON, disabled=False):
    struct = bytearray()
    names = bytearray()

    def word(i):
        struct.extend(cells(i))

    def put(s):
        struct.extend(s + bytes(-len(s) % 4))

    def node(name):
        word(1)
        put(name.encode()+b"\0")

    def prop(k, v):
        if isinstance(v, str):
            v = v.encode()+b"\0"
        elif isinstance(v, int):
            v = cells(v)
        struct.extend(cells(3, len(v), len(names)))
        names.extend(k.encode()+b"\0")
        put(v)

    def reg(address, size):
        prop("reg", pack(">QI" if sc == 1 else ">QQ", address, size))

    def close():
        word(2)

    node("")
    prop("#address-cells", 2)
    prop("#size-cells", sc)
    prop("compatible", board+"\0"+soc)
    if dup:
        prop("compatible", board+"\0"+soc)
    node("chosen")
    prop("linux,initrd-start", cells(0, initrd))
    prop("linux,initrd-end", cells(0, initrd+0x1000))
    if simple:
        node("framebuffer@fac00000")
        prop("compatible", "simple-framebuffer")
        prop("width", 1080)
        prop("height", 2400)
        prop("stride", step)
        prop("format", fmt)
        reg(base, SIZE)
        close()
    close()
    node("psci")
    prop("compatible", "arm,psci-1.0")
    prop("method", method)
    close()
    node("memory@80000000")
    prop("device_type", "memory")
    reg(LOAD, mem)
    close()
    node("reserved-memory")
    prop("#address-cells", 2)
    prop("#size-cells", sc)
    prop("ranges", b"")
    node("abl@f8800000")
    reg(0xf8800000, abl)
    close()
    if extra:
        node("debug_snapshot")
        node("debug")
        reg(*extra)
        close()
        close()
    close()
    node("drmdpp@1C0B0000")
    prop("compatible", "samsung,exynos-dpp")
    if disabled:
        prop("status", "disabled")
    reg(dpp, 0x1000)
    close()
    node("drmdecon@1C300000")
    prop("compatible", "samsung,exynos-decon")
    reg(decon, 0x6000)
    close()
    close()
    word(9)
    res = (pack(">QQ", *reserve) if reserve else b"") + bytes(16)
    off = 40+len(res)
    header = cells(0xd00dfeed, off+len(struct)+len(names), off, off+len(struct),
                   40, 17, 16, 0, len(names), len(struct))
    return header + res + struct + names
