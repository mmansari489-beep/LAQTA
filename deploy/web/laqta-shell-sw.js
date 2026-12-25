/* LAQTA app shell. A new worker activates immediately and HTML stays network-first
   so a fresh deploy is not stuck behind an old cached build. */
const VERSION = 'laqta-shell-v2';
const INDEX = 'index.html';
const SHELL = [
  INDEX,
  'icons/laqta-plate.png',
  'icons/laqta-frame.png',
  'icons/laqta-mark.png',
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches
      .open(VERSION)
      .then((cache) => cache.addAll(SHELL))
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches
      .keys()
      .then((keys) =>
        Promise.all(
          keys
            .filter((key) => key.startsWith('laqta-shell-') && key !== VERSION)
            .map((key) => caches.delete(key)),
        ),
      )
      .then(() => self.clients.claim()),
  );
});

function isShellImage(pathname) {
  return (
    pathname.endsWith('/icons/laqta-plate.png') ||
    pathname.endsWith('/icons/laqta-frame.png') ||
    pathname.endsWith('/icons/laqta-mark.png')
  );
}

function isFresh(pathname) {
  return (
    pathname === '/' ||
    pathname.endsWith('/index.html') ||
    pathname.endsWith('/version.json') ||
    pathname.endsWith('/flutter_bootstrap.js') ||
    pathname.endsWith('/manifest.json') ||
    pathname.endsWith('/laqta-shell-sw.js') ||
    pathname.endsWith('/flutter_service_worker.js')
  );
}

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return;
  if (url.pathname.startsWith('/v1/') || url.pathname === '/health') return;
  if (
    url.pathname.startsWith('/privacy') ||
    url.pathname.startsWith('/terms') ||
    url.pathname.startsWith('/delete-account')
  ) {
    return;
  }

  const navigation =
    request.mode === 'navigate' ||
    url.pathname === '/' ||
    url.pathname.endsWith('/index.html');
  const fresh = navigation || isFresh(url.pathname);
  if (!fresh && !isShellImage(url.pathname)) return;

  event.respondWith(
    (async () => {
      const cache = await caches.open(VERSION);
      const key = navigation ? INDEX : request;
      try {
        const response = await fetch(request, { cache: 'no-store' });
        if (response && response.ok) cache.put(key, response.clone());
        return response;
      } catch (err) {
        const cached = await cache.match(key);
        if (cached) return cached;
        throw err;
      }
    })(),
  );
});
