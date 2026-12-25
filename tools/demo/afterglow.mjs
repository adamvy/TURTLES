// Headless QEMU benchmark and lossless frame verification. No provider connection.
import {spawn, execFileSync} from 'node:child_process';
import {createInterface} from 'node:readline';
import {once} from 'node:events';
import {createHash} from 'node:crypto';
import {cpSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join, resolve} from 'node:path';
import {fileURLToPath, pathToFileURL} from 'node:url';
import {parseArgs} from 'node:util';
import {build} from '../../src/arm/build.mjs';

const {values} = parseArgs({options: {
  baseline: {type:'boolean'}, capture: {type:'string'}, runs: {type:'string', default:'1'},
}});
const runs = Number(values.runs);
if (!Number.isSafeInteger(runs) || runs < 0) throw Error('Expected a non-negative --runs value');
const root = fileURLToPath(new URL('../../', import.meta.url));
const settings = {demo:true, afterglow:true, autoplay:false};
const revision = '6e794bb3bde3353b6fa1981f78ef06551a1d2e25';

// Keep the portrait program, display, playback loop and assembler fixed.
async function original(dir) {
  cpSync(join(root,'src'), join(dir,'src'), {recursive:true});
  for (const name of ['core', 'boot', 'platform', 'primitives']) {
    const path = 'src/arm/' + name + '.s';
    writeFileSync(join(dir,path), execFileSync('git',['show',revision+':'+path],{cwd:root}));
  }
  const old = await import(pathToFileURL(join(dir,'src/arm/build.mjs')));
  return old.build({...settings,native:false}).elf;
}

async function session({name,elf}, measure) {
  const child = spawn(process.env.QEMU || 'qemu-system-aarch64', [
    '-machine','virt-9.2','-cpu','cortex-a53','-m','512M','-nodefaults','-nic','none',
    '-device','ramfb','-device','loader,file='+elf+',cpu-num=0','-display','none',
    '-chardev','socket,id=keys,fd=3','-serial','chardev:keys','-serial','null','-qmp','stdio'
  ], {stdio:['pipe','pipe','inherit','pipe']});
  const uart = child.stdio[3];
  const qmp = createInterface({input:child.stdout})[Symbol.asyncIterator]();
  async function call(execute,args={}) {
    child.stdin.write(JSON.stringify({execute,arguments:args})+'\n');
    for (;;) {
      const msg = JSON.parse((await qmp.next()).value);
      if (msg.error) throw Error(msg.error.desc);
      if ('return' in msg) return msg.return;
    }
  }
  let serial = '';
  uart.setEncoding('utf8').on('data', chunk => serial += chunk);
  async function read(end) {
    const signal = AbortSignal.timeout(60000);
    while (!serial.endsWith(end)) {
      if (child.exitCode != null || /HALTED|Error:/.test(serial)) throw Error(serial.slice(-400));
      await once(uart,'data',{signal});
    }
    const text = serial;
    serial = '';
    return text;
  }
  async function prompt(line) {
    uart.write(line+'\r');
    return read('t0> ');
  }
  try {
    await once(child,'spawn');
    await call('qmp_capabilities');
    await read('t0> ');
    if (name === 'compiled') {
      const reply = await prompt('&afterglow compileTree &afterglow compiled? print &for compiled? print &orbit compiled? print');
      if (!reply.endsWith('1\r\n1\r\n1\r\nt0> ')) throw Error(reply);
    }
    await measure({uart,read,call,prompt});
  } finally {
    child.kill();
    if (child.exitCode === null && !child.signalCode) await once(child,'exit');
  }
}

const dir = mkdtempSync(join(tmpdir(),'afterglow-'));
try {
  const {elf} = build(settings);
  const images = [{name:'interpreter',elf}, {name:'compiled',elf}];
  if (values.baseline) images.unshift({name:'baseline',elf:await original(dir)});
  for (let round=0; round<runs; round++) {
    for (const image of images) await session(image, async ({prompt}) => {
      // Warm every scene. Time four equal batches starting at scene boundaries.
      for (const frame of [0,260,510,802]) await prompt(frame+' afterglow');
      const ms = [];
      for (const first of [885,165,405,645]) {
        const t = performance.now();
        const reply = await prompt(first+' 240 0 &afterglow runFrames depth print');
        ms.push(Math.round(performance.now()-t));
        if (!reply.endsWith('0\r\nt0> ')) throw Error(reply);
      }
      const seconds = ms.reduce((a,b)=>a+b)/1000;
      console.log(JSON.stringify({name:image.name,round:round+1,ms,seconds,fps:960/seconds}));
    });
    images.push(images.shift());
  }
  if (values.capture) {
    const folder = resolve(values.capture);
    mkdirSync(folder,{recursive:true});
    const hashes = [];
    for (const image of images) await session(image, async ({uart,read,call}) => {
      const hash = createHash('sha256');
      uart.write('0 960 2 &afterglow runFrames depth print\r');
      for (let i=0; i<960; i++) {
        await read('!');
        const filename = image.name==='compiled' ? join(folder,'f'+String(i).padStart(4,'0')+'.png') : join(dir,'frame.png');
        await call('screendump',{filename,format:'png'});
        const bytes = readFileSync(filename);
        const digest = createHash('sha256').update(bytes).digest('hex');
        if (hashes[i] && hashes[i] !== digest) throw Error(image.name+' differs at frame '+i);
        hashes[i] = digest;
        hash.update(bytes);
        uart.write('.');
      }
      if (!(await read('t0> ')).endsWith('0\r\nt0> ')) throw Error('Unbalanced recording');
      console.log(image.name, '960 frames', hash.digest('hex'));
    });
  }
} finally {
  rmSync(dir,{recursive:true,force:true});
}
