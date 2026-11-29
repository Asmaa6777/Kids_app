// Family Call service worker: keeps a copy of the app so it opens offline.
//
// Strategy: "network first". Try the internet; save a copy of what came back;
// if there's no connection, use the saved copy. So updates show up as soon as
// the phone is online, and the app still opens without a connection.
//
// Only our own files are cached. Requests to other servers (Firebase, LiveKit)
// are left alone: they need the internet anyway, and they carry family data
// that must not sit in a cache.
const CACHE = 'familycall-pwa-v1';
const SHELL = ['./', 'index.html', 'manifest.json', 'flutter_bootstrap.js', 'favicon.png', 'icons/Icon-192.png'];

self.addEventListener('install', (event) => {
  event.waitUntil(caches.open(CACHE).then((c) => c.addAll(SHELL)));
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  // Delete caches from older versions of this file.
  event.waitUntil(caches.keys().then((keys) => Promise.all(keys.filter((k) => k !== CACHE).map((k) => caches.delete(k)))));
  self.clients.claim();
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET' || new URL(req.url).origin !== self.location.origin) return;
  event.respondWith(
    fetch(req)
      .then((res) => {
        if (res.ok) {
          const copy = res.clone();
          caches.open(CACHE).then((c) => c.put(req, copy));
        }
        return res;
      })
      .catch(() => caches.match(req).then((hit) => hit || caches.match('index.html'))),
  );
});
