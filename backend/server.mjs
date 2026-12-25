#!/usr/bin/env node
/**
 * Laqta proxy — the ONLY place that talks to Gemini.
 * The mobile app never contains an API key.
 *
 *   POST /v1/ads/generate   image + platform + tone (+ previous + instruction) -> ad JSON
 *   GET  /health
 *
 * No GEMINI_API_KEY => deterministic demo output (source: "demo").
 */
import http from 'node:http';
import { readFileSync, existsSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createAccounts } from './accounts.mjs'; // [laqta-accounts] login + server credits + billing

const __dirname = dirname(fileURLToPath(import.meta.url));
loadEnv(join(__dirname, '.env'));

// One mapping: higher plans get a stronger model. Verified against this key:
//   gemini-flash-lite-latest  (Gemini 3.x Flash-Lite) — works
//   gemini-flash-latest       (Gemini 3.8 Flash) — name works, but this key often gets 503/timeouts
//   gemini-3-flash-preview    — current Flash that actually returned ads with vision on this key
//   gemini-pro-latest         (Gemini 3.1 Pro) — valid name; free-tier Pro quota is 0 on this key
//   gemini-2.5-pro / gemini-2.5-flash — 404 for new keys, do not use
// Gemini 3+ uses thinkingLevel (MINIMAL/LOW/MEDIUM/HIGH). thinkingBudget is rejected
// on Flash-Lite and deprecated on Gemini 3, so business gets a higher thinking *level*.
export const DEFAULT_PLAN_AI = Object.freeze({
  free: { model: 'gemini-flash-lite-latest' },
  pro: { model: 'gemini-3-flash-preview' },
  premium: { model: 'gemini-pro-latest', thinkingLevel: 'MEDIUM' },
  business: { model: 'gemini-pro-latest', thinkingLevel: 'HIGH' },
});

export function resolvePlanAi(env = process.env) {
  const flashLite = env.GEMINI_FLASH_LITE_MODEL || DEFAULT_PLAN_AI.free.model;
  const flash = env.GEMINI_FLASH_MODEL || env.GEMINI_MODEL || DEFAULT_PLAN_AI.pro.model;
  const pro = env.GEMINI_PRO_MODEL || DEFAULT_PLAN_AI.premium.model;
  return {
    free: { model: flashLite },
    pro: { model: flash },
    premium: { model: pro, thinkingLevel: 'MEDIUM' },
    business: { model: pro, thinkingLevel: 'HIGH' },
  };
}

export function aiForPlan(plan, cfg = config()) {
  const map = cfg.planAi || resolvePlanAi();
  return map[plan] || map.free;
}

export const config = () => {
  const planAi = resolvePlanAi();
  return {
    port: Number.parseInt(process.env.PORT || '8787', 10),
    apiKey: process.env.GEMINI_API_KEY || '',
    planAi,
    // Backward-compatible alias: the mid-tier Flash model.
    model: planAi.pro.model,
    // Optional shared token. Weak (it ships in the app) but stops casual abuse of a public URL.
    proxyToken: process.env.PROXY_TOKEN || '',
    maxBodyBytes: Number.parseInt(process.env.MAX_BODY_BYTES || String(6 * 1024 * 1024), 10),
    ratePerHour: Number.parseInt(process.env.RATE_PER_HOUR || '60', 10),
    timeoutMs: Number.parseInt(process.env.GEMINI_TIMEOUT_MS || '45000', 10),
    geminiBase: process.env.GEMINI_BASE_URL || 'https://generativelanguage.googleapis.com/v1beta',
  };
};

const PLATFORMS = ['snap', 'tiktok', 'haraj', 'instagram', 'whatsapp'];
const TONES = ['saudi', 'formal', 'funny'];
const INSTRUCTIONS = ['shorter', 'stronger', 'funnier', 'english'];
const PLANS = ['free', 'pro', 'premium', 'business'];

const PLATFORM_GUIDE = {
  haraj:
    'حراج: إعلان بيع واضح ومفصّل: حالة الغرض، المواصفات، سبب البيع إن ناسب، طريقة التسليم. اذكر السعر المقترح دائمًا. افتح بـ «السلام عليكم».',
  snap: 'سناب: قصير وجذّاب جدًا (سطرين أو ثلاثة)، فيه حماس وإيموجي خفيف، يشجّع على المراسلة.',
  tiktok:
    'تيك توك: كابشن قصير قوي يبدأ بهوك يلفت النظر، وبعده سطر يحرّض على التعليق أو المتابعة، وهاشتاقات رائجة.',
  instagram: 'إنستقرام: كابشن مرتب بأسطر قصيرة، فيه لمسة جمالية وإيموجي مناسب، وهاشتاقات أكثر.',
  whatsapp:
    'واتساب: رسالة مباشرة وودّية تنفع للإرسال في قروب أو لعميل: اسم الغرض، أهم ميزة، السعر، وكيف يتواصل.',
};

