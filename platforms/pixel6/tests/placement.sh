set -eu
unset T0_ASSET
cd out/integrated
cp ../../tests/cpu.py tests/cpu.py
sed -i "/^        expected=42/r tests/full.py" tests/cpu.py
sed -i '/print("native bytes \/ handler sites"/a\            if address==record[2]:\n                print("entry",hex(address),"indexed body offsets",[(i,hex(address+i)) for i in range(0,size,4) if int.from_bytes(buf[i:i+4],"little") in (3093985383,3093985416,3089791111)])' tests/cpu.py
sed -i '/assert data.count(blob)/a\        print("data offsets",data.index(blob),data.rindex(blob))' tests/cpu.py
for n in 0 64 128 192; do
  sed "/^\&copyWords compileTree/i $n 8 vector drop" tests/full.t0 | sed "/^1763971 1 vector/i $((256-n)) 8 vector drop" >offset.t0
  bash cpu-linux.sh offset.t0
done
