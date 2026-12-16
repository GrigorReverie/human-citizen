// Human Citizen service worker: the app shell opens instantly from cache and refreshes in the background.
// The heavy game files are cached by the page itself (cache "hc-pieces"), not here.
const CACHE = 'hc-shell-v1';
const CORE = ['./', './index.html', './index.js', './manifest.webmanifest', './icon-192.png', './apple-touch-icon.png',
  './index.audio.worklet.js', './index.audio.position.worklet.js', './index.icon.png', './index.png'];
self.addEventListener('install', e => {
  e.waitUntil(caches.open(CACHE).then(c => Promise.all(CORE.map(u => c.add(u).catch(() => {})))));
  self.skipWaiting();
});
self.addEventListener('activate', e => {
  e.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k !== CACHE && k !== 'hc-pieces').map(k => caches.delete(k))))
    .then(() => self.clients.claim()));
});
self.addEventListener('fetch', e => {
  const req = e.request;
  if (req.method !== 'GET' || new URL(req.url).origin !== location.origin) return;
  e.respondWith(caches.open(CACHE).then(async c => {
    const hit = await c.match(req, {ignoreSearch: req.mode === 'navigate'});
    const net = fetch(req).then(r => { if (r && r.ok) c.put(req, r.clone()); return r; }).catch(() => hit);
    if (hit) { e.waitUntil(net); return hit; }
    return net;
  }));
});
