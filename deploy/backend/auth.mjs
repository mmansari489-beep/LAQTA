/**
 * Firebase ID-token verification (no firebase-admin dependency).
 *
 * Firebase ID tokens are RS256 JWTs signed by Google. We fetch the public keys
 * (JWKS) once, cache them per Cache-Control, and check iss/aud/exp/iat/sub as
 * documented in "Verify ID tokens using a third-party JWT library".
 *
 * Env:
 *   FIREBASE_PROJECT_ID   enables verification (e.g. "laqta-app")
 *   AUTH_REQUIRED         "true" → every AI/billing call needs a valid token.
 *                         default "false" (dev): no token = anonymous legacy flow.
 */
import { createPublicKey, verify as cryptoVerify } from 'node:crypto';

export const FIREBASE_JWKS_URL =
  'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';

export class AuthError extends Error {
  constructor(code, status = 401) {
    super(code);
    this.status = status;
  }
}

export function authConfig(env = process.env) {
  return {
    projectId: (env.FIREBASE_PROJECT_ID || '').trim(),
    required: String(env.AUTH_REQUIRED || 'false').toLowerCase() === 'true',
    jwksUrl: env.FIREBASE_JWKS_URL || FIREBASE_JWKS_URL,
  };
}

function b64urlJson(part) {
  return JSON.parse(Buffer.from(part, 'base64url').toString('utf8'));
}

/**
 * Returns `async (idToken) => user` or throws AuthError.
 * `fetchImpl` and `now` are injectable for tests.
 */
export function createFirebaseVerifier({
  projectId,
  jwksUrl = FIREBASE_JWKS_URL,
  fetchImpl = fetch,
  now = () => Date.now(),
  clockSkewSec = 60,
}) {
  if (!projectId) throw new Error('FIREBASE_PROJECT_ID missing');
  let cache = { keys: new Map(), expires: 0 };

  async function keys(force = false) {
    if (!force && cache.keys.size && now() < cache.expires) return cache.keys;
    const res = await fetchImpl(jwksUrl);
    if (!res.ok) throw new AuthError('jwks_unavailable', 503);
    const body = await res.json();
    const map = new Map();
    for (const jwk of body.keys || []) {
      if (jwk.kid) map.set(jwk.kid, createPublicKey({ key: jwk, format: 'jwk' }));
    }
    const cc = typeof res.headers?.get === 'function' ? res.headers.get('cache-control') || '' : '';
    const maxAge = Number((cc.match(/max-age=(\d+)/) || [])[1] || 3600);
    cache = { keys: map, expires: now() + maxAge * 1000 };
    return map;
  }

  return async function verifyIdToken(token) {
    const parts = String(token || '').split('.');
    if (parts.length !== 3) throw new AuthError('invalid_token');
    let header;
    let payload;
    try {
      header = b64urlJson(parts[0]);
      payload = b64urlJson(parts[1]);
    } catch {
      throw new AuthError('invalid_token');
    }
    if (header.alg !== 'RS256' || !header.kid) throw new AuthError('invalid_token');
    let keyMap = await keys();
    if (!keyMap.has(header.kid)) keyMap = await keys(true); // key rotation
    const key = keyMap.get(header.kid);
    if (!key) throw new AuthError('invalid_token');
    const ok = cryptoVerify(
      'RSA-SHA256',
      Buffer.from(`${parts[0]}.${parts[1]}`),
      key,
      Buffer.from(parts[2], 'base64url'),
    );
    if (!ok) throw new AuthError('invalid_token');

    const t = Math.floor(now() / 1000);
    if (payload.aud !== projectId) throw new AuthError('invalid_token');
    if (payload.iss !== `https://securetoken.google.com/${projectId}`) throw new AuthError('invalid_token');
    if (typeof payload.exp !== 'number' || payload.exp + clockSkewSec < t) throw new AuthError('token_expired');
    if (typeof payload.iat !== 'number' || payload.iat - clockSkewSec > t) throw new AuthError('invalid_token');
    if (typeof payload.sub !== 'string' || !payload.sub || payload.sub.length > 128) {
      throw new AuthError('invalid_token');
    }
    const provider = payload.firebase?.sign_in_provider || 'unknown';
    return {
      uid: payload.sub,
      phone: payload.phone_number || null,
      email: payload.email || null,
      name: payload.name || null,
      provider,
      anonymous: provider === 'anonymous',
    };
  };
}

export function bearerToken(req) {
  const h = req.headers?.authorization || req.headers?.Authorization || '';
  const m = String(h).match(/^Bearer\s+(.+)$/i);
  return m ? m[1].trim() : '';
}

/**
 * Auth middleware. Returns the user, or null for the anonymous dev flow.
 *   required=false, no token          → null (legacy/dev flow keeps working)
 *   required=false, token, no verifier → null (Firebase not set up yet)
 *   token present + verifier           → verified user, or AuthError(401)
 *   required=true, no token/verifier   → AuthError(401 auth_required / 503)
 */
export async function authenticate(req, { required = false, verifier = null } = {}) {
  const token = bearerToken(req);
  if (!token) {
    if (required) throw new AuthError('auth_required');
    return null;
  }
  if (!verifier) {
    if (required) throw new AuthError('auth_not_configured', 503);
    return null;
  }
  return verifier(token);
}