const TONE_GUIDE = {
  saudi:
    'اكتب بلهجة سعودية بيضاء محكية، كأنك بائع سعودي يكتب في حراج أو واتساب: «للبيع»، «نظيف»، «على السوم»، «ما شاء الله»، «يبي/تبي»، «حق»، «تمام»، «يد بيد»، «التوصيل على المشتري». لا تستخدم فصحى ثقيلة مثل «ذات»، «متوفرة»، «تعتبر»، «مناسبة لـ»، «يتم»، ولا عامية مصرية أو خليجية غير سعودية. لا تبالغ ولا تكذب على الحالة.',
  formal: 'عربية فصحى مبسّطة ومهذّبة ومحترفة.',
  funny:
    'لهجة سعودية خفيفة الظل ومرحة فعلًا (مو بس «يا هلا»)، فيها نكتة قصيرة أو تورية لطيفة، بدون سخرية من المشتري وبدون كذب على حالة الغرض.',
};

const INSTRUCTION_GUIDE = {
  shorter: 'اختصر النص لأقصى حد (جملتين تقريبًا) مع الإبقاء على الغرض والحالة والسعر.',
  stronger: 'اجعل الإعلان أقوى وأكثر إقناعًا وحماسًا دون مبالغة كاذبة.',
  funnier: 'اجعل الإعلان أخف ظلًا وأضحك بلهجة سعودية، مع الحفاظ على الحقائق.',
  english: 'ترجم الإعلان كاملًا إلى إنجليزي تسويقي طبيعي، وهاشتاقات إنجليزية.',
};

const RESPONSE_SCHEMA = {
  type: 'OBJECT',
  properties: {
    title: { type: 'STRING' },
    description: { type: 'STRING' },
    hashtags: { type: 'ARRAY', items: { type: 'STRING' } },
    suggested_price: { type: 'INTEGER', nullable: true },
    best_time: { type: 'STRING' },
  },
  required: ['title', 'description', 'hashtags', 'best_time'],
};

const NICHE_GUIDE = {
  cars: 'القالب: سيارات. رتّب الوصف: الموديل إن ظهر، الحالة، ثم السعر وطريقة التواصل. لا تخترع ممشى أو سنة غير ظاهرة.',
  electronics: 'القالب: إلكترونيات وجوالات. رتّب الوصف: الجهاز، الحالة الظاهرة، ثم السعر. لا تخترع سعة أو ضمان.',
  realestate: 'القالب: عقار. رتّب الوصف: نوع العقار، الموقع إن ظهر، ثم السعر. لا تخترع مساحة غير ظاهرة.',
  birds: 'القالب: عام أو طيور. إذا الطير ظاهر صف نوعه وحالته الظاهرة. لا تخترع عمر أو سلالة غير ظاهرة.',
  general: 'القالب: عام. سمِّ الغرض وحالته الظاهرة.',
};

export function buildPrompt({ platform, tone, hint, previous, instruction, hasImage, language, currency, niche, shop }) {
  const dialect = normalizeDialect(language);
  const money = normalizeCurrency(currency);
  const lines = [
    'أنت كاتب إعلانات محترف داخل تطبيق «LAQTA» لأصحاب المحلات والبياعين وصنّاع المحتوى.',
    hasImage
      ? 'انظر إلى الصورة المرفقة وحدّد الغرض بدقة (النوع، الماركة إن ظهرت، اللون، الحالة الظاهرة). لا تخترع مواصفات أو ماركات غير ظاهرة، وإذا غير متأكد قل «حسب الصورة».'
      : 'ما فيه صورة؛ اعتمد على التفاصيل النصية فقط.',
    `المنصة المطلوبة — ${PLATFORM_GUIDE[platform]}`,
    `النبرة — ${TONE_GUIDE[tone]}`,
    DIALECT_GUIDE[dialect] || DIALECT_GUIDE['ar-SA'],
    `العملة المطلوبة للسعر وعبارة الشراء: ${CURRENCY_GUIDE[money]}. اذكر السعر بهذه العملة، واجعل دعوة التواصل مناسبة للهجة.`,
    NICHE_GUIDE[niche] || NICHE_GUIDE.general,
  ];
  if (shop) {
    lines.push(
      `بيانات المتجر التي يجب ذكرها في آخر الوصف: ${JSON.stringify(shop)}. لا تخترع رقمًا أو اسمًا غير موجود هنا.`,
    );
  }
  if (hint) lines.push(`تفاصيل من المستخدم: ${hint}`);
  if (previous) {
    lines.push(
      'هذا الإعلان السابق (عدّل عليه ولا تبدأ من الصفر، وحافظ على الحقائق والسعر):',
      JSON.stringify(previous),
      `التعديل المطلوب: ${INSTRUCTION_GUIDE[instruction]}`,
    );
  }
  lines.push(
    'القواعد:',
    '- title: عنوان قصير جذّاب (حتى ٧٠ حرفًا)، يسمّي الغرض بوضوح.',
    '- description: نص الإعلان الجاهز للنشر على المنصة المحددة، بلهجة النبرة المطلوبة.',
    '- إذا الماركة أو الموديل ظاهرين بوضوح (شعار، شاشة، كتابة) اذكرهم. إذا مو متأكد من الموديل بالضبط قل «الموديل حسب الصورة»، ولا تختصر إلى وصف عام مثل «جوال ذكي» إذا ظاهر إنه آيفون أو سامسونج.',
    '- لا تخترع مدينة أو محل أو اسم تطبيق. الهاشتاقات عن الغرض نفسه فقط، إملاء صحيح، بدون «LAQTA» وبدون مواقع ما ظهرت بالصورة.',
    '- صف الحالة بصدق: مستعمل أو صدى أو فاضي أو ملبوس إذا هذا الظاهر. لا تقل «جديد» إلا إذا الشكل يوحي بذلك.',
    '- للتوصيل استخدم «يد بيد» أو «التوصيل على المشتري». لا تكتب «على حساب الباب».',
    '- hashtags: من ٤ إلى ٨ كلمات بدون علامة #، ومناسبة للمنصة (استخدم _ بدل المسافة).',
    '- suggested_price: رقم صحيح بالعملة المطلوبة لسعر سوق معقول حسب الحالة الظاهرة، أو null إذا الغرض ما يُباع (مثل منشور تعريفي).',
    '- best_time: أفضل وقت للنشر على هذه المنصة بصيغة عربية قصيرة مثل «اليوم 6–9 مساءً».',
    '- إذا طُلبت ترجمة إنجليزية: إنجليزي تسويقي طبيعي (مرحبًا/Hi)، لا تترجم «السلام عليكم» حرفيًا إلى Peace be upon you.',
    'أرجع JSON فقط حسب المخطط، بدون أي شرح أو علامات Markdown.',
  );
  return lines.join('\n');
}

