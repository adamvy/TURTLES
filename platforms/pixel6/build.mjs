import {readFileSync, writeFileSync} from 'node:fs';
import assert from 'node:assert/strict';
import {assemble} from './src/arm/assembler.mjs';
const read = name => readFileSync(name,'utf8');
const arm = name => read('src/arm/'+name);
const mem = {
  values: 0x60000, end_values: 0xe0000,
  native_limit: 0xf0000, native_top: 0x120000, arena: 0x160000,
  heap: 0x600000, heap_limit: 0xc00000,
};
function str(name, text) {
  const b = Buffer.from(text);
  return '.align 3\n' + name + ': .quad ' + b.length + '\n .byte ' + [...b, 0].join(',') + '\n';
}

const baseWords = {
  bitXor:'bit_xor', bitAnd:'bit_and',
  '+': 'add', '-': 'sub', '*': 'mul', '/': 'div', mod: 'mod', '^': 'pow', '%': 'percent',
  '=': 'equal', '!=': 'not_equal', '<': 'less', '<=': 'less_equal', '>': 'greater', '>=': 'greater_equal',
  '!': 'not', '&': 'and', '|': 'or', '&&': 'lazy_and', '||': 'lazy_or', if: 'if', ifelse: 'ifelse', while: 'while',
  '()': 'call', eval: 'eval', print: 'print', debugger: 'debugger', const: 'const', ';': 'semicolon', parseInt: 'parse_int',
  cacheOn:'cache_on', bootEL:'boot_el', wifiPhyPower:'wifi_phy_power',
  'bytes$':'bytes_string', waitTicks:'wait_ticks', arenaLeft:'arena_left', ticks:'ticks', tickRate:'tick_rate', imageBase:'image_base', fence:'fence',
  address:'address', elementBytes:'element_bytes', view:'view', bootTree:'boot_tree',
  vector:'vector',
  pick: 'pick', '[': 'array_start', ']': 'array_end', '@': 'get', ':@': 'set', len: 'len', byteLen: 'len',
  '[]WithValue': 'array_value', '[]WithFn': 'array_fn',
  '+$': 'concat', '=$': 'string_equal', '$<': 'string_less', '$<=': 'string_less_equal',
  '$>': 'string_greater', '$>=': 'string_greater_equal', strlen: 'string_len',
  'print$': 'string_print', '>$': 'to_string', '$indexOf': 'string_index_of',
  charAt: 'char_at', nextCharPos: 'next_char_pos', charCode: 'char_code', indexOf: 'index_of', depth: 'depth', clear: 'clear', reset: 'reset', include: 'include',
};

const words = {...baseWords, fetch64:'fetch64', install:'install',
  source:'source', frameEntry:'frame_entry', stackAddress:'stack_address'};
const pipeTest = process.env.T0_PIPE_TEST === '1';
if (pipeTest) Object.assign(words, {receiveTest:'receive_test',sendTest:'send_test'});
let data = '.align 3\nprimitive_table:\n';
for (const [i, op] of Object.values(words).entries()) data += ' .quad name_' + i + ', prim_' + op + '\n';
data += ' .quad 0, 0\n';
Object.keys(words).forEach((name, i) => { data += str('name_' + i, name); });
data += str('str_array_marker', '__arrayStart__') + str('str_empty', '');

const scene = [read('prelude.t0'), process.env.T0_RADIO==='1'?'1 :sharedBoot':'0 :sharedBoot', arm('identity.t0'), process.env.T0_USB_BOOT==='1'?'':'enableMemory &',arm('compiler.t0'),read('memory.t0'),read('handoff.t0'),read('main.t0'),...process.argv.slice(2).map(read)].join('\n');
data += str('scene_source',scene);
const parts = [
  Object.entries({...mem, source_bytes:16}).map(([k,v])=>'.equ '+k+', '+v).join('\n'),
  ...['boot','platform','values','vector','handoff','primitives','core','numbers','native'].map(n=>arm(n+'.s')), data
];
if (pipeTest) parts.push(read('tests/pipe.s'));
const source = parts.join('\n.align 3\n');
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
if (pipeTest) {
  writeFileSync('out/pipe.bin',buffer);
  process.exit(0);
}
writeFileSync('out/payload.bin',buffer);
writeFileSync('out/symbols.json',JSON.stringify(Object.fromEntries(symbols))+'\n');
