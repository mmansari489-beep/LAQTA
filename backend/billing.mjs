/**
 * Google Play purchase verification (Play Developer API v3), behind config.
 *
 * Env:
 *   PLAY_PACKAGE_NAME                     default com.laqta.app
 *   GOOGLE_PLAY_SERVICE_ACCOUNT_FILE      path to the service-account JSON key, or
 *   GOOGLE_PLAY_SERVICE_ACCOUNT_JSON      the JSON itself
 * Without credentials every verify answers 503 billing_not_configured.
 */
import { createHash, createSign } from 'node:crypto';
import { existsSync, readFileSync } from 'node:fs';

export const PRODUCTS = Object.freeze({
  laqta_pro_monthly: { type: 'subs', plan: 'pro' },
  laqta_pro_yearly: { type: 'subs', plan: 'pro' },
  laqta_premium_monthly: { type: 'subs', plan: 'premium' },
  laqta_premium_yearly: { type: 'subs', plan: 'premium' },
  laqta_business_monthly: { type: 'subs', plan: 'business' },
  laqta_business_yearly: { type: 'subs', plan: 'business' },
  laqta_topup_100: { type: 'inapp', credits: 100 },
});

const API = 'https://androidpublisher.googleapis.com/androidpublisher/v3/applications';
const TOKEN_URL = 'https://oauth2.googleapis.com/token';
const SCOPE = 'https://www.googleapis.com/auth/androidpublisher';

export class BillingError extends Error {
  constructor(code, status) {
    super(code);
    this.status = status;
  }
}

/** What the app sends as obfuscatedAccountId: sha256(uid), hex. */
export const accountHash = (uid) => createHash('sha256').update(String(uid)).digest('hex');

export function billingConfig(env = process.env) {
  let credentials = null;
  try {
    if (env.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON) {
      credentials = JSON.parse(env.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON);
    } else if (env.GOOGLE_PLAY_SERVICE_ACCOUNT_FILE && existsSync(env.GOOGLE_PLAY_SERVICE_ACCOUNT_FILE)) {
      credentials = JSON.parse(readFileSync(env.GOOGLE_PLAY_SERVICE_ACCOUNT_FILE, 'utf8'));
    }
  } catch {
    credentials = null;
  }
  return { packageName: env.PLAY_PACKAGE_NAME || 'com.laqta.app', credentials };
}

/** OAuth access token from a service account (JWT bearer grant), cached. */
export function serviceAccountTokenSource(credentials, { fetchImpl = fetch, now = () => Date.now() } = {}) {
  let cached = { token: '', expires: 0 };
  return async () => {
    if (cached.token && now() < cached.expires - 60_000) return cached.token;
    const iat = Math.floor(now() / 1000);
    const enc = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
    const unsigned = `${enc({ alg: 'RS256', typ: 'JWT' })}.${enc({
      iss: credentials.client_email,
      scope: SCOPE,
      aud: credentials.token_uri || TOKEN_URL,
      iat,
      exp: iat + 3600,
    })}`;
    const sig = createSign('RSA-SHA256').update(unsigned).sign(credentials.private_key).toString('base64url');
    const res = await fetchImpl(credentials.token_uri || TOKEN_URL, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
        assertion: `${unsigned}.${sig}`,
      }).toString(),
    });
    if (!res.ok) throw new BillingError('play_auth_failed', 502);
    const body = await res.json();
    cached = { token: body.access_token, expires: now() + (body.expires_in || 3600) * 1000 };
    return cached.token;
  };
}

/**
 * createBilling({ ledger, packageName, tokenSource, fetchImpl, now })
 * `tokenSource` null => not configured.
 */
export function createBilling({ ledger, packageName = 'com.laqta.app', tokenSource = null, fetchImpl = fetch, now = () => Date.now() }) {
  async function call(method, path) {
    const token = await tokenSource();
    const res = await fetchImpl(`${API}/${encodeURIComponent(packageName)}/${path}`, {
      method,
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      ...(method === 'POST' ? { body: '{}' } : {}),
    });
    if (res.status === 404 || res.status === 400 || res.status === 410) {
      throw new BillingError('purchase_not_found', 400);
    }
    if (!res.ok) throw new BillingError(`play_http_${res.status}`, 502);
    const text = await res.text();
    return text ? JSON.parse(text) : {};
  }

  function checkOwner(uid, obfuscated) {
    if (obfuscated && obfuscated !== accountHash(uid)) {
      throw new BillingError('purchase_owned_by_other', 409);
    }
  }

  async function verifySubscription(uid, productId, purchaseToken, product) {
    const sub = await call('GET', `purchases/subscriptionsv2/tokens/${encodeURIComponent(purchaseToken)}`);
    checkOwner(uid, sub.externalAccountIdentifiers?.obfuscatedExternalAccountId);
    const state = sub.subscriptionState;
    const active = state === 'SUBSCRIPTION_STATE_ACTIVE' || state === 'SUBSCRIPTION_STATE_IN_GRACE_PERIOD';
    const item = (sub.lineItems || []).find((l) => l.productId === productId) || (sub.lineItems || [])[0];
    const expiresAt = item?.expiryTime || null;
    if (!active || !expiresAt || Date.parse(expiresAt) <= now()) {
      throw new BillingError('subscription_not_active', 402);
    }
    if (sub.acknowledgementState === 'ACKNOWLEDGEMENT_STATE_PENDING') {
      await call('POST', `purchases/subscriptions/${encodeURIComponent(productId)}/tokens/${encodeURIComponent(purchaseToken)}:acknowledge`);
    }
    ledger.recordPurchase(purchaseToken, { uid, productId, type: 'subs', expiresAt });
    return ledger.setPlan(uid, product.plan, { expiresAt, productId });
  }

  async function verifyProduct(uid, productId, purchaseToken, product) {
    const p = await call('GET', `purchases/products/${encodeURIComponent(productId)}/tokens/${encodeURIComponent(purchaseToken)}`);
    checkOwner(uid, p.obfuscatedExternalAccountId);
    if (p.purchaseState !== 0) throw new BillingError('purchase_not_completed', 402);
    if (p.acknowledgementState === 0) {
      await call('POST', `purchases/products/${encodeURIComponent(productId)}/tokens/${encodeURIComponent(purchaseToken)}:acknowledge`);
    }
    ledger.recordPurchase(purchaseToken, { uid, productId, type: 'inapp' });
    return ledger.addCredits(uid, product.credits);
  }

  return {
    configured: Boolean(tokenSource),

    async verify(uid, body = {}) {
      const productId = String(body.productId || '');
      const purchaseToken = String(body.purchaseToken || '');
      const product = PRODUCTS[productId];
      if (!product) throw new BillingError('unknown_product', 400);
      if (!purchaseToken || purchaseToken.length > 4096) throw new BillingError('invalid_purchase_token', 400);
      if (!tokenSource) throw new BillingError('billing_not_configured', 503);

      const seen = ledger.purchase(purchaseToken);
      if (seen && seen.uid !== uid) throw new BillingError('purchase_owned_by_other', 409);
      // A consumable is granted exactly once; re-sending it is a no-op.
      if (seen && product.type === 'inapp') return { ...ledger.me(uid), alreadyGranted: true };
      // Subscriptions re-verify (renewals keep the same token and push expiry forward).
      return product.type === 'subs'
        ? verifySubscription(uid, productId, purchaseToken, product)
        : verifyProduct(uid, productId, purchaseToken, product);
    },
  };
}
