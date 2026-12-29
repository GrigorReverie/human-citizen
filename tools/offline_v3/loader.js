// Version 3 offline loader. version.json lists the game as small content-named pieces (p/<hash>.bin); this keeps them on
// the phone and hands them to the engine. A launch plays the complete saved copy at once, with or without a network. A
// newer version is fetched quietly after the game has started (only the pieces that changed) and plays on the next launch.
// The list of what is saved lives in the same cache as the pieces, so the two can never disagree.
(function () {
  const PIECES = 'hcv3-pieces', READY = new URL('ready.json', location.href.split(/[?#]/)[0]).href;
  const at = (n) => new URL('p/' + n, READY).href;
  const realFetch = window.fetch.bind(window);
  const $ = (id) => document.getElementById(id);
  const wait = (ms) => new Promise((ok) => setTimeout(ok, ms));
  const mb = (b) => Math.max(1, Math.round(b / 1e6)) + ' MB';
  const L = window.hcOffline = { log: [], saved: false };
  const track = (k, v) => { L[k] = v; L.log.push(k); };
  const names = (m) => [...new Set([].concat(m.js.parts, m.wasm.parts, m.pck.parts, ...Object.values(m.packs).map((p) => p.parts)))];

  // ms 0 = stays until something replaces it; tap = what a tap on it does (without one, taps go through to the game)
  function toast(t, ms, tap) { const n = $('hcv3-toast'); n.textContent = t; n.classList.add('on'); n.classList.toggle('tap', !!tap); n.onclick = tap || null; clearTimeout(toast.t); if (ms) toast.t = setTimeout(() => n.classList.remove('on', 'tap'), ms); }
  const when = (m) => { try { return new Date(m.built).toLocaleString([], { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' }); } catch (e) { return m.built; } };
  function status(t) { L.status = t; $('hcv3-ver').textContent = t; }   // also always readable at the foot of the NOTE sheet
  function screen(title, text, share) { $('hcv3-gate').style.display = 'flex'; $('hcv3-title').textContent = title; $('hcv3-text').textContent = text; $('hcv3-steps').style.display = share ? 'block' : 'none'; }
  function bar(f) { $('hcv3-bar').style.display = f == null ? 'none' : 'block'; if (f != null) $('hcv3-fill').style.width = Math.round(100 * f) + '%'; }
  function button(id, text, fn) { const b = $(id); b.style.display = fn ? 'block' : 'none'; b.textContent = text || ''; b.onclick = fn || null; }

  async function latest() {
    const r = await realFetch('version.json?t=' + Date.now(), { cache: 'no-store' });
    if (!r.ok) throw new Error('version.json ' + r.status);
    return r.json();
  }
  async function missing(m, cache) {
    const have = new Set((await cache.keys()).map((k) => k.url));
    return names(m).filter((n) => !have.has(at(n)));
  }
  async function download(m, cache, onBytes) {
    const todo = await missing(m, cache), all = todo.reduce((s, n) => s + m.sizes[n], 0);
    let i = 0, got = 0, failed = null;
    if (onBytes) onBytes(0, all);
    async function worker() {
      while (i < todo.length && !failed) {
        const n = todo[i++];
        for (let tries = 0; ; tries++) {
          try {
            const r = await realFetch(at(n), { cache: 'no-store' });
            if (!r.ok) throw new Error('download ' + r.status);
            const b = await r.arrayBuffer();
            if (b.byteLength !== m.sizes[n]) throw new Error('download cut short');
            await cache.put(at(n), new Response(b, { headers: { 'Content-Type': 'application/octet-stream' } }));
            got += b.byteLength; if (onBytes) onBytes(got, all);
            break;
          } catch (e) { if (e.name === 'QuotaExceededError' || tries >= 3 || failed) { failed = failed || e; throw e; } await wait(700 * (tries + 1)); }
        }
      }
    }
    await Promise.all([worker(), worker(), worker(), worker()]);
    if ((await missing(m, cache)).length) throw new Error('some pieces are missing');
    return got;
  }
  const keep = (m, cache) => cache.put(READY, new Response(JSON.stringify(m), { headers: { 'Content-Type': 'application/json' } }));
  async function prune(cache, ms) {
    const ok = new Set([READY].concat(...ms.map((m) => names(m).map(at))));
    for (const k of await cache.keys()) if (!ok.has(k.url)) await cache.delete(k);
  }

  // The page must be in the care of its own worker before anything big is fetched (Version 2's worker covers the whole
  // site and would keep a second copy); with it in place the page itself also opens without a network.
  async function shell() {
    if (!('serviceWorker' in navigator)) return false;
    const mine = () => { const c = navigator.serviceWorker.controller; return !!c && c.scriptURL === new URL('sw.js', READY).href; };
    try { await navigator.serviceWorker.register('sw.js'); } catch (e) { return mine(); }
    for (let i = 0; i < 100 && !mine(); i++) await wait(100);
    return mine();
  }

  function gate() {   // iPhone / iPad in a browser tab: the home screen app is the copy that stays, so save it there
    const ios = /iPhone|iPad|iPod/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
    const app = navigator.standalone === true || matchMedia('(display-mode: standalone)').matches || matchMedia('(display-mode: fullscreen)').matches;
    if (!ios || app) return Promise.resolve();
    return new Promise((ok) => {
      screen('Human Citizen V3', 'Put it on your home screen, then open it from there once while you are online.', true);
      button('hcv3-b1', 'PLAY IN THIS TAB INSTEAD', () => { button('hcv3-b1'); ok(); });
    });
  }

  async function choose() {
    const cache = await caches.open(PIECES);
    const r = await cache.match(READY), saved = r ? await r.json() : null;
    if (saved && !(await missing(saved, cache)).length) { L.shell = await Promise.race([shell(), wait(2500).then(() => false)]); track('from', 'phone'); return { m: saved, cache, fresh: false }; }
    await gate();
    for (;;) {
      let m = null;
      button('hcv3-b1');
      screen('Human Citizen V3', 'Getting ready...');
      try {
        L.shell = await shell();
        if (navigator.storage && navigator.storage.persist) navigator.storage.persist().then((p) => track('persist', p), () => {});
        m = await latest();
        const t = await download(m, cache, (g, all) => { screen('Saving the game on this phone', mb(g) + ' of ' + mb(all) + '. Only once: keep this open until it starts.'); bar(all ? g / all : 1); });
        await keep(m, cache);
        track('from', 'download'); L.bytes = t;
        return { m, cache, fresh: true };
      } catch (e) {
        track('error', String(e && e.message || e)); bar(null);
        const full = e && e.name === 'QuotaExceededError';
        screen(full ? 'Not enough space' : 'The download stopped',
          full ? 'The game needs about ' + (m ? mb(m.total) : '80 MB') + ' free on this phone. Free some space, then try again.'
            : 'It needs a connection this first time. What is already saved stays, so it carries on from there.');
        await new Promise((ok) => button('hcv3-b1', 'TRY AGAIN', ok));
      }
    }
  }

  // Looks for a newer version, saves it whole, and says so: he may be about to lose his connection. "Saved" is only said
  // when every piece is on the phone. Runs after a launch, when he comes back to the app and when the network returns.
  let looking = false, looked = 0, ready = null;   // ready = a newer version saved during this session, waiting for a restart
  async function look(quiet) {
    if (looking || !game || !L.saved || (quiet && Date.now() - looked < 60000)) return;
    looking = true;
    const { m, cache } = game, have = ready || m;
    try {
      let next;
      try { next = await latest(); } catch (e) {
        looked = 0; track('update', 'offline'); status('Version of ' + when(have) + '. Saved on this phone.');
        if (!quiet) toast('Offline: playing the saved version of ' + when(m) + '.', 4000);
        return;
      }
      looked = Date.now();
      if (next.version !== have.version) {
        track('update', 'saving');
        const say = (g, all) => { const p = all ? Math.floor(100 * g / all) : 100, t = 'Saving a newer version: ' + p + '% of ' + mb(all) + '. Keep the game open.'; status(t); toast(t, 0); };
        try { await download(next, cache, say); await keep(next, cache); } catch (e) {
          looked = 0; track('update', 'failed: ' + e.message);
          status('Version of ' + when(have) + '. Saved on this phone. A newer one did not finish saving.');
          toast('The newer version did not finish saving' + (e.name === 'QuotaExceededError' ? ': the phone is out of space.' : '. It carries on next time you are online.') + ' The saved one still works.', 9000);
          return;
        }
        ready = next; track('update', next.version);
        await prune(cache, [m, next]);
      }
      if (ready) {
        status('Version of ' + when(ready) + ' is saved on this phone. It plays the next time you open the game.');
        toast('New version saved for offline' + (ready.news ? ': ' + ready.news : '') + '. Tap here to play it now.', 25000, () => location.reload());
      } else {
        track('update', 'none'); status('Version of ' + when(m) + '. Newest, saved on this phone.');
        if (!quiet) toast('Newest version, saved for offline (' + when(m) + ').', 5000);
        await prune(cache, [m]);
      }
    } finally { looking = false; }
  }

  function stream(cache, parts) {
    let i = 0;
    return new ReadableStream({
      async pull(ctl) {
        if (i >= parts.length) { ctl.close(); return; }
        const r = await cache.match(at(parts[i++]));
        if (!r) { ctl.error(new Error('A saved piece of the game is missing. Open it again with a connection.')); return; }
        ctl.enqueue(new Uint8Array(await r.arrayBuffer()));
      },
    });
  }
  let game = null;
  window.fetch = async function (input, init) {
    const url = (typeof input === 'string' ? input : input.url).split('?')[0], n = url.split('/').pop();
    if (!game) return realFetch(input, init);
    const { m, cache } = game;
    if (n === 'index.wasm') return new Response(stream(cache, m.wasm.parts).pipeThrough(new DecompressionStream('gzip')), { headers: { 'Content-Type': 'application/wasm' } });
    if (n === 'index.pck') return new Response(stream(cache, m.pck.parts), { headers: { 'Content-Type': 'application/octet-stream', 'Content-Length': String(m.pck.size) } });
    const pack = /^(outfit_.+)\.b64\.txt$/.exec(n);   // the game asks for its clothes and weapon packs as base64 text
    if (pack && m.packs[pack[1]]) {
      const blob = await new Response(stream(cache, m.packs[pack[1]].parts)).blob();
      const t = await new Promise((ok, no) => { const f = new FileReader(); f.onload = () => ok(f.result.slice(f.result.indexOf(',') + 1)); f.onerror = no; f.readAsDataURL(blob); });
      return new Response(t, { headers: { 'Content-Type': 'text/plain' } });
    }
    return realFetch(input, init);
  };

  window.hcBoot = async function () {
    if (!('caches' in window) || !window.DecompressionStream) { screen('This browser is too old', 'The offline game needs iOS 16.4 or newer.'); return; }
    game = await choose();
    const { m, cache, fresh } = game;
    L.version = m.version; L.build = m.build;
    const js = await new Response(stream(cache, m.js.parts)).blob();   // the engine script always belongs to the saved engine
    await new Promise((ok, no) => { const s = document.createElement('script'); s.src = URL.createObjectURL(new Blob([js], { type: 'text/javascript' })); s.onload = ok; s.onerror = no; document.body.appendChild(s); });
    screen('Human Citizen V3', 'Starting the version of ' + when(m) + '...'); bar(null); button('hcv3-b1');
    const cfg = { args: [], canvasResizePolicy: 2, emscriptenPoolSize: 8, ensureCrossOriginIsolationHeaders: false, executable: 'index', experimentalVK: false,
      fileSizes: { 'index.pck': m.pck.size, 'index.wasm': m.wasm.size }, focusCanvas: true, gdextensionLibs: [], godotPoolSize: 4 };
    window.engine = new Engine(cfg);   // the game's own scripts look for "engine"
    const lacks = Engine.getMissingFeatures({ threads: false });
    if (lacks.length) { screen('The game cannot run here', lacks.join(', ')); return; }
    await window.engine.startGame({ onProgress: (a, b) => { if (b > 0) bar(Math.min(1, a / b)); } });
    $('hcv3-gate').style.display = 'none';
    L.saved = !!L.shell && !(await missing(m, cache)).length;
    track('started', true);
    if (!L.saved) { status('Version of ' + when(m) + '. Not saved: this browser could not keep it.'); toast('Playing, but this browser could not save it for offline use.', 7000); return; }
    status('Version of ' + when(m) + '. Saved on this phone.');
    if (fresh) toast('Saved on this phone. You can play without a connection now.', 7000);
    setTimeout(() => look(fresh), 6000);   // the game starts first
    document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible') look(true); });   // iOS often resumes the app without reloading it
    window.addEventListener('online', () => look(true));
  };
})();
