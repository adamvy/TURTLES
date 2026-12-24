// Open-source Sign in with ChatGPT. Only this local process handles credentials.
// https://developers.openai.com/siwc/token-sharing-open-source/sign-in/
import {createHash, randomBytes, randomUUID} from 'node:crypto';
import {createServer} from 'node:http';
import {spawn} from 'node:child_process';
import {once} from 'node:events';
import {homedir} from 'node:os';
import {join} from 'node:path';
import {mkdirSync, readFileSync, writeFileSync, renameSync} from 'node:fs';
import {setTimeout as sleep} from 'node:timers/promises';
import {createRemoteJWKSet, jwtVerify} from 'jose';
import OpenAI from 'openai';
import lockfile from 'proper-lockfile';

const issuer = 'https://auth.openai.com';
const resource = 'https://api.openai.com/v1';
const keys = createRemoteJWKSet(new URL(issuer + '/.well-known/jwks.json'));
const permission = 'chatgpt.tokens.use.direct';
const registration = 'dynamic_agent_client';
const guide = readFileSync(new URL('./guide.txt', import.meta.url), 'utf8');
const random = () => randomBytes(32).toString('base64url');

export function authorize(host, redirect, previous) {
  const state = random(), nonce = random(), verifier = random();
  const url = new URL(issuer + '/api/accounts/authorize');
  url.search = new URLSearchParams({
    client_id: previous?.client_id ?? registration,
    ext_agent_host_id: host,
    ...(previous ? {} : {agent_name_hint: 'TURTLES'}),
    redirect_uri: redirect, response_type: 'code', resource, state, nonce,
    scope: 'openid profile email offline_access resource.invoke ' + permission,
    code_challenge_method: 'S256',
    code_challenge: createHash('sha256').update(verifier).digest('base64url'),
  });
  return {state, nonce, verifier, redirect, url, previous};
}

async function post(path, form) {
  return fetch(issuer + '/api/accounts/oauth/' + path, {
    method: 'POST', body: new URLSearchParams(form),
    redirect: 'error', signal: AbortSignal.timeout(20000),
  });
}

async function token(grant) {
  const res = await post('token', {...grant, resource});
  if (!res.ok) throw Error('ChatGPT authorization failed. Run ./demo --login to reconnect.');
  return res.json();
}

function credentials(identity, grant, prior = {}) {
  const scopes = grant.scope?.split(' ') ?? prior.scopes;
  if (!scopes?.includes(permission)) throw Error('ChatGPT plan usage was not granted. Check your plan and app permissions.');
  if (!grant.access_token || !(grant.expires_in > 0)) throw Error('Incomplete ChatGPT token response.');
  return {...identity, scopes, access_token: grant.access_token,
    refresh_token: grant.refresh_token ?? prior.refresh_token,
    id_token: grant.id_token ?? prior.id_token,
    expires: Date.now() + grant.expires_in * 1000};
}

export async function exchange(attempt, query, request = token, jwks = keys) {
  const {state, nonce, verifier, redirect, previous} = attempt;
  if (query.get('state') !== state || query.has('error') || !query.get('code') ||
      (query.has('iss') && query.get('iss') !== issuer)) throw Error('Sign-in cancelled or invalid callback.');
  const client_id = query.get('client_id') ?? previous?.client_id;
  if (!client_id || client_id === registration || (previous && previous.client_id !== client_id))
    throw Error('Missing or unexpected ChatGPT client registration.');
  const grant = await request({grant_type: 'authorization_code', client_id, code: query.get('code'),
    redirect_uri: redirect, code_verifier: verifier});
  const {payload} = await jwtVerify(grant.id_token, jwks, {issuer, audience: client_id,
    algorithms: ['RS256'], requiredClaims: ['sub', 'exp', 'nonce']});
  if (payload.nonce !== nonce || (previous && previous.subject !== payload.sub))
    throw Error('ChatGPT identity mismatch. Choose a separate --account name.');
  return credentials({client_id, subject: payload.sub, email: payload.email}, grant);
}

async function login(host, previous) {
  const server = createServer();
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const origin = 'http://127.0.0.1:' + server.address().port;
  const attempt = authorize(host, origin + '/auth/callback', previous);
  let timer;
  try {
    const query = await new Promise((resolve, reject) => {
      timer = setTimeout(() => reject(Error('ChatGPT sign-in timed out.')), 180000);
      server.on('request', (req, res) => {
        res.setHeader('Cache-Control', 'no-store');
        res.setHeader('Referrer-Policy', 'no-referrer');
        res.setHeader('Content-Type', 'text/plain; charset=utf-8');
        let url;
        try { url = new URL(req.url, origin); } catch {}
        if (req.method !== 'GET' || req.headers.host !== new URL(origin).host ||
            url?.origin !== origin || url.pathname !== '/auth/callback' ||
            url.searchParams.get('state') !== attempt.state) {
          res.writeHead(400).end('Invalid sign-in callback.');
          return;
        }
        res.end('Return to the TURTLES terminal to check sign-in. You can close this tab.');
        resolve(url.searchParams);
      });
      console.error('Continue with ChatGPT in the browser. If needed, open this URL locally:\n' + attempt.url.href);
      const opener = spawn(process.platform === 'darwin' ? 'open' : 'xdg-open', [attempt.url.href], {stdio: 'ignore'});
      opener.on('error', () => {});
      opener.unref();
    });
    return await exchange(attempt, query);
  } finally {
    clearTimeout(timer);
    server.close();
    server.closeAllConnections();
  }
}

