// Build Book service worker: works offline, picks up new versions automatically.
const V = '20261222T0521';
const CACHE = 'bb-' + V;
const ENGINE = 'bb-engine';   // Path of Building files (5 MB): kept across site updates, replaced only when their ?v= changes
const SHELL = ['./', './index.html', './live.js', './stats.js', './engine/bbengine.js', './engine/pack.json', './content.json', './manifest.webmanifest', './icon-192.png', './icon-512.png'];
self.addEventListener('install', e => {
  e.waitUntil(caches.open(CACHE).then(c => c.addAll(SHELL)).then(() => self.skipWaiting()));
});
self.addEventListener('activate', e => {
  e.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k !== CACHE && k !== ENGINE).map(k => caches.delete(k)))).then(() => self.clients.claim()));
});
self.addEventListener('fetch', e => {
  const u = new URL(e.request.url);
  if (e.request.method !== 'GET' || u.origin !== location.origin) return;
  if (u.pathname.includes('/engine/') && u.searchParams.has('v')) {
    e.respondWith(caches.open(ENGINE).then(async c => {
      const hit = await c.match(e.request); if (hit) return hit;
      const r = await fetch(e.request);
      if (r.ok) {
        const keep = r.clone();
        for (const k of await c.keys()) if (new URL(k.url).searchParams.get('v') !== u.searchParams.get('v')) await c.delete(k);
        e.waitUntil(c.put(e.request, keep));
      }
      return r;
    }));
    return;
  }
  const fresh = u.pathname.endsWith('/') || /\.(html|js|json|webmanifest)$/.test(u.pathname);
  if (fresh) {
    // network first, so updates show up on the next open; cache when offline
    e.respondWith(fetch(e.request).then(r => { const c = r.clone(); caches.open(CACHE).then(x => x.put(e.request, c)); return r; })
      .catch(() => caches.match(e.request, { ignoreSearch: true })));
  } else {
    // pictures and downloads: cache first
    e.respondWith(caches.match(e.request).then(m => m || fetch(e.request).then(r => { const c = r.clone(); caches.open(CACHE).then(x => x.put(e.request, c)); return r; })));
  }
});
