import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { createApp } from './server.mjs';
import { createAccounts } from './accounts.mjs';
import { AuthError } from './auth.mjs';
import { createLedger } from './credits.mjs';

const verifier = async (t) => {
  const m = String(t).match(/^user:(.+)$/);
  if (!m) throw new AuthError('invalid_token');
  return { uid: m[1], anonymous: m[1].startsWith('anon') };
};

async function withServer({ authRequired = false, ledger = createLedger() } = {}, fn) {
  const accounts = createAccounts({ authRequired, verifier, ledger, env: {} });
  const server = createApp({ apiKey: '', accounts });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const base = `http://127.0.0.1:${server.address().port}`;
  try {
    await fn(base, ledger);
  } finally {
    server.close();
  }
}
const del = (base, token) =>
  fetch(`${base}/v1/me`, { method: 'DELETE', headers: token ? { Authorization: `Bearer ${token}` } : {} });
const me = (base, token) => fetch(`${base}/v1/me`, { headers: token ? { Authorization: `Bearer ${token}` } : {} });

test('DELETE /v1/me: no or bad token → 401, nothing deleted', () =>
  withServer({}, async (base, ledger) => {
    ledger.me('keep');
    assert.equal((await del(base)).status, 401);
    assert.equal((await del(base, 'forged')).status, 401);
    assert.equal(ledger.me('keep').balance, 15);
  }));

test('DELETE /v1/me: removes account, credits and only that user\'s purchases', () =>
  withServer({ authRequired: true }, async (base, ledger) => {
    ledger.setPlan('u1', 'premium');
    ledger.addCredits('u1', 100);
    ledger.recordPurchase('tok-sub-u1', { uid: 'u1', productId: 'laqta_premium_monthly', type: 'subs' });
    ledger.recordPurchase('tok-top-u1', { uid: 'u1', productId: 'laqta_topup_100', type: 'inapp' });
    ledger.recordPurchase('tok-u2', { uid: 'u2', productId: 'laqta_pro_monthly', type: 'subs' });
    ledger.setPlan('u2', 'pro');

    const r = await del(base, 'user:u1');
    assert.equal(r.status, 200);
    assert.deepEqual(await r.json(), { deleted: true, hadAccount: true, purchases: 2 });
    assert.equal(ledger.purchase('tok-sub-u1'), null);
    assert.equal(ledger.purchase('tok-top-u1'), null);
    assert.equal(ledger.purchase('tok-u2').uid, 'u2', "other users' purchases stay");
    assert.equal(ledger.me('u2').plan, 'pro');

    // Coming back with the same uid starts fresh as a new free account.
    const m = await (await me(base, 'user:u1')).json();
    assert.equal(m.plan, 'free');
    assert.equal(m.balance, 15);

    // Deleting again (no record) is fine.
    const again = await del(base, 'user:u1');
    assert.equal(again.status, 200);
  }));

test('DELETE /v1/me: anonymous guest token can delete its own record', () =>
  withServer({}, async (base, ledger) => {
    ledger.charge('anon1', 5);
    const r = await del(base, 'user:anon1');
    assert.equal(r.status, 200);
    assert.equal((await r.json()).hadAccount, true);
  }));

test('deleteUser persists to the ledger file', () => {
  const file = join(mkdtempSync(join(tmpdir(), 'laqta-del-')), 'ledger.json');
  const ledger = createLedger({ file });
  ledger.setPlan('u1', 'pro');
  ledger.recordPurchase('tok', { uid: 'u1', productId: 'laqta_pro_monthly', type: 'subs' });
  ledger.deleteUser('u1');
  const db = JSON.parse(readFileSync(file, 'utf8'));
  assert.deepEqual(db.users, {});
  assert.deepEqual(db.purchases, {});
});
