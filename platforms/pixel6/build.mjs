import {readFileSync, writeFileSync} from 'node:fs';
import assert from 'node:assert/strict';
import {assemble} from './src/arm/assembler.mjs';
const read = name => readFileSync(name,'utf8');
const arm = name => read('src/arm/'+name);
const mem = {
  values: 0x60000, end_values: 0xe0000,
  builder_base: 0xf0000, arena: 0x160000,
  arena_limit: 0xc00000,
};
function str(name, text) {
  const b = Buffer.from(text);
  return '.align 3\n' + name + ': .quad ' + b.length + '\n .byte ' + [...b, 0].join(',') + '\n';
}

const baseWords = {
  type:'type', as:'as', literals:'literals', withValues:'with_values',
  bitXor:'bit_xor', bitAnd:'bit_and',
  '+': 'add', '-': 'sub', '*': 'mul', '/': 'div', mod: 'mod', '^': 'pow',
  '=': 'equal', '!=': 'not_equal', '<': 'less', '<=': 'less_equal', '>': 'greater', '>=': 'greater_equal',
  '!': 'not', '&': 'and', '|': 'or', if: 'if', ifelse: 'ifelse', while: 'while',
  '()': 'call', eval: 'eval', print: 'print', debugger: 'debugger', const: 'const', bindAction: 'bind_action', ';': 'semicolon', parseInt: 'parse_int',
  cacheOn:'cache_on', bootEL:'boot_el', wifiPhyPower:'wifi_phy_power',
  'bytes$':'bytes_string', waitTicks:'wait_ticks', arenaLeft:'arena_left', ticks:'ticks', tickRate:'tick_rate', imageBase:'image_base', fence:'fence',
  address:'address', elementBytes:'element_bytes', view:'view', bootTree:'boot_tree',
  allot:'allot', haltVM:'halt_vm', vector:'vector', withScratch:'with_scratch', withArena:'with_arena',
  pick: 'pick', '[': 'array_start', ']': 'array_end', '@': 'get', ':@': 'set', len: 'len', byteLen: 'len',
  '[]WithValue': 'array_value',
  '+$': 'concat', '=$': 'string_equal', '$<': 'string_less', '$<=': 'string_less_equal',
  '$>': 'string_greater', '$>=': 'string_greater_equal', strlen: 'string_len',
  'print$': 'string_print', '>$': 'to_string', '$indexOf': 'string_index_of',
  'slice$':'slice', nextRune: 'next_rune', charAt: 'char_at', charCode: 'char_code', depth: 'depth', clear: 'clear', reset: 'reset', include: 'include',
};

const words = {...baseWords, fetch64:'fetch64', install:'install',
  source:'source', frameEntry:'frame_entry', stackAddress:'stack_address'};
const pipeTest = process.env.T0_PIPE_TEST === '1';
if (pipeTest) Object.assign(words, {receiveTest:'receive_test',sendTest:'send_test'});
const glow = process.env.T0_GLOW === '1';
if (glow) Object.assign(words,{pset:'pset',rect:'rect',line:'line',disc:'disc',runFrames:'run_frames'});
let data = '.align 3\nprimitive_table:\n';
for (const [i, op] of Object.values(words).entries()) data += ' .quad name_' + i + ', prim_' + op + '\n';
data += ' .quad 0, 0\n';
Object.keys(words).forEach((name, i) => { data += str('name_' + i, name); });
data += str('str_array_marker', '__arrayStart__') + str('str_empty', '');

// The two seed blocks use only ASCII words, whitespace and line comments.
// Pack byte offsets, leaving all binding and execution to the same VM.
const seed = arm('binder.t0') + '\n' + arm('reader.t0');
assert(Buffer.byteLength(seed) === seed.length && seed.length < 65536);
const spans = [];
for (const {0: word,1: comment,index} of seed.matchAll(/(\/\/(?=\s|$)[^\n]*)|\S+/g)) {
  if (comment) continue;
  assert(!['"', '"""', '/*', 'i[', 'js{'].includes(word));
  spans.push(index + (index + word.length) * 65536);
}
data += str('reader_source',seed) + '.align 2\nseed_spans: .word ' + [...spans,0].join(',') + '\n';
const scene = ['::readSpan ::makeReader',read('prelude.t0'), process.env.T0_RADIO==='1'?'1 :sharedBoot':'0 :sharedBoot', arm('identity.t0'), process.env.T0_USB_BOOT==='1'?'':'enableMemory &',`stackAddress ${mem.end_values - mem.values} + :stackLimit`,arm('arm64.t0'),arm('compiler.t0'),arm('gc.t0'),arm('types.t0'),read('memory.t0'),read('handoff.t0'),read('main.t0'),...process.argv.slice(2).map(read)].join('\n');
data += str('scene_source',scene);
const parts = [
  Object.entries({...mem, source_bytes:16}).map(([k,v])=>'.equ '+k+', '+v).join('\n'),
  ...['boot','platform','values','vector','handoff','primitives','core','numbers','native'].map(n=>arm(n+'.s')), data
];
if (pipeTest) parts.push(read('tests/pipe.s'));
if (glow) parts.push(read('display.s'),read('playback.s'));
// A register group names exactly the live state of a one-shot continuation.
// keep links a record, resume recycles it. Neither changes NZCV or touches SP.
const macros = new Map();
const source = parts.join('\n.align 3\n')
  .replace(/^\.macro (\w+)\n([\s\S]*?)^\.endm$/gm, (_,name,body) => { macros.set(name,body); return ''; })
  .replace(/^ +(\w+)$/gm, (line,op) => macros.get(op) ?? line)
  .replace(/^ +(keep|resume)(?: +(x[\w, ]*))?$/gm, (_,op,list) => {
  const save = op === 'keep', regs = list ? list.split(/, */) : [];
  assert(regs.length <= 14 && regs.length % 2 === 0);
  assert(!regs.some(r => /^x1[4578]$/.test(r)), 'reserved control register');
  const code = save ? ['mov x17, x30', 'bl keep_control'] : [];
  for (let i = 0; i < regs.length; i += 2)
    code.push((save ? 'stp ' : 'ldp ') + regs[i] + ', ' + regs[i+1] + ', [x18, #' + (8*i) + ']');
  if (!save) code.push('str x15, [x18]', 'mov x15, x18', 'ldr x18, [x18, #112]');
  return code.join('\n');
});
assert(!/\b(?:w?sp)\b/i.test(source.replace(/\/\/.*/g,'')), 'SP is outside the T0 calling convention');
const {buffer, symbols} = assemble(source, {base:0});
assert.equal(symbols.get('vm_start'), 0);
assert.equal(symbols.get('terminal_slot'), 8);
assert.ok(buffer.length < 0x50000);
const shifted = Buffer.from(buffer);
for (const label of ['primitive_table','core_special_table']) {
  for (let i = symbols.get(label); shifted.readBigUInt64LE(i); i+=8) {
    const value = shifted.readBigUInt64LE(i);
    assert.ok(value < buffer.length);
    shifted.writeBigUInt64LE(value+0x80000000n, i);
  }
}
assert.ok(shifted.equals(assemble(source, {base:0x80000000}).buffer), 'unhandled relocation');
writeFileSync('out/payload.bin',buffer);
writeFileSync('out/symbols.json',JSON.stringify(Object.fromEntries(symbols))+'\n');