export function demoAd({ platform, tone, plan, previous, instruction, language, currency, shop }) {
  const base = previous || {
    title: 'يد سوني أصلية — استخدام خفيف',
    description:
      'السلام عليكم، للبيع يد سوني أصلية، نظيفة وما فيها أعطال. الستكات تمام والأزرار كلها شغالة. الاستخدام خفيف والسعر على السوم. التوصيل داخل الرياض أو تسليم يد بيد.',
    hashtags: ['حراج', 'سوني', 'يد_سوني', 'بلايستيشن', 'مستعمل_نظيف', 'الرياض'],
    suggested_price: 180,
    best_time: 'اليوم 6–9 مساءً',
  };
  let ad = { ...base };
  if (!previous && tone === 'formal') {
    ad.title = 'يد تحكم سوني أصلية بحالة ممتازة';
    ad.description =
      'للبيع يد تحكم سوني أصلية، نظيفة وخالية من الأعطال. الأزرار والعصي تعمل بكفاءة، والاستخدام محدود. السعر قابل للتفاوض. التوصيل داخل الرياض أو الاستلام مباشرة.';
  } else if (!previous && tone === 'funny') {
    ad.title = 'يد سوني نظيفة — ما فيها إلا العمر';
    ad.description =
      'السلام عليكم، يد سوني أصلية، الستكات تمام والأزرار كلها ترد السلام. استخدام خفيف والسعر على السوم، توصيل الرياض أو نلتقي.';
  }
  switch (instruction) {
    case 'shorter':
      ad.description = 'للبيع يد سوني أصلية، نظيفة وشغالة تمام. السعر على السوم.';
      break;
    case 'stronger':
      ad.title = 'يد سوني أصلية نظيفة — فرصة ما تتعوض';
      ad.description =
        'السلام عليكم، يد سوني أصلية ١٠٠٪، ما فيها أعطال والستكات والأزرار شغالة كلها. استخدام خفيف جدًا وسعرها يستاهل. توصيل داخل الرياض أو تسليم يد بيد.';
      break;
    case 'funnier':
      ad.title = 'يد سوني تبي صاحب يقدّرها';
      ad.description =
        'السلام عليكم، يد سوني أصلية نظيفة لدرجة إنها تنام بدري. الأزرار شغالة والستكات ما تنجرف. السعر على السوم، والتوصيل الرياض.';
      break;
    case 'english':
      ad.title = 'Genuine Sony controller — lightly used';
      ad.description =
        'For sale: original Sony controller, clean and fully working. Sticks and buttons are solid, lightly used. Price negotiable. Delivery in Riyadh or pickup.';
      ad.hashtags = ['Haraj', 'Sony', 'PlayStation', 'Riyadh', 'UsedClean'];
      break;
    default:
  }
  const latin = String(language || '').startsWith('en') || ['fr', 'es', 'tr'].includes(language);
  if (latin && instruction !== 'shorter' && instruction !== 'stronger' && instruction !== 'funnier') {
    ad = {
      ...ad,
      title: 'Genuine Sony controller — lightly used',
      description:
        'For sale: original Sony controller, clean and fully working. Sticks and buttons are solid, lightly used. Price negotiable. Delivery in Riyadh or pickup.',
      hashtags: ['Haraj', 'Sony', 'PlayStation', 'Riyadh', 'UsedClean'],
    };
  }
  if (shop) {
    const contact = [shop.name, shop.tagline, shop.phone].filter(Boolean).join(' · ');
    if (contact) ad = { ...ad, description: `${ad.description}\n${contact}` };
  }
  return { ...ad, platform, source: 'demo', plan: plan || 'free', model: null, currency: normalizeCurrency(currency) };
}

