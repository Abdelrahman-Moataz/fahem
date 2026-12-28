// فاهم: keeps the app on the phone between visits.
//
// This file is copied over Flutter's own service worker at build time, with
// __FAHEM_VERSION__ replaced by the commit it was built from. Flutter's
// bootstrap registers it as flutter_service_worker.js?v=<build>, so a new
// build always arrives as a new worker: it installs, takes over, deletes the
// caches of the build before it, and the following open runs the new app.
'use strict';

const VERSION = '__FAHEM_VERSION__';
const SHELL = 'fahem-shell-' + VERSION;
const RUNTIME = 'fahem-runtime-' + VERSION;
const CANVASKIT = 'https://www.gstatic.com/flutter-canvaskit/';

// Everything the app needs to start. Small files only: the big book texts are
// cached the first time a book is opened.
const PRECACHE = [
  'index.html',
  'manifest.json',
  'favicon.png',
  'flutter_bootstrap.js',
  'flutter.js',
  'main.dart.js',
  'assets/FontManifest.json',
  'assets/AssetManifest.bin.json',
  'assets/assets/fonts/Tajawal-Regular.ttf',
  'assets/assets/fonts/Tajawal-Medium.ttf',
  'assets/assets/fonts/Tajawal-Bold.ttf',
  'assets/assets/data/books.json',
  'assets/assets/data/situations.json',
  'icons/Icon-192.png'
];

self.addEventListener('install', (event) => {
  event.waitUntil((async () => {
    const cache = await caches.open(SHELL);
    await Promise.all(PRECACHE.map((url) => cache.add(new Request(url, { cache: 'no-cache' })).catch(() => {})));
    await self.skipWaiting();
  })());
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    const keep = [SHELL, RUNTIME];
    const keys = await caches.keys();
    await Promise.all(
      keys
        .filter((key) => key.indexOf('fahem-') === 0 && keep.indexOf(key) < 0)
        .map((key) => caches.delete(key))
    );
    await self.clients.claim();
  })());
});

async function cacheFirst(request, cacheName) {
  const cache = await caches.open(cacheName);
  const hit = await cache.match(request);
  if (hit) return hit;
  const response = await fetch(request);
  if (response && (response.ok || response.type === 'opaque')) {
    cache.put(request, response.clone()).catch(() => {});
  }
  return response;
}

// The page itself comes from the network when there is one, so a new build is
// picked up on the next open even if the worker has not turned over yet.
async function page(request) {
  const cache = await caches.open(SHELL);
  try {
    const response = await fetch(request);
    if (response && response.ok) {
      cache.put('index.html', response.clone()).catch(() => {});
      return response;
    }
  } catch (err) {
    // offline: fall through to the copy on the phone
  }
  const hit = await cache.match('index.html');
  return hit || fetch(request);
}

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET') return;
  if (request.mode === 'navigate') {
    event.respondWith(page(request));
    return;
  }

  const url = new URL(request.url);
  if (url.href.indexOf(CANVASKIT) === 0) {
    event.respondWith(cacheFirst(request, RUNTIME));
    return;
  }
  if (url.origin !== self.location.origin) return;

  const scope = new URL(self.registration.scope).pathname;
  if (url.pathname.indexOf(scope) !== 0) return;
  const rel = url.pathname.slice(scope.length);

  // Book texts are not cached here: they are the big files, the app keeps its
  // own copy, and holding a 1.4 MB body in the cache made the download fail.
  if (rel.indexOf('canvaskit/') === 0) {
    event.respondWith(cacheFirst(request, RUNTIME));
    return;
  }
  if (rel === 'main.dart.js' || rel.indexOf('assets/') === 0 || rel.indexOf('icons/') === 0 ||
      rel === 'flutter_bootstrap.js' || rel === 'flutter.js' || rel === 'manifest.json' || rel === 'favicon.png') {
    event.respondWith(cacheFirst(request, SHELL));
  }
});
