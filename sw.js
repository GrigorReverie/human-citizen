// Human Citizen service worker: keeps the small app shell (loader page, engine script, icons) on the phone.
// Online it takes the newest shell (giving up after 3 s on a weak signal); offline it opens the saved one.
// The heavy game files are kept by the page itself (cache "hc-pieces"), not here.
const CACHE = 'hc-shell-v2';
const CORE = ['./', './index.html', './index.js', './manifest.webmanifest', './icon-192.png', './apple-touch-icon.png',
  './index.audio.worklet.js', './index.audio.position.worklet.js', './index.icon.png', './index.png'];
self.addEventListener('install', e => {
  e.waitUntil(caches.open(CACHE).then(c => Promise.all(CORE.map(u => c.add(u).catch(() => {})))));
  self.skipWaiting();
});
self.addEventListener('activate', e => {
  e.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k !== CACHE && k !== 'hc-pieces' && !k.startsWith('hcv3-')).map(k => caches.delete(k))))
    .then(() => self.clients.claim()));
});
self.addEventListener('fetch', e => {
  const req = e.request;
  if (req.method !== 'GET' || new URL(req.url).origin !== location.origin) return;
  if (new URL(req.url).pathname.startsWith(new URL('./v3/', self.location).pathname)) return;   // Version 3 has its own worker and caches
  e.respondWith(caches.open(CACHE).then(async c => {
    const key = req.mode === 'navigate' ? new Request(new URL(req.url).pathname) : req;
    const net = fetch(req, { cache: 'no-cache' }).then(r => { if (r && r.ok) e.waitUntil(c.put(key, r.clone())); return r; });
    const hit = await c.match(key, { ignoreSearch: req.mode === 'navigate' });
    if (!hit) return net;
    const slow = new Promise(ok => setTimeout(() => ok(hit), 3000));
    return Promise.race([net.catch(() => hit), slow]);
  }));
});
