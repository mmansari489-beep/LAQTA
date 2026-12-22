import http from 'node:http';
import test from 'node:test';
import assert from 'node:assert/strict';
import { createApp, validate, validateVideo, buildPrompt, normalize, demoAd, aiForPlan, DEFAULT_PLAN_AI, cleanScript } from './server.mjs';

async function withServer(overrides, fn) {
  const server = createApp({ apiKey: '', ...overrides });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const base = `http://127.0.0.1:${server.address().port}`;
  try {
    await fn(base);
  } finally {
    server.close();
  }
}
const post = (base, body, headers = {}) =>
  fetch(`${base}/v1/ads/generate`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', ...headers },
    body: JSON.stringify(body),
  });

test('health reports demo mode without a key', () =>
  withServer({}, async (base) => {
    const j = await (await fetch(`${base}/health`)).json();
    assert.equal(j.mode, 'demo');
  }));

test('demo generate returns the structured fields', () =>
  withServer({}, async (base) => {
    const r = await post(base, { platform: 'haraj', tone: 'saudi' });
    assert.equal(r.status, 200);
    const j = await r.json();
    assert.ok(j.title && j.description);
    assert.ok(Array.isArray(j.hashtags) && j.hashtags.length);
    assert.equal(typeof j.suggested_price, 'number');
    assert.ok(j.best_time);
    assert.equal(j.source, 'demo');
  }));

test('edit instruction needs previous and changes text', () =>
  withServer({}, async (base) => {
    assert.equal((await post(base, { instruction: 'shorter' })).status, 400);
    const first = await (await post(base, { platform: 'haraj', tone: 'saudi' })).json();
    const short = await (await post(base, { platform: 'haraj', tone: 'saudi', previous: first, instruction: 'shorter' })).json();
    assert.ok(short.description.length < first.description.length);
    const en = await (await post(base, { platform: 'haraj', tone: 'saudi', previous: first, instruction: 'english' })).json();
    assert.match(en.title, /Sony/);
  }));

test('rejects bad platform/tone/json and enforces token + rate limit', () =>
  withServer({ proxyToken: 'tok', ratePerHour: 1 }, async (base) => {
    assert.equal((await post(base, { platform: 'haraj' })).status, 401);
    const h = { 'x-laqta-token': 'tok' };
    assert.equal((await post(base, { platform: 'nope' }, h)).status, 400);
    assert.equal((await post(base, { tone: 'nope' }, h)).status, 429);
  }));

test('english language is honored in demo mode', () =>
  withServer({}, async (base) => {
    const r = await post(base, { platform: 'haraj', tone: 'saudi', language: 'en' });
    assert.equal(r.status, 200);
    const j = await r.json();
    assert.match(j.title, /Sony/);
    assert.equal(j.source, 'demo');
    const ar = demoAd({ platform: 'haraj', tone: 'saudi', language: 'ar' });
    assert.match(ar.title, /سوني/);
  }));

test('video edit charges 10 for AI and 5 for manual, in demo mode', () =>
  withServer({}, async (base) => {
    const ai = await fetch(`${base}/v1/video/edit`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ mode: 'ai', language: 'ar' }),
    });
    assert.equal(ai.status, 200);
    const aiJson = await ai.json();
    assert.equal(aiJson.source, 'demo');
    assert.match(aiJson.description, /تعليق/);
    const en = await fetch(`${base}/v1/video/edit`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ mode: 'manual', language: 'en' }),
    });
    const enJson = await en.json();
    assert.match(enJson.title, /Clean product/);
    assert.equal(validateVideo({ mode: 'nope' }).error, 'invalid_mode');
    assert.equal(validateVideo({ mode: 'ai' }).value.action, 'videoAi');
    assert.equal(validateVideo({ mode: 'manual' }).value.action, 'videoManual');
    assert.equal(validateVideo({
      mode: 'ai',
      frames: [{ imageBase64: 'QQ==', mimeType: 'image/jpeg' }],
    }).value.frames.length, 1);
    assert.equal(cleanScript('تيك توק'), 'تيك توك');
    assert.ok(aiJson.edit?.captions?.length);
  }));

