import http from 'node:http';
import test from 'node:test';
import assert from 'node:assert/strict';
import { createApp } from './server.mjs';
import { createAccounts } from './accounts.mjs';
import { AuthError } from './auth.mjs';
import { createLedger } from './credits.mjs';

// Mocked verifier: "Bearer user:<uid>" is valid, anything else is not.
const verifier = async (t) => {
  const m = String(t).match(/^user:(.+)$/);
  if (!m) throw new AuthError('invalid_token');
  return { uid: m[1], anonymous: m[1].startsWith('anon') };
};

async function withServer({ authRequired = false, ledger = createLedger(), billing, apiKey = '', geminiBase } = {}, fn) {
  const accounts = createAccounts({ authRequired, verifier, ledger, billing, env: {} });
  const server = createApp({ apiKey, accounts, ...(geminiBase ? { geminiBase } : {}) });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const base = `http://127.0.0.1:${server.address().port}`;
  try {
    await fn(base, ledger);
  } finally {
    server.close();
  }
}
const gen = (base, body, token) =>
  fetch(`${base}/v1/ads/generate`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: JSON.stringify({ platform: 'haraj', tone: 'saudi', ...body }),
  });
const me = (base, token) => fetch(`${base}/v1/me`, { headers: token ? { Authorization: `Bearer ${token}` } : {} });

test('dev mode: no token keeps the old anonymous flow', () =>
  withServer({}, async (base) => {
    const r = await gen(base, { plan: 'premium' });
    assert.equal(r.status, 200);
    const j = await r.json();
    assert.equal(j.plan, 'premium');
    assert.equal(j.credits, undefined);
    const m = await (await me(base)).json();
    assert.deepEqual(m, { authenticated: false, ledger: false, authRequired: false });
  }));

test('AUTH_REQUIRED: no / bad token → 401', () =>
  withServer({ authRequired: true }, async (base) => {
    assert.equal((await gen(base, {})).status, 401);
    assert.equal((await gen(base, {}, 'forged')).status, 401);
    assert.equal((await me(base)).status, 401);
  }));

test('signed in: /v1/me, generate costs 3, edit costs 2, 402 when empty', () =>
  withServer({ authRequired: true }, async (base) => {
    const t = 'user:u1';
    let m = await (await me(base, t)).json();
    assert.equal(m.authenticated, true);
    assert.equal(m.plan, 'free');
    assert.equal(m.balance, 15);
    assert.ok(m.resetAt);
    const r = await gen(base, { plan: 'business' }, t);
    const ad = await r.json();
    assert.equal(ad.plan, 'free', 'stored plan beats the client field');
    assert.equal(ad.credits.balance, 12);
    const e = await gen(base, { instruction: 'shorter', previous: { title: 't', description: 'd' } }, t);
    assert.equal((await e.json()).credits.balance, 10);
    await gen(base, {}, t);
    await gen(base, {}, t);
    await gen(base, {}, t);
    assert.equal((await gen(base, {}, t)).status, 402);
    m = await (await me(base, t)).json();
    assert.equal(m.balance, 1);
  }));

test('failed AI call refunds the charge', async () => {
  const fake = http.createServer((req, res) => {
    req.resume();
    req.on('end', () => res.writeHead(500, { 'Content-Type': 'application/json' }).end('{}'));
  });
  await new Promise((r) => fake.listen(0, '127.0.0.1', r));
  try {
    await withServer({ apiKey: 'k', geminiBase: `http://127.0.0.1:${fake.address().port}` }, async (base, ledger) => {
      const r = await gen(base, {}, 'user:u2');
      assert.equal(r.status, 502);
      assert.equal(ledger.me('u2').balance, 15);
    });
  } finally {
    fake.close();
  }
});

test('the stored plan picks the Gemini model', async () => {
  const models = [];
  const fake = http.createServer((req, res) => {
    models.push(decodeURIComponent(req.url.split('/models/')[1].split(':')[0]));
    req.resume();
    req.on('end', () => {
      const text = JSON.stringify({ title: 'x', description: 'y', hashtags: ['a'], suggested_price: 10, best_time: 'z' });
      res.writeHead(200, { 'Content-Type': 'application/json' }).end(JSON.stringify({ candidates: [{ content: { parts: [{ text }] } }] }));
    });
  });
  await new Promise((r) => fake.listen(0, '127.0.0.1', r));
  try {
    const ledger = createLedger();
    ledger.setPlan('biz', 'business');
    await withServer({ ledger, apiKey: 'k', geminiBase: `http://127.0.0.1:${fake.address().port}` }, async (base) => {
      const a = await (await gen(base, { plan: 'free' }, 'user:biz')).json();
      const b = await (await gen(base, { plan: 'business' }, 'user:freebie')).json();
      assert.equal(a.plan, 'business');
      assert.equal(b.plan, 'free');
    });
    assert.equal(models.length, 2);
    assert.notEqual(models[0], models[1], 'business and free use different models');
  } finally {
    fake.close();
  }
});

test('billing verify: needs a user, grants, returns /v1/me', async () => {
  const ledger = createLedger();
  const billing = {
    configured: true,
    async verify(uid, body) {
      assert.equal(body.productId, 'laqta_pro_monthly');
      return ledger.setPlan(uid, 'pro');
    },
  };
  await withServer({ ledger, billing }, async (base) => {
    const post = (token) =>
      fetch(`${base}/v1/billing/verify`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
        body: JSON.stringify({ productId: 'laqta_pro_monthly', purchaseToken: 'tok', source: 'google_play' }),
      });
    assert.equal((await post()).status, 401, 'even in dev mode');
    const r = await post('user:u9');
    assert.equal(r.status, 200);
    const j = await r.json();
    assert.equal(j.plan, 'pro');
    assert.equal(j.balance, 120);
  });
});
