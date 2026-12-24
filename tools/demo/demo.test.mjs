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

test('QEMU console, UART1, synchronous evaluation and framebuffer reads', {timeout:15000}, async t => {
  const {elf} = build({demo:true});
  const {program, display} = machine(true);
  const child = spawn(program, args(elf, display), {cwd:dirname(elf), stdio:['pipe','pipe','inherit','pipe']});
  const stop = new AbortController();
  t.after(() => {stop.abort(); child.kill();});
  const calls = [];
  let output = '';
  const client = {responses:{create: async function* (request) {
    calls.push(request);
    const delta = text => ({type:'response.output_text.delta', delta:text});
    if (request.input[0].content === 'abort') {
      yield delta('1 cls\n0 cls');
      return;
    }
    if (request.input[0].content === 'error') {
      yield delta('unknownWord\n2 cls\n');
    } else {
      yield delta('{ x y | x y 45 ');
      yield delta('9 disc } ::dot\n160 100 dot\n160 100 point print\n');
      // Wait for output before sending the final delta. Buffering the full
      // response in either the guest or launcher would deadlock this test.
      while (!output.includes('\r\n9\r\n')) await once(child.stdout, 'data', {signal:t.signal});
      yield delta('3 4 + print');
    }
    yield {type:'response.completed'};
  }}};
  const serving = serve(child.stdio[3], (q, signal) => generate(client, 'test', q, signal), stop.signal);
  child.stdout.setEncoding('utf8').on('data', chunk => {output += chunk;});
  async function command(line) {
    output = '';
    if (line) child.stdin.write(line + '\r');
    while (!output.endsWith('t0> ')) await once(child.stdout, 'data', {signal: t.signal});
    return output;
  }
  assert.doesNotMatch(await command(), /unavailable|HALTED/);
  assert.match(await command('width print height print stride print'), /\r\n320\r\n200\r\n1280\r\n/);
  await command('0 cls');
  assert.match(await command('" Draw a disc" ask 160 100 point print'), /\r\n9\r\n7\r\n9\r\n/);
  assert.equal(calls.length, 1);
  assert.equal(calls[0].input[0].content, 'Draw a disc');
  assert.equal(calls[0].store, false);
  assert.equal(calls[0].stream, true);
  assert.match(await command('160 100 point print'), /\r\n9\r\n/);
  assert.match(await command('50 50 dot 50 50 point print'), /\r\n9\r\n/);
  assert.match(await command('" abort" ask 160 100 point print'), /\r\n1\r\n/);
  assert.match(await command('" error" ask'), /Error/);
  assert.match(await command('" retry" ask 0 0 point print'), /\r\n1\r\n/);
  assert.match(await command('fb 16711680 poke 0 0 point print'), /\r\n16711680\r\n/);
  child.kill();
  await serving;
});
