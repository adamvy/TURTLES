// Exercise both public image formats with all three readers in one guest.
import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import test from 'node:test';

for (const format of ['elf', 'bin']) {
  test('QEMU shared REPL from ' + format, {timeout: 15000}, async t => {
    const raw = format === 'bin' ? ',addr=0x40200000,force-raw=on' : '';
    const proc = spawn(process.env.QEMU || 'qemu-system-aarch64', [
      '-machine', process.env.QEMU_MACHINE || 'virt-8.2', '-cpu', 'cortex-a53', '-accel', 'tcg', '-m', '512M', '-smp', '1',
      '-nodefaults', '-nic', 'none', '-display', 'none', '-serial', 'stdio',
      '-device', 'loader,file=build/release/turtles.' + format + ',cpu-num=0' + raw
    ], {stdio: ['pipe', 'pipe', 'inherit']});
    t.after(() => proc.kill());
    proc.on('error', error => proc.stdout.destroy(error));
    const output = proc.stdout.setEncoding('utf8')[Symbol.asyncIterator]();
    async function expect(prompt, result) {
      let data = '';
      while (!data.endsWith(prompt)) {
        const {value, done} = await output.next();
        assert(!done, 'Guest exited before ' + prompt + '\n' + data);
        data += value;
      }
      if (result) assert(data.replaceAll('\r', '').includes('\n' + result + '\n'), data);
    }
    await expect('t0> ');
    for (const [line, prompt, result] of [
      ['{ x | x 2 * } ::twice', 't0> '], ['21 twice print', 't0> ', '42'],
      [':js', 'js> '], ['6*7', 'js> ', '42'], [':som', 'som> '],
      ['[ :x | x * x ] value: 9', 'som> ', '81'], [':t0', 't0> '],
      ['unknownWord', 't0> ', 'Error: unknown word'], ['5 twice print', 't0> ', '10']
    ]) {
      proc.stdin.write(line + '\r');
      await expect(prompt, result);
    }
  });
}
