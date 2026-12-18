/* Laqta app shell. Repeat visits can paint the loading screen while Render wakes.
   A new deploy replaces this file; the browser checks it on navigation. */
const VERSION = 'laqta-shell-v1';
const INDEX = 'index.html';
const SHELL = [
  INDEX,
  'icons/laqta-plate.png',
  'icons/laqta-frame.png',
  'icons/laqta-mark.png',
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(VERSION).then((cache) => cache.addAll(SHELL)).then(() => self.skipWaiting()),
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
  if (url.pathname.endsWith('/laqta-shell-sw.js')) return;

  const navigation =
    request.mode === 'navigate' || url.pathname === '/' || url.pathname.endsWith('/index.html');
  if (!navigation && !isShellImage(url.pathname)) return;

  event.respondWith(
    (async () => {
      const cache = await caches.open(VERSION);
      const key = navigation ? INDEX : request;
      const cached = await cache.match(key);
      const network = fetch(request)
        .then((response) => {
          if (response && response.ok) cache.put(key, response.clone());
          return response;
        })
        .catch(() => null);
      if (!navigation) return cached || (await network) || fetch(request);

      const slow = new Promise((resolve) => setTimeout(() => resolve('slow'), 1200));
      const winner = await Promise.race([network, slow]);
      if (winner && winner !== 'slow') return winner;
      if (cached) return cached;
      return (await network) || Response.error();
    })(),
  );
});
