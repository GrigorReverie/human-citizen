#!/usr/bin/env node
// Packs for the browser page as tighter text (01-02). Game in Claude takes only text and pictures, 256 MiB in all; base64 puts
// a third on top of every pack, this form about 17.6 %, which makes room for nearly all the fine pictures.
//   node tools/text7.js OUT_DIR file ...        pack.pck -> OUT_DIR/pack.t7.txt (index.pck -> pck0, pck1; index.wasm -> wasm.gz)
// The form: the length in figures and a line end, then the bits seven at a time, each as the plain character of that number. What a
// text should not hold (control characters) goes as one two-byte character together with the next six bits. Always valid UTF-8.
// The reading side is hcBytes in tools/web_pixel_index.html; this script reads it from there and checks every file it writes.
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const BAD = [];
for (let c = 0; c < 32; c++) if (c !== 9 && c !== 10 && c !== 12) BAD.push(c);
const AT = new Int8Array(128).fill(-1);
BAD.forEach((c, i) => { AT[c] = i; });

function encode(a) {
  const head = Buffer.from(a.length + '\n');
  const o = Buffer.allocUnsafe(head.length + Math.ceil(a.length * 16 / 13) + 16);
  head.copy(o);
  let p = head.length, acc = 0, n = 0, i = 0;
  const end = a.length + 2;                       // (two empty bytes more, so that the last bits are always complete)
  const take = k => {
    while (n < k) { acc = ((acc & 0xffff) << 8) | (i < a.length ? a[i] : 0); i++; n += 8; }
    n -= k;
    return (acc >> n) & ((1 << k) - 1);
  };
  while (i < end) {
    const c = take(7);
    if (AT[c] < 0) { o[p++] = c; continue; }
    const v = 0xA0 + AT[c] * 64 + take(6);
    o[p++] = 0xC0 | (v >> 6); o[p++] = 0x80 | (v & 63);
  }
  return o.subarray(0, p);
}

const page = fs.readFileSync(path.join(__dirname, 'web_pixel_index.html'), 'utf8');
const hcBytes = new Function(/\/\/ <text7>([\s\S]*?)\/\/ <\/text7>/.exec(page)[1] + '; return hcBytes;')();
const out = process.argv[2];
let raw = 0, text = 0;
function put(name, a) {
  const t = encode(a), b = hcBytes(new Uint8Array(t));
  if (Buffer.compare(Buffer.from(b.buffer, b.byteOffset, b.length), a) !== 0) throw new Error(name + ' does not read back');
  new TextDecoder('utf-8', { fatal: true }).decode(t);
  fs.writeFileSync(path.join(out, name + '.t7.txt'), t);
  raw += a.length; text += t.length;
}
for (const f of process.argv.slice(3)) {
  const a = fs.readFileSync(f), n = path.basename(f);
  if (n === 'index.pck') { const h = a.length >> 1; put('pck0', a.subarray(0, h)); put('pck1', a.subarray(h)); }
  else if (n === 'index.wasm') put('wasm.gz', zlib.gzipSync(a, { level: 9 }));
  else put(n.replace(/\.pck$/, ''), a);
}
console.log('TEXT7 %s MB of packs are %s MB of text, all read back alike', (raw / 1e6).toFixed(1), (text / 1e6).toFixed(1));
