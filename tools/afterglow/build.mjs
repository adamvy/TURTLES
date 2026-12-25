// Package the same T0 scene and compiler for a static single-UART console.
import {build} from '../../src/arm/build.mjs';
import {copyFileSync as copy, mkdirSync, writeFileSync} from 'node:fs';
import {execFileSync as run} from 'node:child_process';
import {fileURLToPath} from 'node:url';
process.chdir(fileURLToPath(new URL('.',import.meta.url)));
const pictures = process.argv[2] || '../../build/frames';
const guest = build({demo:true, afterglow:true, autoplay:false});
const desktop = build({demo:true, afterglow:true});
mkdirSync('dist',{recursive:true});
for (const asset of ['index.html','screen.css','screen.js','arm.js','machine.txt']) copy(asset,'dist/'+asset);
copy('node_modules/@alexaltea/unicorn-js/dist/unicorn_aarch64.js','dist/unicorn.js');
copy('node_modules/@alexaltea/unicorn-js/LICENSE','dist/unicorn-license.txt');
copy('../../LICENSE','dist/turtles-license.txt');
copy(guest.bin,'dist/turtles.bin');
writeFileSync('dist/poll.json',JSON.stringify(guest.uartPoll));
copy(desktop.elf,'dist/turtles.elf');
copy(pictures+'/f0000.png','dist/first.png');
run('ffmpeg',['-loglevel','error','-y','-framerate','60','-i',pictures+'/f%04d.png','-frames:v','960',
  '-vf','scale=360:720:flags=neighbor','-pix_fmt','yuv420p','-an','-c:v','libx264','-crf','20',
  '-preset','medium','-movflags','+faststart','dist/afterglow.mp4'],{stdio:'inherit'});