const HEBREW_TO_ARABIC = {
  א: 'ا', ב: 'ب', ג: 'ج', ד: 'د', ה: 'ه', ו: 'و', ז: 'ز', ח: 'ح', ט: 'ط',
  י: 'ي', כ: 'ك', ך: 'ك', ל: 'ل', מ: 'م', ם: 'م', נ: 'ن', ן: 'ن', ס: 'س',
  ע: 'ع', פ: 'ف', ף: 'ف', צ: 'ص', ץ: 'ص', ק: 'ك', ר: 'ر', ש: 'س', ת: 'ت',
};

/** Arabic copy must not keep Hebrew or other foreign alphabets. */
export function cleanScript(text, language = 'ar') {
  let out = String(text ?? '');
  if (language && language !== 'ar' && !String(language).startsWith('ar')) return out.trim();
  out = out.replace(/[\u0590-\u05FF]/g, (ch) => HEBREW_TO_ARABIC[ch] || '');
  out = out.replace(/[\u0400-\u04FF\u0370-\u03FF\u4E00-\u9FFF\u3040-\u30FF\uAC00-\uD7AF]/g, '');
  return out.replace(/[ \t]{2,}/g, ' ').replace(/\n{3,}/g, '\n\n').trim();
}

export function cleanAd(ad, language = 'ar') {
  return {
    ...ad,
    title: cleanScript(ad.title, language),
    description: cleanScript(ad.description, language),
    hashtags: (ad.hashtags || []).map((tag) => cleanScript(tag, language)).filter(Boolean),
    best_time: cleanScript(ad.best_time, language),
  };
}

export function demoVideo({ language, mode, platform, duration }) {
  const english = String(language || '').startsWith('en') || ['fr', 'es', 'tr'].includes(language);
  const end = Math.max(6, Number(duration) || 8);
  return {
    title: english ? 'Clean product, ready to post' : 'منتج نظيف وجاهز للنشر',
    description: english
      ? 'Voiceover: This one is clean and lightly used. On-screen text: For sale today — message me.'
      : 'تعليق صوتي: هذا نظيف واستخدامه خفيف. الكتابة على الفيديو: للبيع اليوم، راسلني.',
    hashtags: english ? ['ForSale', 'LAQTA'] : ['للبيع', 'LAQTA'],
    suggested_price: 180,
    best_time: english ? 'Today 6–9 pm' : 'اليوم 6–9 مساءً',
    platform: platform || 'tiktok',
    source: 'demo',
    mode,
    edit: {
      hook: english ? "Today's deal…" : 'فرصة اليوم…',
      captions: [
        {
          text: english ? "Today's deal…" : 'فرصة اليوم…',
          start: 0,
          end: 3,
          position: 'top',
          size: 28,
          color: 'gold',
        },
        {
          text: english ? 'Message me to buy' : 'راسلني للشراء',
          start: 3,
          end,
          position: 'bottom',
          size: 24,
          color: 'white',
        },
      ],
      trimStart: 0,
      trimEnd: 0,
      speed: 1,
      filter: 'warm',
      aspect: '9:16',
      rotation: 0,
    },
  };
}

