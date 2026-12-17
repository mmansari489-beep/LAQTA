import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { createLedger, costFor, periodFor, COSTS } from './credits.mjs';

const at = (iso) => () => Date.parse(iso);

test('cost table matches the app', () => {
  assert.deepEqual(COSTS, { photoAd: 5, quickEdit: 2, background: 5, captionsPerMin: 15, voicePerMin: 10, videoAi: 10, videoManual: 5 });
  assert.equal(costFor('videoAi'), 10);
  assert.equal(costFor('videoManual'), 5);
  assert.equal(costFor('photoAd'), 5);
  assert.equal(costFor('quickEdit'), 2);
  assert.equal(costFor('background'), 5);
  assert.equal(costFor('captions', 2.2), 45);
  assert.equal(costFor('voice', 0.5), 10);
  assert.throws(() => costFor('nope'));
});

test('periods use Saudi time', () => {
  // 21:30 UTC = 00:30 next day in Riyadh
  const p = periodFor('free', Date.parse('2026-12-06T21:30:00Z'));
  assert.equal(p.id, 'd:2026-12-7');
  assert.equal(p.resetAt, '2026-12-07T21:00:00.000Z');
  const m = periodFor('pro', Date.parse('2026-12-31T22:00:00Z'));
  assert.equal(m.id, 'm:2027-1');
});

test('new user: free 15/day, charge, refund, daily reset', () => {
  let now = Date.parse('2026-12-07T08:00:00Z');
  const l = createLedger({ now: () => now });
  assert.equal(l.me('u').balance, 15);
  const refund = l.charge('u', 5);
  assert.equal(l.me('u').balance, 10);
  refund();
  refund(); // idempotent
  assert.equal(l.me('u').balance, 15);
  l.charge('u', 5);
  l.charge('u', 5);
  l.charge('u', 5);
  assert.throws(() => l.charge('u', 2), { message: 'insufficient_credits', status: 402 });
  now += 24 * 3600_000;
  assert.equal(l.me('u').balance, 15);
});

test('subscription grant, monthly refill, expiry back to free', () => {
  let now = Date.parse('2026-12-07T08:00:00Z');
  const l = createLedger({ now: () => now });
  l.charge('u', 5);
  const me = l.setPlan('u', 'premium', { expiresAt: '2027-01-07T08:00:00Z', productId: 'laqta_premium_monthly' });
  assert.equal(me.plan, 'premium');
  assert.equal(me.balance, 1000);
  assert.equal(me.resetAt, '2026-12-31T21:00:00.000Z');
  l.charge('u', 100);
  now = Date.parse('2027-01-02T08:00:00Z');
  assert.equal(l.me('u').balance, 1000, 'new month refills');
  now = Date.parse('2027-01-08T08:00:00Z');
  const after = l.me('u');
  assert.equal(after.plan, 'free');
  assert.equal(after.balance, 15);
});

test('top-up credits carry over a reset while unused', () => {
  let now = Date.parse('2026-12-07T08:00:00Z');
  const l = createLedger({ now: () => now });
  l.addCredits('u', 100);
  assert.equal(l.me('u').balance, 115);
  l.charge('u', 10);
  now += 24 * 3600_000;
  assert.equal(l.me('u').balance, 115, '15 allowance + 100 unused top-up');
});

test('persists to a JSON file and survives a corrupt one', () => {
  const dir = mkdtempSync(join(tmpdir(), 'ledger-'));
  const file = join(dir, 'ledger.json');
  const now = at('2026-12-07T08:00:00Z');
  const a = createLedger({ file, now });
  a.setPlan('u', 'pro');
  a.charge('u', 5);
  a.recordPurchase('tok', { uid: 'u', productId: 'laqta_pro_monthly' });
  const b = createLedger({ file, now });
  assert.equal(b.me('u').plan, 'pro');
  assert.equal(b.me('u').balance, 295);
  assert.equal(b.purchase('tok').uid, 'u');
  assert.ok(JSON.parse(readFileSync(file, 'utf8')).users.u);
  writeFileSync(file, '{broken');
  const c = createLedger({ file, now });
  assert.equal(c.me('x').balance, 15);
});