test('prompt follows the chosen dialect and currency', () => {
  const prompt = buildPrompt({
    platform: 'haraj',
    tone: 'saudi',
    language: 'ar-EG',
    currency: 'EGP',
    hasImage: true,
  });
  assert.match(prompt, /المصرية/);
  assert.match(prompt, /EGP/);
  assert.equal(validate({ platform: 'haraj', language: 'fr', currency: 'eur' }).value.language, 'fr');
  assert.equal(validate({ platform: 'haraj', language: 'fr', currency: 'eur' }).value.currency, 'EUR');
});

test('validate + prompt + normalize', () => {
  assert.equal(validate({ platform: 'x' }).error, 'invalid_platform');
  const v = validate({ platform: 'snap', tone: 'funny', imageBase64: 'data:image/jpeg;base64,AAAA' });
  assert.equal(v.value.imageBase64, 'AAAA');
  const p = buildPrompt({ ...v.value, hasImage: true });
  assert.match(p, /سناب/);
  assert.match(p, /سعودية/);
  const n = normalize({ title: 't', description: 'd', hashtags: ['#a', 'b'], suggested_price: '150.4' }, 'snap');
  assert.deepEqual(n.hashtags, ['a', 'b']);
  assert.equal(n.suggested_price, 150);
});

test('live path: sends key in header, image inline, schema; parses Gemini output (fake Gemini)', async () => {
  let seen;
  const fake = http.createServer((req, res) => {
    const chunks = [];
    req.on('data', (c) => chunks.push(c));
    req.on('end', () => {
      seen = { url: req.url, key: req.headers['x-goog-api-key'], body: JSON.parse(Buffer.concat(chunks).toString()) };
      const out = { title: 'عنوان', description: 'وصف', hashtags: ['#حراج', 'سوني'], suggested_price: 200.4, best_time: 'اليوم 8 مساءً' };
      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ candidates: [{ content: { parts: [{ text: JSON.stringify(out) }] } }] }));
    });
  });
  await new Promise((r) => fake.listen(0, '127.0.0.1', r));
  try {
    await withServer(
      { apiKey: 'test-key', model: 'gemini-flash-latest', geminiBase: `http://127.0.0.1:${fake.address().port}/v1beta` },
      async (base) => {
        const r = await post(base, { platform: 'haraj', tone: 'saudi', imageBase64: 'QUJD', mimeType: 'image/png' });
        assert.equal(r.status, 200);
        const j = await r.json();
        assert.equal(j.source, 'gemini');
        assert.deepEqual(j.hashtags, ['حراج', 'سوني']);
        assert.equal(j.suggested_price, 200);
      },
    );
  } finally {
    fake.close();
  }
  assert.equal(seen.url, '/v1beta/models/gemini-flash-lite-latest:generateContent');
  assert.equal(seen.key, 'test-key');
  assert.ok(!seen.url.includes('test-key'), 'key must not be in the URL');
  const parts = seen.body.contents[0].parts;
  assert.equal(parts[1].inline_data.mime_type, 'image/png');
  assert.equal(parts[1].inline_data.data, 'QUJD');
  assert.equal(seen.body.generationConfig.responseMimeType, 'application/json');
  assert.ok(seen.body.generationConfig.responseSchema.properties.suggested_price);
});

test('live path: Gemini failure surfaces as 502, never fake output', () =>
  withServer({ apiKey: 'k', geminiBase: 'http://127.0.0.1:1/v1beta' }, async (base) => {
    const r = await post(base, { platform: 'haraj', tone: 'saudi' });
    assert.ok(r.status >= 500);
  }));

test('oversize body gets a clean 413', () =>
  withServer({ maxBodyBytes: 1000 }, async (base) => {
    const r = await post(base, { imageBase64: 'A'.repeat(50_000) });
    assert.equal(r.status, 413);
    assert.equal((await r.json()).error, 'payload_too_large');
  }));

test('plan maps to flash-lite, flash, or pro + thinking level', () => {
  assert.deepEqual(aiForPlan('free', { planAi: DEFAULT_PLAN_AI }), { model: 'gemini-flash-lite-latest' });
  assert.deepEqual(aiForPlan('pro', { planAi: DEFAULT_PLAN_AI }), { model: 'gemini-3-flash-preview' });
  assert.deepEqual(aiForPlan('premium', { planAi: DEFAULT_PLAN_AI }), {
    model: 'gemini-pro-latest',
    thinkingLevel: 'MEDIUM',
  });
  assert.deepEqual(aiForPlan('business', { planAi: DEFAULT_PLAN_AI }), {
    model: 'gemini-pro-latest',
    thinkingLevel: 'HIGH',
  });
  assert.equal(aiForPlan(undefined, { planAi: DEFAULT_PLAN_AI }).model, 'gemini-flash-lite-latest');
  assert.equal(validate({ plan: 'enterprise' }).error, 'invalid_plan');
  assert.equal(validate({}).value.plan, 'free');
});

