set -eu
unset T0_ASSET
dir=out/copy-test
mkdir -p "$dir"/tests
cp build.* pack.py entry.S prelude.t0 memory.t0 handoff.t0 main.t0 cpu-linux.sh "$dir/"
cp -r src "$dir/"
cp tests/{cpu.py,copy-loop.t0,tree.py,screen.py,enter.S} "$dir/tests/"
cd "$dir"
sed -i 's@\.\./\.\./work@../../../../work@g' cpu-linux.sh build.sh
sed -i '/^        expected=42/i\        ram=m.memory(vm+0x160000,arena)\n        offset=ram.index(struct.pack("<Q",198230471))\n        stats=struct.unpack_from("<25Q",ram,offset)\n        print("copy stats",stats)\n        (out/"for-code").write_bytes(m.memory(stats[24],192))' tests/cpu.py
bash cpu-linux.sh tests/copy-loop.t0
