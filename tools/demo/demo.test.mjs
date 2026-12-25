import assert from 'node:assert/strict';
import test from 'node:test';
import {spawn} from 'node:child_process';
import {dirname} from 'node:path';
import {once} from 'node:events';
import {generateKeyPair, SignJWT} from 'jose';
import {build} from '../../src/arm/build.mjs';
import {authorize, exchange, generate} from './chatgpt.mjs';
import {machine, args, serve} from './qemu.mjs';

test('registration binds the callback, issued client and granted plan permission', async () => {
  const redirect = 'http://127.0.0.1:54321/auth/callback';
  const attempt = authorize('urn:uuid:example', redirect);
  assert.equal(attempt.url.searchParams.get('client_id'), 'dynamic_agent_client');
  assert.equal(attempt.url.searchParams.get('code_challenge_method'), 'S256');
  const query = new URLSearchParams({state:attempt.state, code:'test', client_id:'issued'});
  const {publicKey, privateKey} = await generateKeyPair('RS256');
  const id_token = await new SignJWT({nonce:attempt.nonce}).setProtectedHeader({alg:'RS256'})
    .setIssuer('https://auth.openai.com').setSubject('alice').setAudience('issued')
    .setExpirationTime('5m').sign(privateKey);
  const grant = {id_token, scope:'openid chatgpt.tokens.use.direct', access_token:'test', expires_in:3600};
  const account = await exchange(attempt, query, async form => {
    assert.equal(form.client_id, 'issued');
    assert.equal(form.redirect_uri, redirect);
    assert.equal(form.code_verifier, attempt.verifier);
    return grant;
  }, publicKey);
  assert.equal(account.subject, 'alice');
  assert.equal(authorize('urn:uuid:example', redirect, account).url.searchParams.get('client_id'), 'issued');
  await assert.rejects(exchange(attempt, query, async () => ({...grant, scope:'openid'}), publicKey), /not granted/);
  await assert.rejects(exchange({...attempt, nonce:'wrong'}, query, async () => grant, publicKey), /mismatch/);
  await assert.rejects(exchange({...attempt, state:'wrong'}, query), /invalid callback/);
});

test('incomplete stream reports failure after delivering earlier deltas', async () => {
  const client = {responses:{create: async () => [{type:'response.output_text.delta', delta:'0 cls'}]}};
  const stream = generate(client, 'test', 'hello');
  assert.equal((await stream.next()).value, '0 cls');
  await assert.rejects(stream.next(), /complete/);
});

test('QEMU polls two independent inputs and evaluates streaming T0', {timeout:15000}, async t => {
  const {elf} = build({demo:true, preload:false});
  const {program, display} = machine(true);
  const child = spawn(program, args(elf, display), {cwd:dirname(elf), stdio:['pipe','pipe','inherit','pipe']});
  const stop = new AbortController();
  t.after(() => {stop.abort(); child.kill();});
  const [keyboard, consoleOut, , uart1] = child.stdio;
  let output = '';
  consoleOut.setEncoding('utf8').on('data', chunk => {output += chunk;});
  async function expect(text) {
    while (!output.includes(text)) await once(consoleOut, 'data', {signal:t.signal});
    output = output.slice(output.indexOf(text) + text.length);
  }
  await expect('t0> ');

  // Neither port has to finish a line before the other can run.
  uart1.write('12 3');
  keyboard.write('4 5 + print\r100 ');
  await expect('\r\n9\r\nt0> 100 ');
  uart1.write(' * print\n');
  await expect('36\r\n');
  keyboard.write('1 + print\r');
  await expect('\r\n101\r\nt0> ');

  const calls = [];
  let release;
  const paused = new Promise(resolve => { release = resolve; });
  const client = {responses:{create: async function* (request) {
    calls.push(request);
    const delta = text => ({type:'response.output_text.delta', delta:text});
    if (request.input[0].content === 'abort') {
      yield delta('1 cls 222 print\n0 cls');
      return;
    }
    // Build on a word from the console and make the result available mid-stream.
    yield delta('{ n | n half ');
    yield delta('2 / } compile ::quarter\nwidth half height half width quarter 9 disc\n');
    yield delta('width half height half point print\n');
    await paused;
    yield delta('321 print');
    yield {type:'response.completed'};
  }}};
  const serving = serve(uart1, (q, signal) => generate(client, 'test', q, signal), stop.signal);
  keyboard.write('{ n | n 2 / } ::half \'compiler.t0 include &half compile drop 0 cls " Draw a disc" ask 123 print\r');
  await expect('\r\n123\r\nt0> ');
  await expect('9\r\n');
  assert.equal(calls[0].input[0].content, 'Draw a disc');
  assert.equal(calls[0].store, false);
  assert.equal(calls[0].stream, true);
  keyboard.write('0 cls 50 50 80 quarter 9 disc 65 50 point print\r');
  await expect('\r\n9\r\nt0> ');
  release();
  await expect('321\r\n');
  keyboard.write('" abort" ask\r');
  await expect('222\r\n');
  uart1.write('65 50 point print\n');
  await expect('1\r\n');
  uart1.write('unknownWord\n444 print\n');
  await expect('Error');
  await expect('444\r\n');
  keyboard.write('fb 16711680 poke 0 0 point print\r');
  await expect('\r\n16711680\r\nt0> ');
  child.kill();
  await serving;
});
