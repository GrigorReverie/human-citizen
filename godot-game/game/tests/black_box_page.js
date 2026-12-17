const { chromium } = require('playwright');
const fs = require('fs');
(async () => {
  // the page-side hooks live in scripts/black_box.gd (JS_HOOKS); run:  NODE_PATH=$(npm root -g) node tests/black_box_page.js
  const gd = fs.readFileSync(__dirname + '/../scripts/black_box.gd', 'utf8');
  const hooks = gd.split('const JS_HOOKS := """')[1].split('"""')[0];
  const b = await chromium.launch();
  const ctx = await b.newContext();
  const page = await ctx.newPage();
  let out = [];
  const ok = (n, c, x='') => { out.push((c ? 'PASS  ' : 'FAIL  ') + n + (x ? '  ' + x : '')); };
  await page.setContent('<canvas id="canvas"></canvas>');
  // storage needs an origin: use a data-less http page
  await page.route('http://hc.test/**', r => r.fulfill({ contentType: 'text/html', body: '<canvas id="canvas"></canvas>' }));
  await page.goto('http://hc.test/');
  let r = await page.evaluate(hooks); ok('hooks install', r === 'ok', r);
  r = await page.evaluate(hooks); ok('hooks are idempotent', r === 'exists');
  await page.evaluate(() => window.hcBB.beat(JSON.stringify({ doing: 'flying', vid: 200, up: 5 })));
  let rec = await page.evaluate(() => JSON.parse(localStorage.getItem('hc-blackbox')));
  ok('beat stored, status running', rec.status === 'running' && rec.doing === 'flying' && rec.t > 0);
  // engine error line
  await page.evaluate(() => { console.error('ERROR: something broke'); console.error('ERROR: something broke'); });
  await page.waitForTimeout(800);
  rec = await page.evaluate(() => JSON.parse(localStorage.getItem('hc-blackbox')));
  ok('console.error captured + deduped', rec.errs.length === 1 && rec.errs[0].n === 2, JSON.stringify(rec.errs));
  // script error
  await page.evaluate(() => setTimeout(() => { throw new Error('boom'); }, 0));
  await page.waitForTimeout(800);
  rec = await page.evaluate(() => JSON.parse(localStorage.getItem('hc-blackbox')));
  ok('script error captured', rec.errs.some(e => /boom/.test(e.m)), JSON.stringify(rec.errs.map(e=>e.m)));
  // gl lost
  await page.evaluate(() => document.getElementById('canvas').dispatchEvent(new Event('webglcontextlost')));
  rec = await page.evaluate(() => JSON.parse(localStorage.getItem('hc-blackbox')));
  ok('graphics lost marks gl-lost', rec.status === 'gl-lost');
  await page.evaluate(() => document.getElementById('canvas').dispatchEvent(new Event('webglcontextrestored')));
  rec = await page.evaluate(() => JSON.parse(localStorage.getItem('hc-blackbox')));
  ok('restored goes back to running', rec.status === 'running');
  // hidden
  await page.evaluate(() => { Object.defineProperty(document, 'hidden', { value: true, configurable: true }); document.dispatchEvent(new Event('visibilitychange')); });
  rec = await page.evaluate(() => JSON.parse(localStorage.getItem('hc-blackbox')));
  ok('hidden marks hidden', rec.status === 'hidden');
  await page.evaluate(() => window.hcBB.beat(JSON.stringify({ doing: 'x' })));
  rec = await page.evaluate(() => JSON.parse(localStorage.getItem('hc-blackbox')));
  ok('a beat while hidden stays hidden', rec.status === 'hidden');
  await page.evaluate(() => { Object.defineProperty(document, 'hidden', { value: false, configurable: true }); document.dispatchEvent(new Event('visibilitychange')); });
  rec = await page.evaluate(() => JSON.parse(localStorage.getItem('hc-blackbox')));
  ok('visible again goes back to running', rec.status === 'running');
  // new page load reads prev, fake crash keeps "running"
  await page.evaluate(() => window.hcBB.beat(JSON.stringify({ doing: 'flying 2', vid: 300, up: 99 })));
  await Promise.all([page.waitForNavigation(), page.evaluate(() => window.hcBB.fake())]);
  rec = await page.evaluate(() => JSON.parse(localStorage.getItem('hc-blackbox')));
  ok('fake crash leaves status running (pagehide ignored)', rec.status === 'running' && rec.doing === 'flying 2', rec.status);
  await page.evaluate(hooks);
  const prev = await page.evaluate(() => window.hcBB.prev);
  ok('next start reads the old record', prev && prev.status === 'running' && prev.vid === 300);
  // a clean reload marks left
  await page.evaluate(() => window.hcBB.beat(JSON.stringify({ doing: 'clean' })));
  await Promise.all([page.waitForNavigation(), page.evaluate(() => location.reload())]);
  rec = await page.evaluate(() => JSON.parse(localStorage.getItem('hc-blackbox')));
  ok('clean reload marks left', rec.status === 'left', rec.status);
  console.log(out.join('\n'));
  await b.close();
})();