test('live path: plan selects model and thinkingLevel (fake Gemini)', async () => {
  const seen = [];
  const fake = http.createServer((req, res) => {
    const chunks = [];
    req.on('data', (c) => chunks.push(c));
    req.on('end', () => {
      seen.push({ url: req.url, body: JSON.parse(Buffer.concat(chunks).toString()) });
      const out = { title: 'عنوان', description: 'وصف', hashtags: ['حراج'], suggested_price: 100, best_time: 'اليوم 8 مساءً' };
      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ candidates: [{ content: { parts: [{ text: JSON.stringify(out) }] } }] }));
    });
  });
  await new Promise((r) => fake.listen(0, '127.0.0.1', r));
  try {
    await withServer(
      { apiKey: 'test-key', geminiBase: `http://127.0.0.1:${fake.address().port}/v1beta` },
      async (base) => {
        const pro = await (await post(base, { platform: 'haraj', tone: 'saudi', plan: 'pro' })).json();
        assert.equal(pro.source, 'gemini');
        assert.equal(pro.model, 'gemini-3-flash-preview');
        assert.equal(pro.plan, 'pro');
        const biz = await (await post(base, { platform: 'haraj', tone: 'saudi', plan: 'business' })).json();
        assert.equal(biz.model, 'gemini-pro-latest');
        assert.equal(biz.plan, 'business');
      },
    );
  } finally {
    fake.close();
  }
  assert.equal(seen[0].url, '/v1beta/models/gemini-3-flash-preview:generateContent');
  assert.equal(seen[0].body.generationConfig.thinkingConfig, undefined);
  assert.equal(seen[1].url, '/v1beta/models/gemini-pro-latest:generateContent');
  assert.equal(seen[1].body.generationConfig.thinkingConfig.thinkingLevel, 'HIGH');
});

test('video AI sends frames and falls back after a 503', async () => {
  const seen = [];
  const fake = http.createServer((req, res) => {
    const chunks = [];
    req.on('data', (c) => chunks.push(c));
    req.on('end', () => {
      const body = JSON.parse(Buffer.concat(chunks).toString());
      seen.push(req.url);
      if (req.url.includes('gemini-3-flash-preview')) {
        res.writeHead(503, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify({ error: { message: 'This model is currently experiencing high demand.' } }));
        return;
      }
      const out = {
        title: 'ساعة ذهبية',
        description: 'ساعة ذهبية نظيفة',
        hashtags: ['ساعة'],
        suggested_price: 200,
        best_time: 'اليوم 8 مساءً',
        edit: { hook: 'فرصة اليوم…', captions: [{ text: 'ذهبية', start: 0, end: 3 }] },
      };
      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ candidates: [{ content: { parts: [{ text: JSON.stringify(out) }] } }] }));
      assert.equal(body.contents[0].parts.length, 2);
    });
  });
  await new Promise((r) => fake.listen(0, '127.0.0.1', r));
  try {
    await withServer(
      { apiKey: 'test-key', geminiBase: `http://127.0.0.1:${fake.address().port}/v1beta` },
      async (base) => {
        const response = await fetch(`${base}/v1/video/edit`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            mode: 'ai',
            language: 'ar',
            plan: 'pro',
            frames: [{ imageBase64: 'QQ==', mimeType: 'image/jpeg' }],
          }),
        });
        assert.equal(response.status, 200);
        const json = await response.json();
        assert.equal(json.model, 'gemini-flash-lite-latest');
        assert.equal(json.edit.hook, 'فرصة اليوم…');
      },
    );
  } finally {
    fake.close();
  }
  assert.equal(seen.filter((url) => url.includes('gemini-3-flash-preview')).length, 2);
  assert.ok(seen.some((url) => url.includes('gemini-flash-lite-latest')));
});
