import struct,binascii
from pathlib import Path
PAGE=4096
def padded(data, alignment):
    return data + bytes(-len(data) % alignment)


def empty_ramdisk():
    # One newc trailer and a gzip stored block. No timestamps, tools or files.
    fields = [0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 11, 0]
    raw = padded(b"070701" + b"".join(b"%08x" % n for n in fields) + b"TRAILER!!!\0", 512)
    n = len(raw)
    return (bytes.fromhex("1f8b08000000000000ff01") + struct.pack("<HH", n, n ^ 65535) +
            raw + struct.pack("<II", binascii.crc32(raw), n))


def boot_image(kernel):
    ramdisk = empty_ramdisk()
    header = struct.pack("<8s9I", b"ANDROID!", len(kernel), len(ramdisk), 0, 1584, 0, 0, 0, 0, 4)
    # Entire command line and v4 signature_size are zero.
    return padded(header, PAGE) + padded(kernel, PAGE) + padded(ramdisk, PAGE)


Path('out/boot.img').write_bytes(boot_image(Path('out/Image').read_bytes()))