export function normalize(raw, platform) {
  const tags = Array.isArray(raw?.hashtags) ? raw.hashtags : [];
  const price = Number(raw?.suggested_price ?? raw?.suggestedPriceSar);
  return {
    title: String(raw?.title || '').trim(),
    description: String(raw?.description || raw?.body || '').trim(),
    hashtags: tags.map((t) => String(t).replace(/^#+/, '').trim()).filter(Boolean).slice(0, 12),
    suggested_price: Number.isFinite(price) && price > 0 ? Math.round(price) : null,
    best_time: String(raw?.best_time || raw?.bestTime || 'اليوم 6–9 مساءً').trim(),
    platform,
    source: 'gemini',
  };
}

export function validate(body) {
  const platform = body.platform ?? 'haraj';
  const tone = body.tone ?? 'saudi';
  const plan = body.plan ?? 'free';
  if (!PLATFORMS.includes(platform)) return { error: 'invalid_platform' };
  if (!TONES.includes(tone)) return { error: 'invalid_tone' };
  if (!PLANS.includes(plan)) return { error: 'invalid_plan' };
  const instruction = body.instruction ?? null;
  if (instruction !== null && !INSTRUCTIONS.includes(instruction)) return { error: 'invalid_instruction' };
  let previous = null;
  if (body.previous) {
    if (typeof body.previous !== 'object') return { error: 'invalid_previous' };
    previous = {
      title: String(body.previous.title || '').slice(0, 300),
      description: String(body.previous.description || '').slice(0, 3000),
      hashtags: Array.isArray(body.previous.hashtags) ? body.previous.hashtags.slice(0, 15).map(String) : [],
      suggested_price: Number.isFinite(Number(body.previous.suggested_price))
        ? Number(body.previous.suggested_price)
        : null,
    };
  }
  if (instruction && !previous) return { error: 'instruction_requires_previous' };
  const imageBase64 = body.imageBase64 ? String(body.imageBase64).replace(/^data:[^,]+,/, '') : '';
  const mimeType = ['image/jpeg', 'image/png', 'image/webp'].includes(body.mimeType) ? body.mimeType : 'image/jpeg';
  const hint = body.hint ? String(body.hint).slice(0, 500) : '';
  const language = normalizeDialect(body.language);
  const currency = normalizeCurrency(body.currency);
  const niche = ['general', 'cars', 'electronics', 'realestate', 'birds'].includes(body.niche)
    ? body.niche
    : 'general';
  const shop = cleanShop(body.shop);
  return { value: { platform, tone, plan, instruction, previous, imageBase64, mimeType, hint, language, currency, niche, shop } };
}

const DIALECTS = ['ar-SA', 'ar-EG', 'ar-LB', 'ar-MA', 'ar', 'en-US', 'en-GB', 'fr', 'es', 'tr'];
const CURRENCIES = ['SAR', 'AED', 'KWD', 'EGP', 'MAD', 'USD', 'EUR', 'GBP', 'TRY'];

function normalizeDialect(raw) {
  const value = String(raw || '').trim();
  if (value === 'en') return 'en-US';
  if (value === 'ar-SA' || DIALECTS.includes(value)) return value === 'ar-SA' ? 'ar-SA' : value;
  if (value === 'ar' || value === '') return value === 'ar' ? 'ar' : 'ar-SA';
  return 'ar-SA';
}

function normalizeCurrency(raw) {
  const value = String(raw || 'SAR').trim().toUpperCase();
  return CURRENCIES.includes(value) ? value : 'SAR';
}

const DIALECT_GUIDE = {
  'ar-SA': 'اكتب باللهجة السعودية أو الخليجية الطبيعية، مثل «وش رايك» و«تواصل معي».',
  'ar-EG': 'اكتب باللهجة المصرية الطبيعية، مثل «إيه رأيك» و«كلمني».',
  'ar-LB': 'اكتب باللهجة الشامية الطبيعية، مثل «شو رأيك» و«تواصل معي».',
  'ar-MA': 'اكتب بالدارجة المغربية المفهومة، مع بقاء النص واضح للمشتري.',
  ar: 'اكتب بالعربية الفصحى الواضحة، بدون لهجة محلية.',
  'en-US': 'Write natural American English. Use US spelling.',
  'en-GB': 'Write natural British English. Use UK spelling.',
  fr: 'Écris en français naturel, adapté à une annonce de vente.',
  es: 'Escribe en español natural, adecuado para un anuncio de venta.',
  tr: 'Doğal ve satışa uygun Türkçe yaz.',
};

const CURRENCY_GUIDE = {
  SAR: 'ريال سعودي (SAR)',
  AED: 'درهم إماراتي (AED)',
  KWD: 'دينار كويتي (KWD)',
  EGP: 'جنيه مصري (EGP)',
  MAD: 'درهم مغربي (MAD)',
  USD: 'دولار أمريكي (USD)',
  EUR: 'يورو (EUR)',
  GBP: 'جنيه إسترليني (GBP)',
  TRY: 'ليرة تركية (TRY)',
};

function cleanShop(raw) {
  if (!raw || typeof raw !== 'object') return null;
  const shop = {};
  for (const key of ['name', 'city', 'phone', 'activity', 'tagline']) {
    const value = String(raw[key] || '').trim().slice(0, 80);
    if (value) shop[key] = value;
  }
  return Object.keys(shop).length ? shop : null;
}

export function validateVideo(body) {
  const mode = body?.mode;
  if (mode !== 'ai' && mode !== 'manual') return { error: 'invalid_mode' };
  const language = normalizeDialect(body.language);
  const currency = normalizeCurrency(body.currency);
  const tone = TONES.includes(body.tone) ? body.tone : 'saudi';
  const platform = PLATFORMS.includes(body.platform) ? body.platform : 'tiktok';
  const plan = PLANS.includes(body.plan) ? body.plan : 'free';
  const hint = body.hint ? String(body.hint).slice(0, 500) : '';
  const duration = Math.min(600, Math.max(0, Number(body?.duration) || 0));
  const frames = [];
  if (Array.isArray(body?.frames)) {
    for (const frame of body.frames.slice(0, 4)) {
      const data = String(frame?.imageBase64 || '').replace(/^data:[^,]+,/, '');
      if (!data || data.length > 400_000) continue;
      const mimeType = ['image/jpeg', 'image/png', 'image/webp'].includes(frame?.mimeType)
        ? frame.mimeType
        : 'image/jpeg';
      frames.push({ imageBase64: data, mimeType });
    }
  }
  return {
    value: {
      mode,
      language,
      currency,
      tone,
      platform,
      plan,
      hint,
      duration,
      frames,
      action: mode === 'ai' ? 'videoAi' : 'videoManual',
    },
  };
}

export function buildVideoPrompt(input) {
  const n = input.frames?.length || 0;
  const lines = [
    'أنت مخرج إعلانات في تطبيق «LAQTA».',
    n
      ? `معك ${n} لقطات من فيديو المنتج بالترتيب. صف الشيء الظاهر: اسمه أو نوعه، لونه، وحالته الظاهرة. لا تخترع ماركة غير ظاهرة، ولا تكتب عنواناً عاماً مثل «إعلان سريع».`
      : 'ما وصلت لقطات. اكتب إعلاناً قصيراً بدون اختراع تفاصيل المنتج.',
    `مدة المقطع تقريباً ${input.duration || 0} ثانية.`,
    `المنصة — ${PLATFORM_GUIDE[input.platform] || PLATFORM_GUIDE.tiktok}`,
    `النبرة — ${TONE_GUIDE[input.tone] || TONE_GUIDE.saudi}`,
    DIALECT_GUIDE[normalizeDialect(input.language)] || DIALECT_GUIDE['ar-SA'],
    input.hint ? `ملاحظة: ${input.hint}` : '',
    'أرجع JSON فيه title و description و hashtags و suggested_price و best_time و edit:',
    'edit.hook جملة افتتاحية قصيرة. edit.captions من 2 إلى 4 كتابات: text, start, end بالثواني, position من top|middle|bottom, size, color من gold|white|navy.',
    'edit.filter من none|warm|cool|mono|bright. edit.aspect من 9:16|1:1|16:9. edit.speed من 0.5|1|1.5|2. edit.rotation من 0|90|180|270. edit.trimStart و edit.trimEnd بالثواني.',
  ];
  return lines.filter(Boolean).join('\n');
}

function isHighDemand(err) {
  const msg = String(err?.message || '');
  return err?.status === 429 || /gemini_http_503|gemini_http_429|high demand|unavailable|overloaded/i.test(msg);
}

const VIDEO_SCHEMA = {
  type: 'OBJECT',
  properties: {
    title: { type: 'STRING' },
    description: { type: 'STRING' },
    hashtags: { type: 'ARRAY', items: { type: 'STRING' } },
    suggested_price: { type: 'INTEGER', nullable: true },
    best_time: { type: 'STRING' },
    edit: {
      type: 'OBJECT',
      properties: {
        hook: { type: 'STRING' },
        trimStart: { type: 'NUMBER' },
        trimEnd: { type: 'NUMBER' },
        speed: { type: 'NUMBER' },
        filter: { type: 'STRING' },
        aspect: { type: 'STRING' },
        rotation: { type: 'INTEGER' },
        captions: {
          type: 'ARRAY',
          items: {
            type: 'OBJECT',
            properties: {
              text: { type: 'STRING' },
              start: { type: 'NUMBER' },
              end: { type: 'NUMBER' },
              position: { type: 'STRING' },
              size: { type: 'NUMBER' },
              color: { type: 'STRING' },
            },
            required: ['text', 'start', 'end'],
          },
        },
      },
    },
  },
  required: ['title', 'description', 'hashtags', 'best_time'],
};

export function sanitizeEdit(raw) {
  const filters = ['none', 'warm', 'cool', 'mono', 'bright'];
  const aspects = ['9:16', '1:1', '16:9'];
  const speeds = [0.5, 1, 1.5, 2];
  const rotations = [0, 90, 180, 270];
  const captions = Array.isArray(raw?.captions) ? raw.captions : [];
  return {
    hook: String(raw?.hook || '').slice(0, 80),
    trimStart: Math.max(0, Number(raw?.trimStart) || 0),
    trimEnd: Math.max(0, Number(raw?.trimEnd) || 0),
    speed: speeds.includes(Number(raw?.speed)) ? Number(raw.speed) : 1,
    filter: filters.includes(raw?.filter) ? raw.filter : 'none',
    aspect: aspects.includes(raw?.aspect) ? raw.aspect : '9:16',
    rotation: rotations.includes(Number(raw?.rotation)) ? Number(raw.rotation) : 0,
    captions: captions.slice(0, 4).map((c) => ({
      text: String(c?.text || '').slice(0, 80),
      start: Math.max(0, Number(c?.start) || 0),
      end: Math.max(0, Number(c?.end) || 0),
      position: ['top', 'middle', 'bottom'].includes(c?.position) ? c.position : 'bottom',
      size: Math.min(42, Math.max(16, Number(c?.size) || 24)),
      color: ['gold', 'white', 'navy'].includes(c?.color) ? c.color : 'gold',
    })).filter((c) => c.text),
  };
}

async function generateContent(cfg, ai, parts, schema) {
  const generationConfig = {
    temperature: 0.7,
    responseMimeType: 'application/json',
    responseSchema: schema,
  };
  if (ai.thinkingLevel) {
    generationConfig.thinkingConfig = { thinkingLevel: ai.thinkingLevel };
  }
  const endpoint = `${cfg.geminiBase}/models/${encodeURIComponent(ai.model)}:generateContent`;
  const response = await fetch(endpoint, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'x-goog-api-key': cfg.apiKey },
    signal: AbortSignal.timeout(cfg.timeoutMs),
    body: JSON.stringify({ contents: [{ role: 'user', parts }], generationConfig }),
  });
  if (!response.ok) {
    const raw = redactSecrets(await response.text().catch(() => ''), cfg.apiKey);
    let detail = '';
    try {
      detail = JSON.parse(raw)?.error?.message || '';
    } catch {
      detail = raw.slice(0, 300);
    }
    const msg = detail ? `gemini_http_${response.status}: ${detail}` : `gemini_http_${response.status}`;
    process.stderr.write(`[laqta-proxy] ${msg} model=${ai.model}\n`);
    const err = new Error(msg);
    err.status = response.status === 429 ? 429 : 502;
    throw err;
  }
  const data = await response.json();
  const text = data?.candidates?.[0]?.content?.parts?.map((p) => p.text || '').join('') || '';
  const parsed = safeJson(text);
  if (!parsed) {
    const err = new Error('gemini_bad_output');
    err.status = 502;
    throw err;
  }
  return parsed;
}

