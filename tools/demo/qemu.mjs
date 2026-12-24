import {spawn, spawnSync} from 'node:child_process';
import {dirname, basename} from 'node:path';
import {once} from 'node:events';

export function machine(headless) {
  const program = process.env.QEMU || 'qemu-system-aarch64';
  const probe = (...args) => spawnSync(program, args, {encoding:'utf8'}).stdout || '';
  if (!/^virt-9\.2\s/m.test(probe('-machine', 'help')))
    throw Error('Install qemu-system-aarch64 with virt-9.2 support (QEMU 9.2+). On macOS use brew install qemu.');
  const displays = probe('-display', 'help').split(/\s+/);
  const display = headless ? 'none' : ['cocoa', 'gtk', 'sdl'].find(d => displays.includes(d));
  if (!display) throw Error('Install QEMU with Cocoa, GTK or SDL support, or use ./demo --headless.');
  return {program, display};
}

export function args(elf, display) {
  // Node supplies a connected Unix socket as fd 3. No network listener or socket file.
  return ['-machine', 'virt-9.2', '-cpu', 'cortex-a53', '-m', '512M', '-nodefaults',
    '-nic', 'none', '-device', 'ramfb', '-display', display,
    '-device', 'loader,file=' + basename(elf) + ',cpu-num=0',
    '-serial', 'stdio', '-chardev', 'socket,id=intelligence,fd=3', '-serial', 'chardev:intelligence'];
}

// Begin with STX and end with NUL. Only a successful stream gets a final newline.
// The guest executes complete lines and ignores an interrupted last line.
export async function serve(port, ask, shutdown) {
  const prompt = Buffer.alloc(3000);
  let count = 0;
  for await (const chunk of port) {
    for (const byte of chunk) {
      if (byte) {
        if (count < prompt.length) prompt[count] = byte;
        count++;
        continue;
      }
      port.write('\x02');
      let size = 0;
      try {
        if (!ask) throw Error('ChatGPT is offline.');
        if (!count || count > prompt.length) throw Error('Bad prompt length.');
        const text = new TextDecoder('utf-8', {fatal:true}).decode(prompt.subarray(0, count));
        const signal = AbortSignal.any([shutdown, AbortSignal.timeout(120000)]);
        for await (const delta of ask(text, signal)) {
          size += Buffer.byteLength(delta);
          if (size > 65535 || /[\x00\x02]/.test(delta)) throw Error('Invalid or oversized reply.');
          port.write(delta);
        }
        if (!size) throw Error('Empty model reply.');
        port.write('\n');
      } catch (error) {
        if (shutdown.aborted) return;
        const reason = error.status ? 'ChatGPT HTTP ' + error.status : error.message;
        console.error('\r\nUART1: %s\r', reason);
      }
      if (!port.destroyed) port.write('\0');
      count = 0;
    }
  }
}

export async function run({program, display}, elf, ask) {
  const stop = new AbortController();
  const child = spawn(program, args(elf, display), {
    cwd: dirname(elf), stdio: ['inherit', 'inherit', 'inherit', 'pipe'],
  });
  const terminate = () => child.kill('SIGTERM');
  const signals = ['SIGINT', 'SIGTERM', 'SIGHUP'];
  for (const signal of signals) process.on(signal, terminate);
  const serving = serve(child.stdio[3], ask, stop.signal).catch(error => {
    if (child.exitCode == null && !stop.signal.aborted) terminate();
    if (error.code !== 'ECONNRESET') console.error('UART1 closed:', error.message);
  });
  try {
    const [code, signal] = await once(child, 'exit');
    return code ?? (signal === 'SIGTERM' || signal === 'SIGINT' ? 0 : 1);
  } finally {
    stop.abort();
    child.stdio[3].destroy();
    for (const signal of signals) process.off(signal, terminate);
    await serving;
  }
}
