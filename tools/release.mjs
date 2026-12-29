#!/usr/bin/env node
// Build the reference images from fixed inputs. Never collect lab artifacts.
import {readFileSync, writeFileSync, mkdirSync, copyFileSync} from 'node:fs';
import {resolve, dirname} from 'node:path';
import {fileURLToPath} from 'node:url';
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
execFileSync(process.execPath, ['src/arm/build.mjs'], {cwd: root, stdio: 'inherit'});
const hash = bytes => createHash('sha256').update(bytes).digest('hex');
const revision = process.env.GITHUB_SHA || execFileSync('git', ['rev-parse', 'HEAD'], {cwd: root, encoding: 'utf8'}).trim();
const repository = process.env.GITHUB_REPOSITORY || 'adamvy/TURTLES';
const releaseTag = process.env.RELEASE_TAG || 'preview';
if (!/^[\w.-]+\/[\w.-]+$/.test(repository) || !/^[\w.-]+$/.test(releaseTag)) throw Error('Invalid repository or release tag');
const releaseURL = `https://github.com/${repository}/releases/${releaseTag === 'preview' ? 'latest' : `tag/${releaseTag}`}`;
const downloadBase = `https://github.com/${repository}/releases/${releaseTag === 'preview' ? 'latest/download' : `download/${releaseTag}`}`;
const releases = resolve(root, 'build/release');
mkdirSync(releases, {recursive: true});
copyFileSync(resolve(root, 'LICENSE'), resolve(releases, 'LICENSE'));
const formats = {}, checksums = [`${hash(readFileSync(resolve(root, 'LICENSE')))}  LICENSE`];
for (const extension of ['elf', 'bin']) {
  const filename = `turtles.${extension}`;
  const bytes = readFileSync(resolve(root, 'build', filename)), sha256 = hash(bytes);
  const url = `${downloadBase}/${filename}`;
  writeFileSync(resolve(releases, filename), bytes);
  checksums.push(`${sha256}  ${filename}`);
  formats[extension] = {url, sha256, bytes: bytes.length, downloadURL: url};
}
const manifest = {schema: 2, repository, revision, releaseTag, releaseURL,
  machine: 'virt-8.2', architecture: 'aarch64', cpu: 'cortex-a53', ramMiB: 512,
  languages: ['t0', 'js', 'som'], image: {...formats.elf, raw: formats.bin}};
const json = JSON.stringify(manifest, null, 2) + '\n';
writeFileSync(resolve(releases, 'latest.json'), json);
checksums.push(`${hash(json)}  latest.json`);
writeFileSync(resolve(releases, 'SHA256SUMS'), checksums.join('\n') + '\n');
