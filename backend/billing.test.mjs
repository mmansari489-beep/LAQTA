import test from 'node:test';
import assert from 'node:assert/strict';
import { generateKeyPairSync } from 'node:crypto';
import { accountHash, createBilling, PRODUCTS, serviceAccountTokenSource } from './billing.mjs';
import { createLedger } from './credits.mjs';

const NOW = Date.parse('2026-12-07T08:00:00Z');

/** Fake Play Developer API. `subs` / `products` keyed by token. */
function fakePlay({ subs = {}, products = {} } = {}) {
  const calls = [];
  const fetchImpl = async (url, init = {}) => {
    calls.push({ url, method: init.method || 'GET', auth: init.headers?.Authorization });
    const json = (status, body) => ({ ok: status < 300, status, text: async () => JSON.stringify(body), json: async () => body });
    let m = url.match(/subscriptionsv2\/tokens\/([^/?:]+)$/);
    if (m) return subs[m[1]] ? json(200, subs[m[1]]) : json(404, {});
    m = url.match(/purchases\/products\/[^/]+\/tokens\/([^/?:]+)$/);
    if (m) return products[m[1]] ? json(200, products[m[1]]) : json(404, {});
    if (url.endsWith(':acknowledge')) return json(200, {});
    return json(500, {});
  };
  return { fetchImpl, calls };
}
function setup(play, { configured = true } = {}) {
  const ledger = createLedger({ now: () => NOW });
  const billing = createBilling({
    ledger,
    packageName: 'com.laqta.app',
    tokenSource: configured ? async () => 'access-token' : null,
    fetchImpl: play.fetchImpl,
    now: () => NOW,
  });
  return { ledger, billing };
}
const activeSub = (productId, extra = {}) => ({
  subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE',
  acknowledgementState: 'ACKNOWLEDGEMENT_STATE_PENDING',
  lineItems: [{ productId, expiryTime: '2027-01-07T08:00:00Z' }],
  externalAccountIdentifiers: { obfuscatedExternalAccountId: accountHash('u1') },
  ...extra,
});

test('product catalogue has the 7 store IDs', () => {
  assert.deepEqual(Object.keys(PRODUCTS).sort(), [
    'laqta_business_monthly', 'laqta_business_yearly', 'laqta_premium_monthly',
    'laqta_premium_yearly', 'laqta_pro_monthly', 'laqta_pro_yearly', 'laqta_topup_100',
  ]);
});

test('not configured → 503, unknown product → 400', async () => {
  const { billing } = setup(fakePlay(), { configured: false });
  await assert.rejects(billing.verify('u1', { productId: 'laqta_pro_monthly', purchaseToken: 't' }), { status: 503, message: 'billing_not_configured' });
  await assert.rejects(billing.verify('u1', { productId: 'free_money', purchaseToken: 't' }), { status: 400 });
});

test('active subscription grants the plan and acknowledges', async () => {
  const play = fakePlay({ subs: { s1: activeSub('laqta_premium_yearly') } });
  const { billing, ledger } = setup(play);
  const me = await billing.verify('u1', { productId: 'laqta_premium_yearly', purchaseToken: 's1' });
  assert.equal(me.plan, 'premium');
  assert.equal(me.balance, 1000);
  assert.equal(me.planExpiresAt, '2027-01-07T08:00:00Z');
  assert.equal(ledger.planOf('u1'), 'premium');
  assert.ok(play.calls.some((c) => c.method === 'POST' && c.url.includes('laqta_premium_yearly/tokens/s1:acknowledge')));
  assert.ok(play.calls.every((c) => c.auth === 'Bearer access-token'));
});

test('expired / cancelled subscription is refused', async () => {
  const play = fakePlay({
    subs: { old: activeSub('laqta_pro_monthly', { subscriptionState: 'SUBSCRIPTION_STATE_EXPIRED' }) },
  });
  const { billing, ledger } = setup(play);
  await assert.rejects(billing.verify('u1', { productId: 'laqta_pro_monthly', purchaseToken: 'old' }), { status: 402 });
  assert.equal(ledger.planOf('u1'), 'free');
});

test('purchase from another account is refused', async () => {
  const play = fakePlay({ subs: { s1: activeSub('laqta_pro_monthly') } });
  const { billing } = setup(play);
  await assert.rejects(billing.verify('someone-else', { productId: 'laqta_pro_monthly', purchaseToken: 's1' }), { status: 409 });
});

test('top-up adds 100 credits exactly once', async () => {
  const play = fakePlay({ products: { p1: { purchaseState: 0, acknowledgementState: 0, obfuscatedExternalAccountId: accountHash('u1') } } });
  const { billing } = setup(play);
  const first = await billing.verify('u1', { productId: 'laqta_topup_100', purchaseToken: 'p1' });
  assert.equal(first.balance, 115);
  const again = await billing.verify('u1', { productId: 'laqta_topup_100', purchaseToken: 'p1' });
  assert.equal(again.balance, 115);
  assert.equal(again.alreadyGranted, true);
});

test('pending / unknown purchases are refused', async () => {
  const play = fakePlay({ products: { pend: { purchaseState: 2 } } });
  const { billing } = setup(play);
  await assert.rejects(billing.verify('u1', { productId: 'laqta_topup_100', purchaseToken: 'pend' }), { status: 402 });
  await assert.rejects(billing.verify('u1', { productId: 'laqta_topup_100', purchaseToken: 'nope' }), { status: 400 });
});

test('service account → OAuth token (JWT bearer), cached', async () => {
  const { privateKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
  const creds = { client_email: 'svc@x.iam.gserviceaccount.com', private_key: privateKey.export({ type: 'pkcs8', format: 'pem' }) };
  const seen = [];
  const src = serviceAccountTokenSource(creds, {
    now: () => NOW,
    fetchImpl: async (url, init) => {
      seen.push(new URLSearchParams(init.body));
      return { ok: true, json: async () => ({ access_token: 'ya29.x', expires_in: 3600 }) };
    },
  });
  assert.equal(await src(), 'ya29.x');
  assert.equal(await src(), 'ya29.x');
  assert.equal(seen.length, 1);
  assert.equal(seen[0].get('grant_type'), 'urn:ietf:params:oauth:grant-type:jwt-bearer');
  const claims = JSON.parse(Buffer.from(seen[0].get('assertion').split('.')[1], 'base64url'));
  assert.equal(claims.scope, 'https://www.googleapis.com/auth/androidpublisher');
});
