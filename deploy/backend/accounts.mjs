/**
 * Accounts glue for server.mjs: auth + server-side credits + billing routes.
 *
 *   GET  /v1/me              → { plan, balance, resetAt, ... }   (signed-in users)
 *   POST /v1/billing/verify  → validates a Play purchase, grants, returns /v1/me
 *   DELETE /v1/me            → deletes the account record + credit ledger +
 *                              purchase mapping (needs a valid token)
 *   beforeAi(req, input)     → auth, plan from the ledger, charge the cost
 *
 * Dev mode (AUTH_REQUIRED=false, the default): requests without a token keep the
 * old anonymous flow (client `plan`, no server credits). With a valid token the
 * ledger is used even in dev mode.
 */
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { authConfig, authenticate, createFirebaseVerifier } from './auth.mjs';
import { billingConfig, createBilling, serviceAccountTokenSource } from './billing.mjs';
import { costFor, createLedger } from './credits.mjs';

const __dirname = dirname(fileURLToPath(import.meta.url));

export function createAccounts(opts = {}) {
  const env = opts.env || process.env;
  const auth = authConfig(env);
  const required = opts.authRequired ?? auth.required;
  const verifier =
    opts.verifier !== undefined
      ? opts.verifier
      : auth.projectId
        ? createFirebaseVerifier({ projectId: auth.projectId, jwksUrl: auth.jwksUrl })
        : null;
  const ledger =
    opts.ledger || createLedger({ file: env.LEDGER_FILE || join(__dirname, 'data', 'ledger.json'), now: opts.now });
  const bcfg = billingConfig(env);
  const billing =
    opts.billing ||
    createBilling({
      ledger,
      packageName: bcfg.packageName,
      tokenSource: bcfg.credentials ? serviceAccountTokenSource(bcfg.credentials) : null,
    });

  const user = (req) => authenticate(req, { required, verifier });

  return {
    ledger,
    mode: { authRequired: required, auth: Boolean(verifier), billing: billing.configured },

    /** Route handler; returns true when it answered. */
    async handle(req, res, url, { send, readJson, maxBodyBytes = 64 * 1024 }) {
      if (req.method === 'GET' && url.pathname === '/v1/me') {
        const u = await user(req);
        if (!u) {
          // Anonymous dev flow: the app keeps its local credits.
          return send(res, 200, { authenticated: false, ledger: false, authRequired: required }), true;
        }
        return send(res, 200, { authenticated: true, ledger: true, anonymous: u.anonymous, ...ledger.me(u.uid) }), true;
      }
      if (req.method === 'DELETE' && url.pathname === '/v1/me') {
        // Always needs a real user, even in dev mode.
        const u = await authenticate(req, { required: true, verifier });
        const removed = ledger.deleteUser(u.uid);
        return send(res, 200, { deleted: true, ...removed }), true;
      }
      if (req.method === 'POST' && url.pathname === '/v1/billing/verify') {
        const u = await authenticate(req, { required: true, verifier });
        const body = await readJson(req, maxBodyBytes);
        const me = await billing.verify(u.uid, body);
        return send(res, 200, { authenticated: true, ledger: true, ...me }), true;
      }
      return false;
    },

    /**
     * Call before Gemini. Returns { plan, refund, attach }.
     * Throws AuthError (401) or CreditError (402 insufficient_credits).
     */
    async beforeAi(req, input) {
      const u = await user(req);
      if (!u) {
        return { plan: input.plan || 'free', refund() {}, attach: (ad) => ad };
      }
      const plan = ledger.planOf(u.uid); // the stored plan wins over the client's field
      const action = input.action || (input.instruction ? 'quickEdit' : 'photoAd');
      const refund = ledger.charge(u.uid, costFor(action));
      return {
        plan,
        refund,
        attach: (ad) => {
          const me = ledger.me(u.uid);
          return { ...ad, plan, credits: { plan: me.plan, balance: me.balance, resetAt: me.resetAt } };
        },
      };
    },
  };
}
