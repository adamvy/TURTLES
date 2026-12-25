// The ELF and browser run the same one-UART graphics monitor.
import {build} from '../../src/arm/build.mjs';
import {copyFileSync as copy, mkdirSync, rmSync, readFileSync, writeFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
process.chdir(fileURLToPath(new URL('.',import.meta.url)));
const guest = build({demo:true, playground:true});
mkdirSync('dist',{recursive:true});
for (const legacy of ['afterglow.mp4','first.png','poll.json']) rmSync('dist/'+legacy,{force:true});
for (const asset of ['index.html','screen.css','screen.js','arm.js','machine.txt']) copy(asset,'dist/'+asset);
copy('node_modules/@alexaltea/unicorn-js/dist/unicorn_aarch64.js','dist/unicorn.js');
copy('node_modules/@alexaltea/unicorn-js/LICENSE','dist/unicorn-license.txt');
copy('../../LICENSE','dist/turtles-license.txt');
copy(guest.bin,'dist/turtles.bin');
copy(guest.elf,'dist/turtles.elf');
writeFileSync('dist/board.json',JSON.stringify(guest.board));
const examples = {};
for(const name of ['Orbit','Threads','Bounce','Scratch']){
  examples[name]=readFileSync('examples/'+name+'.t0','utf8');
}
examples.Afterglow = readFileSync('../../src/arm/Afterglow.t0','utf8') + `
&afterglow compileTree
// Start, number of frames, mode, drawing block.
0 960 0 &afterglow runFrames
`;
writeFileSync('dist/examples.json',JSON.stringify(examples));
