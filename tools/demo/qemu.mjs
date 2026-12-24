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

// Translate NUL-delimited prompts to a stream of ordinary T0 input lines.
// Keep interrupted fragments here so they cannot run or join the next reply.
export async function serve(port, ask, shutdown) {
  let pending = '';
  port.setEncoding('utf8');
  for await (const chunk of port) {
    const prompts = (pending + chunk).split('\0');
    pending = prompts.pop();
    for (const text of prompts) {
      try {
        if (!ask) throw Error('ChatGPT is offline.');
        const signal = AbortSignal.any([shutdown, AbortSignal.timeout(120000)]);
        let tail = '';
        for await (const delta of ask(text, signal)) {
          const lines = (tail + delta).split('\n');
          tail = lines.pop();
          for (const line of lines) sendLine(port, line);
          if (Buffer.byteLength(tail) > 65535) throw Error('T0 line too long.');
        }
        sendLine(port, tail);
      } catch (error) {
        if (shutdown.aborted) return;
        const reason = error.status ? 'ChatGPT HTTP ' + error.status : error.message;
        console.error('\r\nUART1: %s\r', reason);
      }
    }
  }
}

function sendLine(port, line) {
  const source = line.trim();
  if (!source || source.startsWith('\x60\x60\x60')) return;
  if (Buffer.byteLength(source) > 65535 || source.includes('\0')) throw Error('Invalid T0 line.');
  port.write(source + '\n');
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
