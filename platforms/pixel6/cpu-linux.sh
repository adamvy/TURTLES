set -eu
# Standalone builds can use a local QEMU and the LLVM tools on PATH.
if [ -n "${QEMU:-}" ]; then exec bash build.sh "$@"; fi
PACK_ONLY=1 sh build.sh "$@"
d=../../work/mode-test
mkdir -p "$d/out" "$d/tests"
cp out/{boot.img,Image,payload.bin,*.json} "$d/out/"
cp tests/{cpu.py,tree.py,screen.py} "$d/tests/"
cp tests/enter.S "$d/tests/"
bin=../../work/kernel/prebuilts/clang/host/linux-x86/clang-r487747c/bin
"$bin/clang" -target aarch64-none-elf -c tests/enter.S -o out/fw.o
"$bin/ld.lld" --image-base=0 -Ttext=0 --oformat=binary out/fw.o -o "$d/out/fw"
podman exec -e SCREEN -e BOARD="${BOARD:-}" -w /work/mode-test oriole-june python3 tests/cpu.py