export async function callGeminiVideo(cfg, input) {
  const parts = [{ text: buildVideoPrompt(input) }];
  for (const frame of input.frames || []) {
    parts.push({ inline_data: { mime_type: frame.mimeType, data: frame.imageBase64 } });
  }
  const primary = aiForPlan(input.plan, cfg);
  const lite = { model: cfg.planAi?.free?.model || 'gemini-flash-lite-latest' };
  const chain = [primary];
  if (lite.model !== primary.model) chain.push(lite);
  let last;
  for (const ai of chain) {
    for (let attempt = 0; attempt < 2; attempt++) {
      try {
        const raw = await generateContent(cfg, ai, parts, VIDEO_SCHEMA);
        const ad = cleanAd(
          {
            ...normalize(raw, input.platform),
            source: 'gemini',
            plan: input.plan || 'free',
            model: ai.model,
            edit: sanitizeEdit(raw.edit),
          },
          input.language,
        );
        return ad;
      } catch (err) {
        last = err;
        if (!isHighDemand(err)) throw err;
      }
    }
  }
  const err = new Error('video_ai_unavailable');
  err.status = 503;
  err.cause = last;
  throw err;
}

function redactSecrets(text, apiKey = '') {
  let out = String(text ?? '');
  if (apiKey) out = out.split(apiKey).join('[redacted]');
  out = out.replace(/AIza[0-9A-Za-z_-]{10,}/g, '[redacted]');
  out = out.replace(/key=[^&\s"']+/gi, 'key=[redacted]');
  return out;
}

async function callGemini(cfg, input) {
  const ai = aiForPlan(input.plan, cfg);
  const parts = [{ text: buildPrompt({ ...input, hasImage: Boolean(input.imageBase64) }) }];
  if (input.imageBase64) {
    parts.push({ inline_data: { mime_type: input.mimeType, data: input.imageBase64 } });
  }
  const generationConfig = {
    temperature: 0.8,
    responseMimeType: 'application/json',
    responseSchema: RESPONSE_SCHEMA,
  };
  if (ai.thinkingLevel) {
    generationConfig.thinkingConfig = { thinkingLevel: ai.thinkingLevel };
  }
  const endpoint = `${cfg.geminiBase}/models/${encodeURIComponent(ai.model)}:generateContent`;
  const response = await fetch(endpoint, {
    method: 'POST',
    // Key goes in a header, never in the URL, so it can't leak into access logs.
    headers: { 'Content-Type': 'application/json', 'x-goog-api-key': cfg.apiKey },
    signal: AbortSignal.timeout(cfg.timeoutMs),
    body: JSON.stringify({
      contents: [{ role: 'user', parts }],
      generationConfig,
    }),
  });
  if (!response.ok) {
    const raw = redactSecrets(await response.text().catch(() => ''), cfg.apiKey);
    let detail = '';
    try {
      detail = JSON.parse(raw)?.error?.message || '';
    } catch {
      detail = raw.slice(0, 300);
    }
    const msg = detail
      ? `gemini_http_${response.status}: ${detail}`
      : `gemini_http_${response.status}`;
    process.stderr.write(`[laqta-proxy] ${msg} model=${ai.model}\n`);
    const err = new Error(msg);
    err.status = response.status === 429 ? 429 : 502;
    throw err;
  }
  const data = await response.json();
  const text = data?.candidates?.[0]?.content?.parts?.map((p) => p.text || '').join('') || '';
  const parsed = safeJson(text);
  if (!parsed) {
    const err = new Error('gemini_bad_output');
    err.status = 502;
    throw err;
  }
  return { ...normalize(parsed, input.platform), plan: input.plan || 'free', model: ai.model, currency: normalizeCurrency(input.currency) };
}

export function createApp(overrides = {}) {
  const hits = new Map();
  const accounts = overrides.accounts || createAccounts(); // [laqta-accounts]
  return http.createServer(async (req, res) => {
    const cfg = { ...config(), ...overrides };
    if (cors(req, res)) return;
    const url = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);
    try {
      if (req.method === 'GET' && url.pathname === '/health') {
        return send(res, 200, {
          ok: true,
          service: 'laqta-proxy',
          mode: cfg.apiKey ? 'gemini' : 'demo',
          model: cfg.apiKey ? cfg.model : null,
          models: cfg.apiKey ? cfg.planAi : null,
        });
      }
      if (req.method === 'POST' && url.pathname === '/v1/ads/generate') {
        if (cfg.proxyToken && req.headers['x-laqta-token'] !== cfg.proxyToken) {
          return send(res, 401, { error: 'unauthorized' });
        }
        if (rateLimited(hits, clientIp(req), cfg.ratePerHour)) {
          return send(res, 429, { error: 'rate_limited' });
        }
        const body = await readJson(req, cfg.maxBodyBytes);
        const v = validate(body);
        if (v.error) return send(res, 400, { error: v.error });
        // [laqta-accounts] begin: auth + server-side credits; the stored plan picks the model.
        const acct = await accounts.beforeAi(req, v.value);
        const input = { ...v.value, plan: acct.plan };
        let ad;
        try {
          ad = cfg.apiKey ? await callGemini(cfg, input) : demoAd(input);
        } catch (e) {
          acct.refund();
          throw e;
        }
        return send(res, 200, acct.attach(ad));
        // [laqta-accounts] end
      }
      if (req.method === 'POST' && url.pathname === '/v1/video/edit') {
        if (cfg.proxyToken && req.headers['x-laqta-token'] !== cfg.proxyToken) {
          return send(res, 401, { error: 'unauthorized' });
        }
        const body = await readJson(req, cfg.maxBodyBytes);
        const v = validateVideo(body);
        if (v.error) return send(res, 400, { error: v.error });
        const acct = await accounts.beforeAi(req, v.value);
        const input = { ...v.value, plan: acct.plan };
        let ad;
        try {
          ad = cfg.apiKey ? await callGeminiVideo(cfg, input) : cleanAd(demoVideo(input), input.language);
        } catch (e) {
          acct.refund();
          throw e;
        }
        return send(res, 200, acct.attach({ ...ad, mode: input.mode }));
      }
      if (await accounts.handle(req, res, url, { send, readJson })) return; // [laqta-accounts] /v1/me, /v1/billing/verify
      send(res, 404, { error: 'not_found' });
    } catch (err) {
      const status = err.status || (err.message === 'invalid_json' ? 400 : err.name === 'TimeoutError' ? 504 : 500);
      // Never log request bodies or keys; only a short code.
      process.stderr.write(`[laqta-proxy] ${req.method} ${url.pathname} -> ${status} ${err.message}\n`);
      send(res, status, { error: err.name === 'TimeoutError' ? 'timeout' : err.message || 'server_error' });
    }
  });
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  const cfg = config();
  createApp().listen(cfg.port, '0.0.0.0', () => {
    const mode = cfg.apiKey
      ? `gemini free=${cfg.planAi.free.model} pro=${cfg.planAi.pro.model} premium=${cfg.planAi.premium.model}/${cfg.planAi.premium.thinkingLevel} business=${cfg.planAi.business.model}/${cfg.planAi.business.thinkingLevel}`
      : 'DEMO mode, no GEMINI_API_KEY';
    process.stdout.write(`Laqta proxy on :${cfg.port} [${mode}]\n`);
  });
}

function clientIp(req) {
  return String(req.headers['x-forwarded-for'] || req.socket.remoteAddress || '').split(',')[0].trim();
}

function rateLimited(hits, ip, perHour) {
  const now = Date.now();
  const recent = (hits.get(ip) || []).filter((t) => now - t < 3600_000);
  recent.push(now);
  hits.set(ip, recent);
  return recent.length > perHour;
}

function cors(req, res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET,POST,DELETE,OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type,X-Laqta-Token,Authorization'); // [laqta-accounts] +Authorization
  if (req.method === 'OPTIONS') {
    res.writeHead(204).end();
    return true;
  }
  return false;
}

function send(res, status, payload) {
  const body = Buffer.from(JSON.stringify(payload), 'utf8');
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Content-Length': body.length,
    ...(status === 413 ? { Connection: 'close' } : {}),
  });
  res.end(body);
}

