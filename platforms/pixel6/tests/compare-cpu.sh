# Run the previous CPU fixture from a private copy, never load a device image.
set -eu
unset T0_ASSET
b=../TURTLES-Pixel6-T0
d=../reference-cpu/out/baseline-cpu
mkdir -p "$d/tests"
cp "$b"/{build.*,pack.py,entry.S,prelude.t0,memory.t0,handoff.t0,main.t0,cpu-linux.sh} "$d/"
cp -r "$b"/src "$d/"
cp "$b"/tests/{cpu.py,tree.py,screen.py,enter.S} "$d/tests/"
sed -n '5,8p;13p' "$b/tests/copy-loop.t0" >"$d/common.t0"
sed -n '3,8p' "$b/experiments/loop.t0" >>"$d/common.t0"
sed -n '301,305p' "$b/wifi-train.t0" >>"$d/common.t0"
cp "$b/experiments/ram-full.t0" "$d/"
(cd "$d"; sed -i 's@\.\./\.\./work@../../../../work@g' cpu-linux.sh build.sh
 git apply ../../../TURTLES-Pixel6-T0/experiments/loop.patch
 sed -i '/^        expected=42/r ../../../TURTLES-Pixel6-T0/experiments/ram-full.py' tests/cpu.py)
for i in 1 2 3; do
  (cd "$d"; bash cpu-linux.sh common.t0 ram-full.t0)
  (cd out/integrated; bash cpu-linux.sh tests/full.t0)
done
