/**
 * Server-side credit ledger — the source of truth for plan + balance once
 * users sign in. One small JSON file, written atomically (tmp + rename).
 * Good for a single proxy process; swap for SQLite/Firestore when scaling out.
 *
 * Periods use Saudi time (UTC+3, no DST): free resets every day at 00:00,
 * paid plans every calendar month. Env: LEDGER_FILE (default ./data/ledger.json).
 */
import { existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { dirname } from 'node:path';

export const PLANS = Object.freeze({
  free: { credits: 15, reset: 'daily' },
  pro: { credits: 300, reset: 'monthly' },
  premium: { credits: 1000, reset: 'monthly' },
  business: { credits: 3500, reset: 'monthly' },
});

/** Same table as the app's CreditCosts. Per-minute items are rounded up. */
export const COSTS = Object.freeze({
  photoAd: 5,
  quickEdit: 2,
  background: 5,
  captionsPerMin: 15,
  voicePerMin: 10,
  videoAi: 10,
  videoManual: 5,
});

export function costFor(action, minutes = 1) {
  const mins = Math.max(1, Math.ceil(Number(minutes) || 1));
  switch (action) {
    case 'photoAd':
      return COSTS.photoAd;
    case 'quickEdit':
      return COSTS.quickEdit;
    case 'background':
      return COSTS.background;
    case 'captions':
      return COSTS.captionsPerMin * mins;
    case 'voice':
      return COSTS.voicePerMin * mins;
    case 'videoAi':
      return COSTS.videoAi;
    case 'videoManual':
      return COSTS.videoManual;
    default:
      throw new Error(`unknown_action:${action}`);
  }
}

export class CreditError extends Error {
  constructor(code, status, extra = {}) {
    super(code);
    this.status = status;
    Object.assign(this, extra);
  }
}

const KSA_OFFSET_MS = 3 * 3600_000;

/** Period id + the instant the next period starts (ISO, UTC). */
export function periodFor(plan, nowMs) {
  const reset = (PLANS[plan] || PLANS.free).reset;
  const k = new Date(nowMs + KSA_OFFSET_MS); // wall-clock in KSA, read with getUTC*
  const y = k.getUTCFullYear();
  const m = k.getUTCMonth();
  const d = k.getUTCDate();
  if (reset === 'daily') {
    const next = Date.UTC(y, m, d + 1) - KSA_OFFSET_MS;
    return { id: `d:${y}-${m + 1}-${d}`, resetAt: new Date(next).toISOString() };
  }
  const next = Date.UTC(y, m + 1, 1) - KSA_OFFSET_MS;
  return { id: `m:${y}-${m + 1}`, resetAt: new Date(next).toISOString() };
}

export function createLedger({ file = null, now = () => Date.now() } = {}) {
  let db = { users: {}, purchases: {} };
  if (file && existsSync(file)) {
    try {
      const parsed = JSON.parse(readFileSync(file, 'utf8'));
      db = { users: parsed.users || {}, purchases: parsed.purchases || {} };
    } catch {
      // Corrupt file: keep a copy aside and start clean rather than crash.
      try {
        renameSync(file, `${file}.corrupt-${Date.now()}`);
      } catch {}
    }
  }

  function save() {
    if (!file) return;
    mkdirSync(dirname(file), { recursive: true });
    const tmp = `${file}.tmp`;
    writeFileSync(tmp, JSON.stringify(db));
    renameSync(tmp, file);
  }

  /** Load (creating if needed) and roll expired plans / periods. */
  function account(uid) {
    if (!uid) throw new Error('uid_required');
    const t = now();
    let u = db.users[uid];
    let changed = false;
    if (!u) {
      const p = periodFor('free', t);
      u = { plan: 'free', balance: PLANS.free.credits, periodId: p.id, planExpiresAt: null, createdAt: new Date(t).toISOString() };
      db.users[uid] = u;
      changed = true;
    }
    if (u.plan !== 'free' && u.planExpiresAt && Date.parse(u.planExpiresAt) <= t) {
      u.plan = 'free';
      u.planExpiresAt = null;
      u.productId = null;
      u.periodId = null; // force a refill at the free allowance
      changed = true;
    }
    const p = periodFor(u.plan, t);
    if (u.periodId !== p.id) {
      refill(u, PLANS[u.plan].credits);
      u.periodId = p.id;
      changed = true;
    }
    if (changed) save();
    return u;
  }

  /**
   * New allowance; unused top-up credits carry over (spending uses the
   * allowance first, so the carry is min(bonus, what is left)).
   */
  function refill(u, allowance) {
    const carry = Math.max(0, Math.min(u.bonus || 0, u.balance || 0));
    u.balance = allowance + carry;
    u.bonus = carry;
  }

  function me(uid) {
    const u = account(uid);
    const p = periodFor(u.plan, now());
    return {
      uid,
      plan: u.plan,
      balance: u.balance,
      periodCredits: PLANS[u.plan].credits,
      resetAt: p.resetAt,
      planExpiresAt: u.planExpiresAt || null,
      costs: COSTS,
    };
  }

  return {
    me,
    planOf: (uid) => account(uid).plan,

    /** Deduct before the AI call; returns a refund() for failures. */
    charge(uid, cost) {
      const u = account(uid);
      if (!Number.isInteger(cost) || cost <= 0) throw new Error('invalid_cost');
      if (u.balance < cost) {
        throw new CreditError('insufficient_credits', 402, { credits: me(uid) });
      }
      u.balance -= cost;
      save();
      let refunded = false;
      return () => {
        if (refunded) return;
        refunded = true;
        account(uid).balance += cost;
        save();
      };
    },

    /** Subscription grant/renewal: switch plan and refill to the new allowance. */
    setPlan(uid, plan, { expiresAt = null, productId = null } = {}) {
      if (!PLANS[plan]) throw new Error('invalid_plan');
      const u = account(uid);
      const upgrade = u.plan !== plan;
      u.plan = plan;
      u.planExpiresAt = expiresAt;
      u.productId = productId;
      const p = periodFor(plan, now());
      if (upgrade || u.periodId !== p.id) refill(u, PLANS[plan].credits);
      u.periodId = p.id;
      save();
      return me(uid);
    },

    /** One-off top-up. */
    addCredits(uid, amount) {
      const u = account(uid);
      u.balance += amount;
      u.bonus = (u.bonus || 0) + amount;
      save();
      return me(uid);
    },

    /**
     * Account deletion (DELETE /v1/me): removes the user's record (plan,
     * balance, periods) and every purchase-token → uid mapping stored for
     * them. Returns what was removed. Nothing else is kept here; Google Play
     * keeps its own order records, which we cannot and need not delete.
     * Note: if the same Firebase uid ever came back it would start fresh;
     * a deleted Firebase user gets a new uid anyway.
     */
    deleteUser(uid) {
      if (!uid) throw new Error('uid_required');
      const hadAccount = Object.prototype.hasOwnProperty.call(db.users, uid);
      delete db.users[uid];
      let purchases = 0;
      for (const [token, info] of Object.entries(db.purchases)) {
        if (info && info.uid === uid) {
          delete db.purchases[token];
          purchases++;
        }
      }
      if (hadAccount || purchases) save();
      return { hadAccount, purchases };
    },

    purchase: (token) => db.purchases[token] || null,
    recordPurchase(token, info) {
      db.purchases[token] = { ...info, at: new Date(now()).toISOString() };
      save();
    },
  };
}
