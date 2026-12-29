// NOTE in the offline copy: this page has no line to Claude, so SAVE keeps the note, its picture and where he was on the
// phone. The note sheet then offers to send everything saved, through the phone's own share sheet, once he is online.
// Works on top of the test link's note block (tools/web_feedback.html), which is used unchanged.
(function () {
  const $ = (id) => document.getElementById(id);
  const btn = $('hcfb-btn'), sheet = $('hcfb-sheet'), note = $('hcfb-note'), msg = $('hcfb-msg'), save = $('hcfb-send');
  if (!btn || !window.hcFbShot) return;
  let shot = null, state = {}, frames = 1, rows = [], files = [];
  const db = new Promise((ok, no) => { const r = indexedDB.open('hcv3-notes', 1); r.onupgradeneeded = () => r.result.createObjectStore('notes', { keyPath: 'id' }); r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error); });
  const run = async (mode, fn) => { const d = await db; return new Promise((ok, no) => { const t = d.transaction('notes', mode), q = fn(t.objectStore('notes')); t.oncomplete = () => ok(q && q.result); t.onerror = t.onabort = () => no(t.error); }); };

  const box = document.createElement('div'); box.id = 'hcv3-out';
  box.innerHTML = '<div id="hcv3-count"></div><div id="hcv3-row"><button id="hcv3-share" type="button">SEND SAVED</button><button id="hcv3-copy" type="button">COPY WORDS</button><button id="hcv3-del" type="button">DELETE</button></div>';
  sheet.appendChild(box);
  sheet.appendChild($('hcv3-ver'));   // which version this is, and whether it is saved
  save.textContent = 'SAVE';

  const words = (r) => 'Game note ' + r.id + ' (' + [r.state.build, r.state.place, r.state.time].filter(Boolean).join(', ') + ')\n' + (r.note || '(no words, see the picture)') +
    '\nDoing: ' + (r.state.doing || '?') + ' · ' + (r.state.fps || 0) + ' fps' + (r.state.resting ? ' (resting)' : r.state.slowest_ms ? ', slowest ' + r.state.slowest_ms + ' ms' : '') + ', ' + (r.state.draws || 0) + ' draws, video ' + (r.state.video_mb || 0) + ' MB';
  const all = () => 'Notes from Human Citizen V3, played offline:\n\n' + rows.map(words).join('\n\n');

  async function card(b64, r) {   // picture with the words under it, so a note survives apps that drop the text
    const im = new Image(); im.src = 'data:image/jpeg;base64,' + b64; await im.decode();
    const w = Math.min(1000, Math.max(640, im.width)), h = Math.round(im.height * w / im.width), c = document.createElement('canvas'), g = c.getContext('2d');
    const font = '24px -apple-system,system-ui,sans-serif', lines = []; g.font = font;
    for (const p of words(r).split('\n')) { let l = ''; for (const x of p.split(' ')) { if (l && g.measureText(l + ' ' + x).width > w - 32) { lines.push(l); l = x; } else l = l ? l + ' ' + x : x; } lines.push(l); }
    c.width = w; c.height = h + 24 + lines.length * 32;
    g.fillStyle = '#121418'; g.fillRect(0, 0, w, c.height); g.imageSmoothingEnabled = false; g.drawImage(im, 0, 0, w, h);
    g.font = font; g.fillStyle = '#efe6d4'; lines.forEach((l, i) => g.fillText(l, 16, h + 36 + i * 32));
    return new Promise((ok) => c.toBlob(ok, 'image/jpeg', 0.85));
  }
  async function refresh() {
    rows = (await run('readonly', (s) => s.getAll())) || [];
    files = rows.filter((r) => r.card).map((r) => new File([r.card], r.id + '.jpg', { type: 'image/jpeg' }));   // ready before the tap: sharing must start straight from it
    btn.dataset.n = rows.length || '';
    box.style.display = rows.length ? 'block' : 'none';
    $('hcv3-count').textContent = rows.length + (rows.length === 1 ? ' note' : ' notes') + ' saved on this phone' + (navigator.onLine ? '. Send them to your Claude project.' : '. Send when you are back online.');
    $('hcv3-share').style.display = navigator.share ? '' : 'none';
    disarm();
  }
  const own = window.hcFbShot;
  window.hcFbShot = function (b64, json, n) { shot = b64; frames = n || 1; try { state = JSON.parse(json); } catch (e) { state = {}; } own(b64, json, n); refresh().catch(() => {}); };

  let busy = false;
  save.addEventListener('click', async (ev) => {   // capture phase: runs instead of the test link's own SEND
    ev.stopImmediatePropagation(); ev.preventDefault();
    if (busy) return; busy = true;
    try {
      const r = { id: 'r' + Date.now(), t: Date.now(), note: note.value.trim(), frames, state };
      if (shot) try { r.card = await card(shot, r); } catch (e) { r.card_error = String(e); }
      await run('readwrite', (s) => s.put(r));
      await refresh();
      msg.textContent = 'Saved on this phone.';
      setTimeout(() => $('hcfb-cancel').click(), 1200);
    } catch (e) { msg.textContent = 'Could not save it: the phone may be out of space. Your words are still in the box.'; }
    busy = false;
  }, true);

  let armed = 0;
  function disarm() { clearTimeout(armed); armed = 0; $('hcv3-del').textContent = 'DELETE'; }
  $('hcv3-share').addEventListener('click', async () => {
    const d = { title: 'Human Citizen V3 notes', text: all() };
    if (files.length && navigator.canShare && navigator.canShare({ files })) d.files = files;
    try { await navigator.share(d); msg.textContent = 'Shared. Tap DELETE once you see them there.'; } catch (e) { if (e.name !== 'AbortError') msg.textContent = 'Sharing did not work here. Use COPY WORDS.'; }
  });
  $('hcv3-copy').addEventListener('click', async () => { try { await navigator.clipboard.writeText(all()); msg.textContent = 'Copied. Paste it to Claude.'; } catch (e) { msg.textContent = 'Could not copy here.'; } });
  $('hcv3-del').addEventListener('click', async () => {   // two taps, so a slip never loses his notes
    if (!armed) { $('hcv3-del').textContent = 'DELETE ALL ' + rows.length + '?'; armed = setTimeout(disarm, 4000); return; }
    await run('readwrite', (s) => s.clear()); await refresh(); msg.textContent = 'Deleted from this phone.';
  });
  refresh().catch(() => {});
})();
