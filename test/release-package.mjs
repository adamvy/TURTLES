import {readFileSync, readdirSync} from 'node:fs';
import {createHash} from 'node:crypto';
import assert from 'node:assert/strict';
const hash = bytes => createHash('sha256').update(bytes).digest('hex');
const read = path => readFileSync(new URL(`../${path}`, import.meta.url));
const manifest = JSON.parse(read('build/release/latest.json'));
assert.equal(manifest.schema, 2);
assert.equal(manifest.machine, 'virt-8.2');
assert.deepEqual(readdirSync(new URL('../build/release/', import.meta.url)).sort(),
  ['LICENSE', 'SHA256SUMS', 'latest.json', 'turtles.bin', 'turtles.elf']);
assert.equal(manifest.architecture, 'aarch64');
assert.deepEqual(manifest.languages, ['t0', 'js', 'som']);
for (const [extension, artifact] of [['elf', manifest.image], ['bin', manifest.image.raw]]) {
  const bytes = read(`build/release/turtles.${extension}`);
  assert.equal(hash(bytes), artifact.sha256);
  assert.equal(bytes.length, artifact.bytes);
  assert(artifact.downloadURL.endsWith(`/turtles.${extension}`));
  assert.deepEqual(bytes, read(`build/turtles.${extension}`));
}
const elf = read('build/turtles.elf');
assert.equal(elf.readUInt16LE(18), 183);
assert.equal(elf.readBigUInt64LE(24), 0x40200000n);
assert.deepEqual(elf.subarray(Number(elf.readBigUInt64LE(72))), read('build/turtles.bin'));
for (const line of read('build/release/SHA256SUMS').toString().trim().split('\n')) {
  const [expected, path] = line.split('  '); assert.equal(hash(read(`build/release/${path}`)), expected);
}
console.log('Reference ELF, raw image, manifest and checksums passed.');
