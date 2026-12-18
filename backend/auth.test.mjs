import test from 'node:test';
import assert from 'node:assert/strict';
import { generateKeyPairSync, createSign } from 'node:crypto';
import { authenticate, bearerToken, createFirebaseVerifier, AuthError } from './auth.mjs';

const PROJECT = 'laqta-test';
const { privateKey, publicKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
const jwk = { ...publicKey.export({ format: 'jwk' }), kid: 'k1', alg: 'RS256', use: 'sig' };
const NOW = Date.UTC(2026, 11, 7, 12);

function sign(payload, { kid = 'k1', key = privateKey } = {}) {
  const enc = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
  const unsigned = `${enc({ alg: 'RS256', kid, typ: 'JWT' })}.${enc(payload)}`;
  return `${unsigned}.${createSign('RSA-SHA256').update(unsigned).sign(key).toString('base64url')}`;
}
const claims = (over = {}) => ({
  iss: `https://securetoken.google.com/${PROJECT}`,
  aud: PROJECT,
  sub: 'user-1',
  iat: NOW / 1000 - 10,
  exp: NOW / 1000 + 3600,
  phone_number: '+966500000000',
  firebase: { sign_in_provider: 'phone' },
  ...over,
});
function verifier() {
  let fetches = 0;
  const v = createFirebaseVerifier({
    projectId: PROJECT,
    now: () => NOW,
    fetchImpl: async () => {
      fetches++;
      return { ok: true, headers: new Headers({ 'cache-control': 'max-age=600' }), json: async () => ({ keys: [jwk] }) };
    },
  });
  return { v, fetches: () => fetches };
}

test('valid Firebase ID token → user (JWKS cached)', async () => {
  const { v, fetches } = verifier();
  const u = await v(sign(claims()));
  assert.equal(u.uid, 'user-1');
  assert.equal(u.phone, '+966500000000');
  assert.equal(u.provider, 'phone');
  assert.equal(u.anonymous, false);
  await v(sign(claims({ sub: 'user-2' })));
  assert.equal(fetches(), 1);
});

test('anonymous (guest) tokens are recognised', async () => {
  const { v } = verifier();
  const u = await v(sign(claims({ firebase: { sign_in_provider: 'anonymous' } })));
  assert.equal(u.anonymous, true);
});

test('bad tokens are rejected with 401', async () => {
  const { v } = verifier();
  const other = generateKeyPairSync('rsa', { modulusLength: 2048 }).privateKey;
  const cases = [
    ['garbage', 'invalid_token'],
    [sign(claims({ aud: 'someone-else' })), 'invalid_token'],
    [sign(claims({ iss: 'https://evil.example' })), 'invalid_token'],
    [sign(claims({ exp: NOW / 1000 - 3600 })), 'token_expired'],
    [sign(claims({ sub: '' })), 'invalid_token'],
    [sign(claims(), { key: other }), 'invalid_token'],
    [sign(claims(), { kid: 'unknown' }), 'invalid_token'],
  ];
  for (const [token, code] of cases) {
    await assert.rejects(v(token), (e) => e instanceof AuthError && e.status === 401 && e.message === code);
  }
});

const req = (auth) => ({ headers: auth ? { authorization: auth } : {} });

test('bearerToken parses the header', () => {
  assert.equal(bearerToken(req('Bearer abc.def.ghi')), 'abc.def.ghi');
  assert.equal(bearerToken(req('Basic x')), '');
  assert.equal(bearerToken(req()), '');
});

test('middleware: dev mode keeps the anonymous flow', async () => {
  const mock = async (t) => ({ uid: `u:${t}` });
  assert.equal(await authenticate(req(), { required: false, verifier: mock }), null);
  assert.equal(await authenticate(req('Bearer x'), { required: false, verifier: null }), null);
  assert.deepEqual(await authenticate(req('Bearer tok'), { required: false, verifier: mock }), { uid: 'u:tok' });
});

test('middleware: AUTH_REQUIRED demands a valid token', async () => {
  const mock = async (t) => {
    if (t !== 'good') throw new AuthError('invalid_token');
    return { uid: 'u1' };
  };
  await assert.rejects(authenticate(req(), { required: true, verifier: mock }), { message: 'auth_required', status: 401 });
  await assert.rejects(authenticate(req('Bearer bad'), { required: true, verifier: mock }), { message: 'invalid_token' });
  await assert.rejects(authenticate(req('Bearer good'), { required: true, verifier: null }), { status: 503 });
  assert.equal((await authenticate(req('Bearer good'), { required: true, verifier: mock })).uid, 'u1');
});
