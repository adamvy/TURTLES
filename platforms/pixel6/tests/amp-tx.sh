set -eu
src=$1
d=out/amp-tx
mkdir -p "$d"
cp -r "$src"/{src,tests,entry.S,*.s,build.*,cpu-linux.sh,pack.py,prelude.t0,memory.t0,main.t0,handoff.t0} "$d/"
sed -e '/^} ::ampRelease$/r tests/amp-tx.t0' \
 -e '/^    i 48 >=/i\    i sampleTX' \
 -e '/^{ | runHeadless } { | 0 } ifelse$/d' "$src/bench.t0" >"$d/tx.t0"
cat >>"$d/tx.t0" <<'T0'
8 4 vector :bank
bank address 2 4 spiPins view & bank address 8 + 2 4 csPin view &
bank address 16 + 2 4 leftPin view & bank address 24 + 2 4 rightPin view &
ampSelects & 0 64 21845 ampWrite
txWire 0 @ 64 = & txWire 1 @ 0 = & txWire 2 @ 21845 = & txWire 3 @ 0 = &
1 txWire 4 :@ 1 45883616 4294901761 ampWrite
txWire 0 @ 45883616 = & txWire 1 @ 0 = & txWire 2 @ 4294901761 = & txWire 3 @ 0 = &
ampRelease &
T0
cd "$d"
sed -i '/expected=0 # No USB hardware/d' tests/cpu.py
export T0_GLOW=1 T0_USB_BOOT=1 BOARD=sample
unset T0_ASSET T0_RADIO T0_PIPE_TEST
bash cpu-linux.sh tx.t0
