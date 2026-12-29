// Human Citizen, Version 3 offline copy: keeps the small app shell of /v3/ on the phone. The heavy game pieces are
// kept by the page itself (cache "hcv3-pieces"), so they are never handled or stored twice here.
// Online the newest shell is used (giving up after 3 s on a weak signal); offline the saved one opens.
const CACHE = 'hcv3-shell-1';
const CORE = ['./', './manifest.webmanifest', './index.audio.worklet.js', './index.audio.position.worklet.js',
  './index.icon.png', './index.apple-touch-icon.png', './index.png', './icon-192.png', './icon-512.png'];
const ROOT = new URL('./', self.location).pathname;
self.addEventListener('install', e => {
  e.waitUntil(caches.open(CACHE).then(c => c.addAll(CORE.map(u => new Request(u, { cache: 'no-cache' })))).then(() => self.skipWaiting()));
});
self.addEventListener('activate', e => {
  e.waitUntil((async () => {
    for (const k of await caches.keys()) {
      if (k.startsWith('hcv3-shell-') && k !== CACHE) await caches.delete(k);
      // Version 2's worker covers the whole site until this one is in place: drop anything of ours it kept
      if (k.startsWith('hc-shell')) { const c = await caches.open(k); for (const r of await c.keys()) if (new URL(r.url).pathname.startsWith(ROOT)) await c.delete(r); }
    }
    await self.clients.claim();
  })());
});
self.addEventListener('fetch', e => {
  const req = e.request, url = new URL(req.url);
  if (req.method !== 'GET' || url.origin !== location.origin || !url.pathname.startsWith(ROOT)) return;
  const rel = url.pathname.slice(ROOT.length);
  if (rel.startsWith('p/') || rel === 'version.json') return;
  const page = req.mode === 'navigate';
  e.respondWith((async () => {
    const c = await caches.open(CACHE), key = page ? ROOT : url.pathname;
    const net = fetch(req, { cache: 'no-cache' }).then(async r => { if (r.ok) await c.put(key, r.clone()); return r; });
    const hit = await c.match(key);
    if (!hit) return net;
    e.waitUntil(net.catch(() => {}));
    return Promise.race([net.then(r => r.ok ? r : hit, () => hit), new Promise(ok => setTimeout(() => ok(hit), 3000))]);
  })());
});
