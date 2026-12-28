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
BOARD=sample SCREEN=paint sh build.sh screen.t0
python3 tests/reject.py
BOARD=sample SCREEN=paint python3 tests/cpu.py
