// Verify the publication boundary: live manifest, mirrored bytes and release assets.
import {readFileSync, readdirSync} from 'node:fs';
import {createHash} from 'node:crypto';
import assert from 'node:assert/strict';
const hash = bytes => createHash('sha256').update(bytes).digest('hex');
const read = path => readFileSync(new URL(`../${path}`, import.meta.url));
const manifest = JSON.parse(read('dist/latest.json'));
assert.equal(manifest.schema, 2);
assert.equal(manifest.machine, 'virt-8.2');
assert.deepEqual(read('dist/latest.json'), read('build/release/latest.json'));
const files = new Set(readdirSync(new URL('../dist/', import.meta.url), {recursive: true}));
assert(![...files].some(file => /\.wasm$|vendor\/qemu|engine-test/.test(file)), 'Do not publish downloaded engine/test files');
assert.equal(manifest.architecture, 'aarch64');
assert.deepEqual(manifest.languages, ['t0', 'js', 'som']);
for (const [extension, artifact] of [['elf', manifest.image], ['bin', manifest.image.raw]]) {
  const bytes = read(`dist/${artifact.url}`);
  assert.equal(hash(bytes), artifact.sha256);
  assert.equal(bytes.length, artifact.bytes);
  assert.equal(artifact.url, `images/${artifact.sha256}/turtles.${extension}`);
  assert.deepEqual(bytes, read(`build/turtles.${extension}`));
  assert.deepEqual(bytes, read(`build/release/turtles.${extension}`));
}
const elf = read('build/turtles.elf');
assert.equal(elf.readUInt16LE(18), 183);
assert.equal(elf.readBigUInt64LE(24), 0x40200000n);
assert.deepEqual(elf.subarray(Number(elf.readBigUInt64LE(72))), read('build/turtles.bin'));
for (const line of read('build/release/SHA256SUMS').toString().trim().split('\n')) {
  const [expected, path] = line.split('  '); assert.equal(hash(read(`build/release/${path}`)), expected);
}
const prefix = read('dist/index.html').toString().match(/href="\.\/(assets\/[0-9a-f]+\/)style\.css"/)[1];
for (const [dir, file] of [['', 'index.html'], [prefix, 'guest.html']]) {
  const html = read(`dist/${dir}${file}`).toString();
  for (const match of html.matchAll(/(?:src|href)="\.\/([^"]+)"/g)) assert(files.has(dir + match[1]), `Missing ${match[1]}`);
}
console.log('Site/release parity, content-addressed images, manifest hashes and static resources passed.');
