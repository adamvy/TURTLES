set -euo pipefail
umask 077
d=out/private-stage
mkdir -p "$d"
sed -e 's@out/private-aoc@out/private-stage@g' \
 -e '/^T0_GLOW=/c\sed -i -e "s/7f2003d5\x27)),5/7f2003d5\x27)),25/" -e "/^        expected=42/i\\        assert m.memory(0x90001000,15154880) == image[0xc02000:]\\n        assert not any(m.memory(0x90000fc0,64) + m.memory(0x90001000+15154880,64))\\n        print(\x27complete 15154880 bytes and both guards PASS\x27)" tests/cpu.py\nBOARD=sample bash cpu-linux.sh sound-boot.t0 sound-load.t0 tests/firmware-stage.t0' tests/sound-boot.sh > "$d/test.sh"
bash "$d/test.sh"
