set -eu
bin=../../work/kernel/prebuilts/clang/host/linux-x86/clang-r487747c/bin
for algo in aes sha; do
"$bin/clang" -target aarch64-none-elf -c "crypto/$algo-block.S" -o "$d/out/$algo.o"
"$bin/llvm-objcopy" -O binary -j .text "$d/out/$algo.o" "$d/out/$algo.bin"
cat >>"$d/src/arm/primitives.s" <<ASM
.align 3
prim_try_${algo}_block:
    stp x29, x30, [sp, #-16]!
    bl prim_binary
    bl try_${algo}_block
    ldp x29, x30, [sp], #16
    b value_push
try_${algo}_block:
ASM
python3 -c 'import sys;print(".byte "+",".join(map(str,open(sys.argv[1],"rb").read())))' "$d/out/$algo.bin" >>"$d/src/arm/primitives.s"
sed -i "/^  bitXor:/i\\  try${algo^^}Block:'try_${algo}_block'," "$d/build.mjs"
done