function read(path) {
  try { return JSON.parse(readFileSync(path, 'utf8')); }
  catch (error) { if (error.code !== 'ENOENT') throw error; }
}

function save(path, data) {
  const temp = path + '.' + randomUUID();
  writeFileSync(temp, JSON.stringify(data), {flag: 'wx', mode: 0o600});
  renameSync(temp, path);
}

async function revoke(account) {
  if (!account.refresh_token) return true;
  for (let i = 0; i < 3; i++) {
    if (i) await sleep(300 * i);
    const response = await post('revoke', {client_id: account.client_id, token: account.refresh_token,
      token_type_hint: 'refresh_token'}).catch(() => null);
    if (response?.ok) return true;
    if (response && response.status < 500) break;
  }
  return false;
}

// Serialize read/rotate/write across launchers. Store only in the user's config directory.
export async function session({account, login: force, logout, connected}) {
  const dir = join(process.env.XDG_CONFIG_HOME || join(homedir(), '.config'), 'turtles');
  mkdirSync(dir, {recursive: true, mode: 0o700});
  const path = join(dir, 'chatgpt.json');
  const unlock = await lockfile.lock(dir, {retries: {retries: 5, minTimeout: 100}});
  try {
    const store = read(path) ?? {host: 'urn:uuid:' + randomUUID(), accounts: {}};
    const prev = Object.hasOwn(store.accounts, account) ? store.accounts[account] : undefined;
    if (logout) {
      if (!prev) return;
      const confirmed = await revoke(prev);
      const {client_id, subject, email} = prev;
      store.accounts[account] = {client_id, subject, email};
      save(path, store);
      if (!confirmed) console.error('Local credentials cleared. Check remote access in ChatGPT settings.');
      return;
    }
    if (connected && !prev?.refresh_token && !(prev?.expires > Date.now() + 60000)) throw Error('Signed out. Restart ./demo.');
    if (!force && prev?.access_token && prev.expires > Date.now() + 60000) return prev;
    let next;
    if (!force && prev?.refresh_token) {
      const {client_id, subject, email, refresh_token} = prev;
      const grant = await token({grant_type: 'refresh_token', refresh_token, client_id});
      next = credentials({client_id, subject, email}, grant, prev);
    } else {
      save(path, store);
      next = await login(store.host, prev);
      if (Object.entries(store.accounts).some(([name, a]) => name !== account && a.client_id === next.client_id))
        throw Error('That registration already has an account name. Use the original name.');
    }
    store.accounts[account] = next;
    save(path, store);
    return next;
  } finally { await unlock(); }
}

export async function* generate(client, model, question, signal) {
  const events = await client.responses.create({model, instructions: guide,
    input: [{role: 'user', content: question}], stream: true, store: false}, {signal});
  for await (const event of events) {
    if (event.type === 'response.output_text.delta') yield event.delta;
    if (event.type === 'response.completed') return;
    if (event.type === 'response.failed' || event.type === 'response.incomplete') break;
  }
  throw Error('No complete T0 response.');
}

export async function connect(options) {
  const account = await session(options);
  if (options.logout) return;
  const client = access => new OpenAI({apiKey: access, baseURL: resource, organization: null,
    project: null, adminAPIKey: null, maxRetries: 0, timeout: 90000, logLevel: 'off'});
  const catalog = await client(account.access_token).get('/models');
  if (!Array.isArray(catalog.models)) throw Error('ChatGPT did not return a plan model catalog. Check app access.');
  const models = catalog.models.filter(m => m.visibility === 'list');
  if (options.models) {
    for (const m of models) console.log(m.slug, m.display_name);
    return;
  }
  const model = options.model ?? models[0]?.slug;
  if (!models.some(m => m.slug === model)) throw Error('Choose an available model with ./demo --models.');
  console.error('Using ChatGPT plan · %s · %s · %s', options.account, account.email ?? 'signed in', model);
  console.error('Every ask sends the prompt and T0 drawing guide. Manage usage at https://chatgpt.com/settings/usage');
  return async function* (question, signal) {
    const current = await session({account: options.account, connected:true});
    if (current.client_id !== account.client_id) throw Error('Account changed. Restart TURTLES.');
    yield* generate(client(current.access_token), model, question, signal);
  };
}
