set -eu
sh build.sh tests/vectors.t0 tests/memory.t0 echo.t0 tests/echo.t0
cp out/boot.img out/fixtures.img
cp out/jit.log out/fixtures.log
sh build.sh
BOARD=sample sh build.sh tests/walk.t0
BOARD=sample sh build.sh event.t0 tests/event.t0
BOARD=sample sh build.sh event.t0 tests/compile-event.t0 tests/event.t0
for kind in reserve extra initrd; do
  PYTHONPATH=tests python3 -c 'import sys,tree,pathlib; k=sys.argv[1]; pathlib.Path("out/skip.dtb").write_bytes(tree.blob(**{k:0x81000000 if k=="initrd" else (0x81000fff,1)}))' "$kind"
  BOARD=out/skip.dtb sh build.sh event.t0 tests/no-page.t0
done
sh build.sh echo.t0 session.t0 usb.t0 tests/usb.t0
sh build.sh gs101.t0 tests/gs101.t0
sh build.sh tests/tail.t0
sh build.sh tests/pairs.t0
sh build.sh tests/scalars.t0
sh build.sh tests/partial.t0
# Each unreduced expression runs out of operand space. Keep the same fault.
for expr in '0 7 square' '0 6 7 *' '6 7 +'; do
  echo "{ x | x x * } ::square
    { | clear 1 32761 { i | 0 } for 0 0 0 0 0 $expr clear 1 } ::nearEnd
    &nearEnd compile drop nearEnd" >out/near-end.t0
  EXPECT_ERROR=fatal_stack sh build.sh out/near-end.t0
done
# A final callback can fill the stack before the loop tests its bounds again.
for setup in '' 'preludeFor compile drop'; do
  echo "$setup clear 1 32763 { i | 0 } for 0 0 { i | 0 0 0 0 } for clear 1" >out/loop-end.t0
  EXPECT_ERROR=fatal_stack sh build.sh out/loop-end.t0
done
sh build.sh tests/tree.t0
sh build.sh tests/gc.t0
sh build.sh tests/typed-gc.t0
sh build.sh tests/system.t0
sh build.sh tests/weak.t0
sh build.sh tests/destination.t0
sh build.sh tests/chain.t0
sh build.sh tests/turns.t0
for case in 0 1 2 3 4 5 6 7 8; do
  echo "$case :which" >out/case.t0
  EXPECT_HALT=1 sh build.sh out/case.t0 tests/gc-halt.t0
done
sh build.sh tests/words.t0
sh build.sh tests/reader.t0
sh build.sh tests/names.t0
echo 9223372036854775808 >out/invalid.t0
EXPECT_ERROR=full_invalid_integer sh build.sh out/invalid.t0
for token in '"' '"""' 'i[' '/*'; do
  error=literal
  if [ "$token" = '/*' ]; then error=comment; fi
  echo "$token unterminated" >out/invalid.t0
  EXPECT_ERROR=core_error_unterminated_$error sh build.sh out/invalid.t0
done
sh build.sh tests/continuations.t0
lab="echo.t0 session.t0 tests/console-panel.t0 console.t0"
sh build.sh $lab tests/console.t0 tests/gc-console.t0
BOARD=sample SCREEN=paint sh build.sh screen.t0
python3 tests/reject.py
BOARD=sample SCREEN=paint python3 tests/cpu.py
