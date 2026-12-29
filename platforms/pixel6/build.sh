set -eu
mkdir -p out
if [ "$(uname)" = Linux ]; then PATH="$PWD/../../work/kernel/prebuilts/clang/host/linux-x86/clang-r487747c/bin:$PATH"; fi
node build.mjs "$@"
flag=-UT0_ASSET
if [ -n "${T0_ASSET:-}" ]; then
    flag="-DT0_ASSET=\"$T0_ASSET\""
fi
clang -target aarch64-none-elf "$flag" -c entry.S -o out/entry.o
if [ "$(uname)" = Linux ]; then lld=ld.lld; else
lld="$(rustc --print sysroot)/lib/rustlib/$(rustc -vV | awk '/^host:/ {print $2}')/bin/rust-lld"
fi
if [ -n "${T0_ASSET:-}" ]; then
    "$lld" -flavor gnu -T asset.ld out/entry.o -o out/Image.elf
    llvm-objcopy -O binary out/Image.elf out/Image
else
"$lld" -flavor gnu --image-base=0 -Ttext=0 --oformat=binary out/entry.o -o out/Image
fi
if [ "${T0_PIPE_TEST:-0}" = 1 ]; then exit 0; fi
python3 pack.py
if [ "${PACK_ONLY:-0}" = 1 ]; then exit 0; fi
clang -target aarch64-none-elf -c tests/enter.S -o out/fw.o
"$lld" -flavor gnu --image-base=0 -Ttext=0 --oformat=binary out/fw.o -o out/fw
python3 tests/cpu.py
