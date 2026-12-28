set -eu
unset T0_ASSET
dir=out/msg-lab
mkdir -p "$dir"/tests
cp build.* pack.py entry.S prelude.t0 memory.t0 handoff.t0 main.t0 cpu-linux.sh wifi-msg.t0 "$dir/"
cp -r src "$dir/"
cp tests/{cpu.py,msg*.t0,tree.py,screen.py,enter.S} "$dir/tests/"
cd "$dir"
sed -i "s@\.\./\.\./work@../../../../work@g" cpu-linux.sh build.sh
bash cpu-linux.sh wifi-msg.t0 tests/msg.t0
bash cpu-linux.sh wifi-msg.t0 tests/msg-native.t0 tests/msg.t0
