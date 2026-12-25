// Serves the Laqta web build and forwards API calls to the Gemini proxy.
// The Gemini key stays in GEMINI_API_KEY on the server and is never sent to the browser.
import http from 'node:http';
import { createReadStream, existsSync, statSync } from 'node:fs';
import { extname, join, normalize, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { spawn } from 'node:child_process';

const root = fileURLToPath(new URL('.', import.meta.url));
const webRoot = resolve(root, 'web');
const legalRoot = resolve(root, 'legal');
const legalPages = {
  '/privacy-policy': 'privacy-policy.html',
  '/privacy-policy.html': 'privacy-policy.html',
  '/delete-account': 'delete-account.html',
  '/delete-account.html': 'delete-account.html',
  '/terms': 'terms.html',
  '/terms.html': 'terms.html',
};
const backendPort = Number(process.env.BACKEND_PORT || 8787);
const port = Number(process.env.PORT || 10000);

const child = spawn(process.execPath, ['server.mjs'], {
  cwd: join(root, 'backend'),
  env: { ...process.env, PORT: String(backendPort) },
  stdio: 'inherit',
});
child.on('exit', (code) => {
  process.stderr.write(`backend exited ${code}\n`);
  process.exit(code || 1);
});

const types = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.svg': 'image/svg+xml',
  '.wasm': 'application/wasm',
  '.ico': 'image/x-icon',
  '.ttf': 'font/ttf',
  '.otf': 'font/otf',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
};

function isApi(pathname) {
  return pathname === '/health' || pathname.startsWith('/v1/');
}

function proxy(req, res) {
  const headers = { ...req.headers, host: `127.0.0.1:${backendPort}` };
  const upstream = http.request(
    { hostname: '127.0.0.1', port: backendPort, path: req.url, method: req.method, headers },
    (up) => {
      res.writeHead(up.statusCode || 502, up.headers);
      up.pipe(res);
    },
  );
  upstream.on('error', () => {
    res.writeHead(502, { 'content-type': 'application/json' });
    res.end('{"error":"backend"}');
  });
  req.pipe(upstream);
}

function legalFile(pathname) {
  const name = legalPages[pathname];
  if (!name) return null;
  const file = resolve(legalRoot, name);
  if (!file.startsWith(legalRoot) || !existsSync(file)) return null;
  return file;
}

const noStore = 'no-store, no-cache, must-revalidate';

function cacheHeaders(file) {
  const base = file.slice(file.lastIndexOf('/') + 1);
  if (
    base === 'index.html' ||
    base === 'version.json' ||
    base === 'flutter_bootstrap.js' ||
    base === 'manifest.json' ||
    base === 'laqta-shell-sw.js' ||
    base === 'flutter_service_worker.js'
  ) {
    return { 'cache-control': noStore, pragma: 'no-cache', expires: '0' };
  }
  return {};
}

function sendFile(res, file) {
  const type = types[extname(file).toLowerCase()] || 'application/octet-stream';
  res.writeHead(200, { 'content-type': type, ...cacheHeaders(file) });
  createReadStream(file).pipe(res);
}

const server = http.createServer((req, res) => {
  const url = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);
  if (isApi(url.pathname)) return proxy(req, res);
  const legal = legalFile(url.pathname);
  if (legal) {
    if (req.method !== 'GET' && req.method !== 'HEAD') {
      res.writeHead(405);
      res.end();
      return;
    }
    if (req.method === 'HEAD') {
      res.writeHead(200, {
        'content-type': 'text/html; charset=utf-8',
        'cache-control': noStore,
      });
      res.end();
      return;
    }
    return sendFile(res, legal);
  }
  if (req.method !== 'GET' && req.method !== 'HEAD') {
    res.writeHead(405);
    res.end();
    return;
  }
  const rel = normalize(decodeURIComponent(url.pathname)).replace(/^\/+/, '');
  let file = resolve(webRoot, rel || 'index.html');
  if (!file.startsWith(webRoot)) {
    res.writeHead(403);
    res.end();
    return;
  }
  if (!existsSync(file) || statSync(file).isDirectory()) file = join(webRoot, 'index.html');
  if (req.method === 'HEAD') {
    const type = types[extname(file).toLowerCase()] || 'application/octet-stream';
    res.writeHead(200, { 'content-type': type, ...cacheHeaders(file) });
    res.end();
    return;
  }
  sendFile(res, file);
});

function waitForBackend(tries = 40) {
  const req = http.get({ hostname: '127.0.0.1', port: backendPort, path: '/health' }, (r) => {
    r.resume();
    server.listen(port, '0.0.0.0', () => {
      process.stdout.write(`Laqta web on :${port}\n`);
    });
  });
  req.on('error', () => {
    if (tries <= 0) {
      process.stderr.write('backend did not start\n');
      process.exit(1);
    }
    setTimeout(() => waitForBackend(tries - 1), 250);
  });
}
waitForBackend();
