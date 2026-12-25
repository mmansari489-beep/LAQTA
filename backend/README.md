# وكيل لقطة لجيمناي (Laqta Gemini proxy)

السيرفر الوحيد اللي يتكلم مع جيمناي. تطبيق الجوال **ما** فيه مفتاح ولا يطلب جيمناي مباشرة. بدون أي مكتبات خارجية (Node ‎≥ 20 فقط).

## التشغيل محليًا

```bash
cp .env.example .env     # اختياري: حط GEMINI_API_KEY
node server.mjs          # http://0.0.0.0:8787
npm test                 # اختبارات الوكيل
```

بدون `GEMINI_API_KEY` يرجّع الوكيل رد **تجريبي** (`"source": "demo"`) عشان تطوّر الواجهة. مع المفتاح يستدعي جيمناي بمخطط JSON إجباري وبرومبت سعودي لكل منصة ونبرة. الرد الحي يكون `"source": "gemini"` (هذا عقد التطبيق، مو `"live"`).

الباقـات تختار الموديل عبر حقل اختياري `plan` في جسم الطلب (`free` الافتراضي، أو `pro` / `premium` / `business`):

| الباقة | الموديل | التفكير |
|---|---|---|
| `free` | `gemini-flash-lite-latest` | بدون `thinkingConfig` (Flash-Lite يرفض `thinkingBudget`) |
| `pro` | `gemini-3-flash-preview` | الافتراضي (الاسم `gemini-flash-latest` يشير لـ 3.8 Flash لكن يتأخر أو يرجع 503 على بعض المفاتيح) |
| `premium` | `gemini-pro-latest` | `thinkingLevel: MEDIUM` |
| `business` | `gemini-pro-latest` | `thinkingLevel: HIGH` (أقوى تفكير) |

جيمناي 3 فما فوق يستخدم `thinkingLevel` مو `thinkingBudget` (الأخير مرفوض أو مهجور). **التحقق الحقيقي من الباقة لازم يصير لاحقًا من حسابات على السيرفر** — الحين العميل يقدر يدّعي `premium` أو `business` في الطلب، وما ينفع نعتمد على هذا في الإنتاج.

## الواجهات

| الطريقة | المسار | الوظيفة |
|---|---|---|
| `GET` | `/health` | الحالة والوضع (`demo` / `gemini`) |
| `POST` | `/v1/ads/generate` | صورة + منصة + نبرة ← إعلان. أو `previous` + `instruction` للتعديل السريع |

الحقول والردود في `../docs/PHASE1.md`.

## المتغيرات (`.env`)

| المتغير | الوصف |
|---|---|
| `GEMINI_API_KEY` | مفتاح جيمناي (من https://aistudio.google.com/apikey). فاضي = demo |
| `GEMINI_FLASH_LITE_MODEL` | موديل المجانية (افتراضي `gemini-flash-lite-latest`) |
| `GEMINI_FLASH_MODEL` / `GEMINI_MODEL` | موديل باقة برو (افتراضي `gemini-3-flash-preview`) |
| `GEMINI_PRO_MODEL` | موديل بريميوم/أعمال (افتراضي `gemini-pro-latest`) |
| `PORT` | افتراضي `8787` (المنصات المستضيفة تحدده تلقائيًا) |
| `PROXY_TOKEN` | اختياري: يطلب هيدر `X-Laqta-Token` |
| `RATE_PER_HOUR` | حد الطلبات لكل IP (افتراضي 60) |
| `MAX_BODY_BYTES` | أقصى حجم طلب (افتراضي 6MB) |

## الاستضافة (عشان الجوال يوصل له)

الجوال ما يقدر يوصل لـ `localhost` جهازك. أبسط الخيارات:

1. **Render (طبقة مجانية)**: New → Web Service → اربط الريبو → Root Directory: `backend` → Build: (فاضي) → Start: `node server.mjs` → Environment: `GEMINI_API_KEY` (سر). تاخذ رابط `https://….onrender.com`. (الطبقة المجانية تنام وتتأخر أول طلب بدقيقة تقريبًا.)
2. **Railway**: نفس الفكرة، Root `backend`، وأضف المتغيرات.
3. **تجربة سريعة من جهازك**: شغّل `node server.mjs` ثم `cloudflared tunnel --url http://localhost:8787` يعطيك رابط HTTPS مؤقت للتجربة.
4. Cloudflare Workers ممكن لكن يحتاج تحويل بسيط للكود (الآن Node).

بعدها في التطبيق: اضغط مطولًا على الشعار ← «عنوان الخادم» ← الصق الرابط، أو ابنِ بـ `--dart-define=LAQTA_API_BASE=https://…`.

## الأمان
- لا ترفع `.env` ولا تطبع المفتاح. المفتاح يُرسل في هيدر `x-goog-api-key` لا في الرابط، والأخطاء تُسجَّل بدون محتوى الطلب.
- حد IP بسيط في الذاكرة ليس بديلًا عن فرض حصة حقيقية لكل حساب (انظر `docs/PHASE1.md`).

## Accounts: login, server credits, Play billing (`accounts.mjs`)

Mounted from `server.mjs` with lines marked `[laqta-accounts]`. The modules:
- `auth.mjs`: verifies Firebase ID tokens via Google JWKS (no firebase-admin).
- `credits.mjs`: JSON ledger with plan, balance and Saudi-time resets.
- `billing.mjs`: verifies purchases with the Play Developer API.

| Route | Auth | What |
|---|---|---|
| `GET /v1/me` | Bearer (optional in dev) | `{authenticated, ledger, plan, balance, periodCredits, resetAt, planExpiresAt, costs}` |
| `POST /v1/ads/generate` | Bearer (required if `AUTH_REQUIRED=true`) | Charges photo 5 / edit 2 before Gemini and refunds on failure. When signed in, the **stored plan picks the model** (the client's `plan` field is ignored). The reply adds `credits`. Returns 402 `insufficient_credits` when the balance is too low. |
| `POST /v1/billing/verify` | Bearer, always | `{productId, purchaseToken, source:"google_play"}`. Validates with Play, acknowledges, then grants: a subscription sets the plan and refills; `laqta_topup_100` adds 100 credits, once per token. |

The cost table (`credits.mjs`): photo 5, edit 2, background 5, captions 15/min, voice 10/min. Plans: free 15/day; pro 300, premium 1000 and business 3500 per month. Unused top-ups carry over a reset.

Env:
```
AUTH_REQUIRED=false            # dev default: no token = old anonymous flow
FIREBASE_PROJECT_ID=           # enables token verification
LEDGER_FILE=./data/ledger.json # default
PLAY_PACKAGE_NAME=com.laqta.app
GOOGLE_PLAY_SERVICE_ACCOUNT_FILE=   # or GOOGLE_PLAY_SERVICE_ACCOUNT_JSON
```
Without service-account credentials, `/v1/billing/verify` answers 503 `billing_not_configured`. The app then keeps the purchase un-acknowledged and retries on the next launch.

Tests: `auth.test.mjs`, `credits.test.mjs`, `billing.test.mjs` and `accounts.test.mjs` (they use a mocked verifier and a fake Play API).
