const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const { pipeline } = require('node:stream');
const { createPreviewAi } = require('./preview_ai.cjs');
const { handleNearbyPlaces } = require('./preview_places.cjs');

const root = path.resolve(__dirname, '../build/web');
const deviceApk = path.resolve(__dirname, '../build/delivery/ResQ.apk');
const port = 8082;
const handleAi = createPreviewAi();
const contentTypes = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.json': 'application/json',
  '.webmanifest': 'application/manifest+json',
  '.wasm': 'application/wasm',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.ico': 'image/x-icon',
  '.otf': 'font/otf',
  '.ttf': 'font/ttf',
};

const mobileFrame = `<!doctype html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>ResQ mobile preview</title>
<style>
  html, body { margin: 0; height: 100%; background: #171b23; }
  body { display: grid; place-items: center; }
  iframe {
    display: block;
    width: min(390px, calc(100vw - 28px));
    height: min(844px, calc(100dvh - 28px));
    border: 6px solid #303746;
    border-radius: 28px;
    background: #0b0e14;
  }
  @media (max-width: 414px) {
    iframe { width: 100vw; height: 100dvh; border: 0; border-radius: 0; }
  }
</style>
<iframe title="ResQ local mobile web app" src="/"></iframe>
</html>`;

if (!fs.existsSync(path.join(root, 'main.dart.js'))) {
  throw new Error('Build the Flutter web preview before starting this server.');
}

http.createServer((request, response) => {
  const send = (status, type, body) => {
    response.writeHead(status, { 'Content-Type': type, 'Cache-Control': 'no-store' });
    response.end(request.method === 'HEAD' ? undefined : body);
  };
  let pathname;
  let url;
  try {
    url = new URL(request.url, 'http://localhost');
    pathname = decodeURIComponent(url.pathname);
  } catch {
    return send(400, 'text/plain', 'Invalid URL');
  }
  if (pathname.startsWith('/api/ai/') || pathname === '/api/places') {
    const api = pathname === '/api/places'
      ? () => handleNearbyPlaces(request, response, url)
      : () => handleAi(request, response, pathname);
    void Promise.resolve().then(api).catch(() => {
      if (!response.headersSent) {
        send(500, contentTypes['.json'], '{"error":"Local service unavailable."}');
      } else {
        response.destroy();
      }
    });
    return;
  }
  if (request.method !== 'GET' && request.method !== 'HEAD') {
    return send(405, 'text/plain', 'Method not allowed');
  }
  if (pathname === '/download/ResQ.apk') {
    fs.stat(deviceApk, (error, details) => {
      if (error || !details.isFile()) {
        return send(404, 'text/plain', 'ResQ APK has not been packaged.');
      }
      response.writeHead(200, {
        'Content-Type': 'application/vnd.android.package-archive',
        'Content-Disposition': 'attachment; filename="ResQ.apk"',
        'Content-Length': details.size,
        'Cache-Control': 'no-store',
      });
      if (request.method === 'HEAD') return response.end();
      pipeline(fs.createReadStream(deviceApk), response, () => {});
    });
    return;
  }
  if (pathname === '/mobile' || pathname === '/mobile/') {
    return send(200, contentTypes['.html'], mobileFrame);
  }
  const file = path.resolve(root, pathname === '/' ? 'index.html' : `.${pathname}`);
  if (!file.startsWith(root + path.sep)) {
    return send(404, 'text/plain', 'File not found');
  }
  fs.readFile(file, (error, bytes) => {
    if (error) return send(404, 'text/plain', 'File not found');
    return send(200, contentTypes[path.extname(file)] ?? 'application/octet-stream', bytes);
  });
}).listen(port, '127.0.0.1', () => {
  console.log(`ResQ mobile preview available at http://localhost:${port}/mobile`);
});
