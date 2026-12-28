set -euo pipefail
unset T0_ASSET
bash tests/integrated.sh
bash tests/msg.sh
bash tests/train.sh
d=../../work/mode-test
cp tests/reject.py "$d/tests/"
sed -e 's/sh build.sh/bash cpu-linux.sh/g' -e "s|cp out/jit.log|cp $d/out/jit.log|" -e "/BOARD=out/i\  cp out/skip.dtb $d/out/" -e 's|python3 tests/reject.py|podman exec -w /work/mode-test oriole-june python3 tests/reject.py|' -e 's|BOARD=sample SCREEN=paint python3 tests/cpu.py|podman exec -e BOARD=sample -e SCREEN=paint -w /work/mode-test oriole-june python3 tests/cpu.py|' tests/run.sh >out/run-linux.sh
bash out/run-linux.sh
