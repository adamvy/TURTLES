set -euo pipefail
unset T0_ASSET
dir=out/integrated
mkdir -p "$dir"/tests
cp build.* pack.py entry.S prelude.t0 memory.t0 handoff.t0 main.t0 cpu-linux.sh "$dir/"
cp -r src tests "$dir/"
cd "$dir"
sed -i 's@\.\./\.\./work@../../../../work@g;s/exec -e SCREEN -e BOARD/exec -e TREE_MODE -e SCREEN -e BOARD/' cpu-linux.sh build.sh
sed -i '/^        expected=42/r tests/loop-metrics.py' tests/cpu.py
TREE_MODE=pairs bash cpu-linux.sh tests/{copy-loop,leaf,tree,loop}.t0
cp ../../tests/cpu.py tests/
sed -i -e "s/'7f2003d5')),5)/'7f2003d5')),25)/" -e '/^        expected=42/r tests/full.py' tests/cpu.py
TREE_MODE=pairs bash cpu-linux.sh tests/full.t0
