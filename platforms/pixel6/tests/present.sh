set -eu
umask 077
d=out/present
mkdir -p "$d"/tests
cp build.* pack.py entry.S *.t0 *.s cpu-linux.sh "$d/"
cp -r src "$d/"
cp tests/{present.t0,tree.py,cpu.py,screen.py,enter.S} "$d/tests/"
cd "$d"
sed -i 's@../../work@../../../../work@g' cpu-linux.sh build.sh
sed -i "s/runFrames:'run_frames'/runFrames:'run_frames',present4:'present4'/" build.mjs
cat present.s >>display.s
sed -i "s/2003d5')),5)/2003d5')),60)/" tests/cpu.py
sed -i '/        expected=42/r /dev/stdin' tests/cpu.py <<'CHECK'
        expected_rows=bytearray(8)
        for y in range(360):
            row=bytes(720)+b''.join(struct.pack('<I',0xff000000+y*180+x)*4 for x in range(180))+bytes(720)
            expected_rows.extend(row*4)
        expected_rows.extend(bytes(8))
        assert m.memory(base+268435456,len(expected_rows))==expected_rows
        print('Exact 4x band, both margins, both guards PASS')
CHECK
grep -q 'both margins' tests/cpu.py
unset T0_ASSET T0_RADIO T0_USB_BOOT T0_PIPE_TEST
T0_GLOW=1 bash cpu-linux.sh sound.t0 tracker.t0 score.t0 graphics.t0 Afterglow.t0 concert.t0 tests/present.t0
