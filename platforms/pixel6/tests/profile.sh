set -eu
d=out/$1
mkdir -p "$d"/tests
cp -r src build.* asset.ld pack.py entry.S prelude.t0 memory.t0 handoff.t0 main.t0 cpu-linux.sh net.t0 hmac.t0 pairwise.t0 unwrap.t0 group.t0 "$d/"
cp tests/{cpu.py,tree.py,screen.py,enter.S,integration-native.t0,wire.t0} "$d/tests/"
head -5 tests/measure.t0 >"$d/tests/fns.t0"
cd "$d"
sed -i 's@\.\./\.\./work@../../../../work@g' cpu-linux.sh build.sh
echo '4 8 vector :consoleFlags' >tests/stub.t0
echo 'ticks drop' >tests/start.t0
echo 'ticks drop calcOne & ticks drop calcTwo & ticks drop calcThree & ticks drop calcFour & ticks drop' >tests/checks.t0
python3 - <<'PY'
from pathlib import Path
def patch(name,mark,add,after=True):
    p=Path('src/arm/'+name+'.s')
    s=p.read_text()
    assert s.count(mark)==1,mark
    p.write_text(s.replace(mark,mark+'\n'+add if after else add+'\n'+mark))
for i,(name,mark) in enumerate([('core','\ncore_execute_next:'),('core','\nnormal_frame:'),('core','    blr x19\n    ldr x0, [x26]\n    cbnz x0, core_call_throw'),('primitives','\nprim_get:'),('primitives','\nprim_set:'),('primitives','\nprim_bit_xor:'),('primitives','\nprim_bit_and:'),('native','    lsl x0, x20, #2')]):
    add=f"""    adr x9, prof_words
    ldr x10, [x9, #{i*8}]
    add x10, x10, { 'x20' if i==7 else '#1'}
    str x10, [x9, #{i*8}]"""
    if i==2: add='    ldr x9, [x20]\n    cmp x21, x9\n    b.hs prof_complete\n'+add+'\nprof_complete:'
    patch(name,mark,add,i!=7)
patch('handoff','\nprim_ticks:',"""    adr x9, prof_words
    adr x11, prof_samples
    ldr x10, [x9, #64]
    cmp x10, #6
    b.hs prof_end
    add x11, x11, x10, lsl #6
    add x10, x10, #1
    str x10, [x9, #64]
"""+''.join(f'    ldr x10, [x9, #{i*8}]\n    str x10, [x11, #{i*8}]\n' for i in range(8))+'prof_end:')
with open('src/arm/primitives.s','a') as f: f.write('\n.align 3\nprof_words:\n.space 72\nprof_samples:\n.space 384\n')
p=Path('tests/cpu.py')
s=p.read_text().replace('        expected=42','''        rows=list(struct.iter_unpack('<8Q',m.memory(vm+symbols['prof_samples'],384)))
        print("phase dispatch frames resumes get set xor and codeB")
        for label,a,b in zip(['compile+wire','PTK','M2','M3','M4'],rows,rows[1:]):
            print(label,*[(y-x)*(4 if i==7 else 1) for i,(x,y) in enumerate(zip(a,b))])
        expected=42''')
p.write_text(s)
PY
bash cpu-linux.sh net.t0 tests/stub.t0 hmac.t0 pairwise.t0 unwrap.t0 group.t0 tests/start.t0 tests/integration-native.t0 tests/wire.t0 tests/fns.t0 tests/checks.t0
