set -eu
bin=../../work/kernel/prebuilts/clang/host/linux-x86/clang-r487747c/bin
for algo in aes sha; do
"$bin/clang" -target aarch64-none-elf -c "tests/$algo-block.S" -o "$d/out/$algo.o"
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
sed -i -e '/^256 1 vector :inverseBox/i 1 4 vector :fastBlocks' \
    -e 's/^    block keys temp decrypt128/    block keys tryAESBlock { | fastBlocks 0 @ 1 + fastBlocks 0 :@ } { | block keys temp decrypt128 } ifelse/' \
    -e "s/'.unwrapUs 3/'.unwrapUs 3 '.blocks 4/" \
    -e '/^  fn 3 =/i\  fn 4 = { | tx 0 fastBlocks 0 @ >$ message done<- } if' "$d/report.t0"
sed -i -e '/^\/\/ SHA-1 for/i 1 4 vector :fastDigests' \
    -e '/^    block 64 \* :off/a\    0 1 vector :chunk p off 64 chunk sliceBytes { | chunk s trySHABlock } \&\& { | fastDigests 0 @ 1 + fastDigests 0 :@ } { |' \
    -e '/^    s 0 @ a +/a\    } ifelse' \
    -e "s/'.blocks 4/'.blocks 4 '.sha 5 '.interp 6/" \
    -e '/^  fn 4 =/i\  fn 6 = { | tx 0 coldUs >$ message done<- } if' \
    -e '/^  fn 4 =/i\  fn 5 = { | tx 0 fastDigests 0 @ >$ message done<- } if' "$d/report.t0"