function readJson(req, limit) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let size = 0;
    let tooBig = false;
    req.on('data', (c) => {
      if (tooBig) return; // drain the rest so the client can read our 413
      size += c.length;
      if (size > limit) {
        tooBig = true;
        chunks.length = 0;
        const e = new Error('payload_too_large');
        e.status = 413;
        reject(e);
        return;
      }
      chunks.push(c);
    });
    req.on('end', () => {
      if (tooBig) return;
      if (!chunks.length) return resolve({});
      try {
        resolve(JSON.parse(Buffer.concat(chunks).toString('utf8')));
      } catch {
        reject(new Error('invalid_json'));
      }
    });
    req.on('error', reject);
  });
}

function safeJson(text) {
  try {
    return JSON.parse(text);
  } catch {
    const m = text.match(/\{[\s\S]*\}/);
    try {
      return m ? JSON.parse(m[0]) : null;
    } catch {
      return null;
    }
  }
}

function loadEnv(path) {
  if (!existsSync(path)) return;
  for (const raw of readFileSync(path, 'utf8').split('\n')) {
    const line = raw.trim();
    if (!line || line.startsWith('#')) continue;
    const eq = line.indexOf('=');
    if (eq < 0) continue;
    const key = line.slice(0, eq).trim();
    let value = line.slice(eq + 1).trim();
    if (/^(['"]).*\1$/.test(value)) value = value.slice(1, -1);
    if (!(key in process.env)) process.env[key] = value;
  }
}
