class_name V3WebSound
extends RefCounted
## The phone's own player for V3Sound and Version 2's beds (12-30). In the browser Godot hands every sound to the page as a
## "sample" and cannot loop it there: when a loop ends, the page copies the whole sound (5 MB for 14 s, always stereo) and
## starts it again from where it was first started, so a loop begun near its end repeats only that end, with a gap each
## time. That made the places thin and cost speed. Here the page keeps one small mono copy of each sound, really loops
## it, and mixes on the browser's audio thread, not in the game's frame.
##
## Desktop, tests and tools/sound/record_scenes.gd do not use this: the engine mixes there and loops properly. Left and
## right follow the same rule in both (left = 1 - pan, right = 1 + pan).

const JS := """
(function(){
if (window.hcSnd) return;
var C = new (window.AudioContext || window.webkitAudioContext)({latencyHint: 'interactive'});
var M = C.createGain(); M.connect(C.destination);
var data = {}, bufs = {}, busy = {}, loops = {}, shots = [], last = performance.now(), asleep = false;
function wake(){ if (C.state !== 'running' && !document.hidden) C.resume().catch(function(){}); }
['pointerdown', 'pointerup', 'touchend', 'click', 'keydown'].forEach(function(e){ window.addEventListener(e, wake, true); });
document.addEventListener('visibilitychange', function(){ if (document.hidden) C.suspend(); else wake(); });
var D = [], q = [0.75, -0.75, 2.5, -2.5, 4.5, -4.5, 7, -7];
for (var s = 0; s < 16; s++) { var f = Math.round(Math.pow(s + 1, 2.75)); D.push(q.map(function(d){ var v = d * f; return v < 0 ? Math.ceil(v - 0.5) : Math.floor(v + 0.5); })); }
// QOA (Godot's packed sound) to samples, `most` at a time so a long one never holds up a frame
function open(b){
  var v = new DataView(b.buffer), n = v.getUint32(4), rate = (b[9] << 16) | (b[10] << 8) | b[11];
  return {v: v, b: b, n: n, rate: rate, out: new Float32Array(n), at: 0, p: 8, left: 0, h: new Int32Array(4), w: new Int32Array(4)};
}
function some(o, most){
  var end = Math.min(o.n, o.at + most), v = o.v, h = o.h, w = o.w, out = o.out;
  while (o.at < end) {
    if (o.left <= 0) {
      o.left = v.getUint16(o.p + 4); o.p += 8;
      for (var i = 0; i < 4; i++) { h[i] = v.getInt16(o.p + i * 2); w[i] = v.getInt16(o.p + 8 + i * 2); }
      o.p += 16;
    }
    var hi = v.getUint32(o.p), lo = v.getUint32(o.p + 4), t = D[hi >>> 28]; o.p += 8;
    hi = (hi << 4) | (lo >>> 28); lo <<= 4;
    var m = Math.min(20, o.left, o.n - o.at);
    for (var k = 0; k < m; k++) {
      var r = t[hi >>> 29]; hi = (hi << 3) | (lo >>> 29); lo <<= 3;
      var y = ((Math.imul(h[0], w[0]) + Math.imul(h[1], w[1]) + Math.imul(h[2], w[2]) + Math.imul(h[3], w[3])) >> 13) + r;
      y = y < -32768 ? -32768 : y > 32767 ? 32767 : y;
      var d = r >> 4;
      w[0] += h[0] < 0 ? -d : d; w[1] += h[1] < 0 ? -d : d; w[2] += h[2] < 0 ? -d : d; w[3] += h[3] < 0 ? -d : d;
      h[0] = h[1]; h[1] = h[2]; h[2] = h[3]; h[3] = y;
      out[o.at++] = y / 32768;
    }
    o.left -= m;
  }
  return o.at >= o.n;
}
function done(k, o){ var a = C.createBuffer(1, o.n, o.rate); a.copyToChannel(o.out, 0); bufs[k] = {a: a, t: C.currentTime}; delete busy[k]; return bufs[k]; }
function now(k){ var e = bufs[k]; if (!e) { if (!data[k]) return null; var o = open(data[k]); some(o, 1e9); e = done(k, o); } e.t = C.currentTime; return e.a; }
function slowly(k){
  if (busy[k] || !data[k]) return;
  var o = busy[k] = open(data[k]);
  (function go(){ if (some(o, 24000)) { done(k, o); if (loops[k]) set(k); } else setTimeout(go, 12); })();
}
function voice(buf, loop, pitch, off){
  var s = C.createBufferSource(), l = C.createGain(), r = C.createGain(), m = C.createChannelMerger(2);
  s.buffer = buf; s.loop = loop; s.playbackRate.value = pitch;
  l.gain.value = r.gain.value = 0;
  s.connect(l); s.connect(r); l.connect(m, 0, 0); r.connect(m, 0, 1); m.connect(M);
  s.start(0, off || 0);
  return {s: s, l: l, r: r, m: m};
}
function kill(v){ try { v.s.stop(); } catch (e) {} v.m.disconnect(); }
function set(k){
  var L = loops[k], t = C.currentTime, i;
  if (L.v <= 0) {
    if (L.vs) { var old = L.vs; L.vs = null; old.forEach(function(x){ x.l.gain.setTargetAtTime(0, t, 0.05); x.r.gain.setTargetAtTime(0, t, 0.05); }); setTimeout(function(){ old.forEach(kill); }, 400); }
    return;
  }
  if (!L.vs) {
    var e = bufs[k];
    if (!e) { slowly(k); return; }
    var from = Math.random();
    L.vs = [];
    for (i = 0; i < (L.wide > 0 ? 2 : 1); i++) L.vs.push(voice(e.a, true, L.pitch, (from + 0.43 * i) % 1 * e.a.duration));
  }
  if (bufs[k]) bufs[k].t = t;
  for (i = 0; i < L.vs.length; i++) {
    var p = L.pan + (L.vs.length > 1 ? L.wide * (i ? -1 : 1) : 0), g = L.v * (L.vs.length > 1 ? 0.71 : 1);
    p = p < -1 ? -1 : p > 1 ? 1 : p;
    L.vs[i].l.gain.setTargetAtTime(g * (1 - p), t, 0.06); L.vs[i].r.gain.setTargetAtTime(g * (1 + p), t, 0.06);
    L.vs[i].s.playbackRate.setTargetAtTime(L.pitch * (1 - 0.035 * i), t, 0.08);
  }
}
setInterval(function(){
  var t = C.currentTime, quiet = performance.now() - last > 2500;
  if (quiet !== asleep) { asleep = quiet; M.gain.setTargetAtTime(quiet ? 0 : 1, t, 0.2); }     // the game stands still: so does its sound
  for (var k in bufs) if (bufs[k].a.duration > 2 && t - bufs[k].t > 45 && !(loops[k] && loops[k].vs)) delete bufs[k];   // not heard for a while
}, 1000);
window.hcSnd = {
  give: function(k, s){ var b = atob(s), a = new Uint8Array(b.length); for (var i = 0; i < b.length; i++) a[i] = b.charCodeAt(i); data[k] = a; },
  loop: function(k, v, pan, pitch, wide){ var L = loops[k]; if (!L) { if (v <= 0) return; L = loops[k] = {vs: null}; } L.v = v; L.pan = pan; L.pitch = pitch; L.wide = wide; set(k); },
  shot: function(k, v, pan, pitch, to){
    if (C.state !== 'running') return;
    var a = now(k); if (!a) return;
    var x = voice(a, false, pitch, 0), t = C.currentTime, d = a.duration / pitch;
    x.l.gain.setValueAtTime(v * (1 - pan), t); x.r.gain.setValueAtTime(v * (1 + pan), t);
    if (to !== pan) { x.l.gain.linearRampToValueAtTime(v * (1 - to), t + d); x.r.gain.linearRampToValueAtTime(v * (1 + to), t + d); }
    shots.push(x); if (shots.length > 16) kill(shots.shift());
    x.s.onended = function(){ var i = shots.indexOf(x); if (i >= 0) shots.splice(i, 1); x.m.disconnect(); };
  },
  hush: function(){ for (var k in loops) { loops[k].v = 0; set(k); } shots.splice(0).forEach(kill); },
  tick: function(){ last = performance.now(); },
  stat: function(){ var n = 0, b = 0, k; for (k in loops) if (loops[k].vs) n += loops[k].vs.length; for (k in bufs) b += bufs[k].a.length * 4;
    return JSON.stringify({state: C.state, loops: n, shots: shots.length, held: Object.keys(data).length, open_mb: +(b / 1048576).toFixed(1)}); },
  ctx: C, out: M
};
})();
"""

var js: JavaScriptObject = null
var _sent := {}                 ## loop -> [volume, pan, pitch] the page has now
var _tick := 0.0
var _here := {}                 ## what has been handed over


func _init() -> void:
	JavaScriptBridge.eval(JS, true)
	js = JavaScriptBridge.get_interface("hcSnd")


## hands a sound over; the game keeps nothing of it
func give(key: String, st: AudioStreamWAV) -> bool:
	if js == null or st == null or st.format != AudioStreamWAV.FORMAT_QOA or st.stereo:
		return false
	js.give(key, Marshalls.raw_to_base64(st.data))
	_here[key] = true
	return true


func has(key: String) -> bool:
	return _here.has(key)


func shot(key: String, vol: float, pan: float, pitch: float, to := NAN) -> void:
	js.shot(key, vol, pan, pitch, pan if is_nan(to) else to)


## only sent when it can be heard to change
func loop(key: String, vol: float, pan := 0.0, pitch := 1.0, wide := 0.0) -> void:
	var was = _sent.get(key)
	if vol <= 0.0:
		if was != null:
			_sent.erase(key)
			js.loop(key, 0.0, 0.0, 1.0, 0.0)
		return
	if was != null and absf(vol - was[0]) < 0.03 * was[0] + 0.0005 and absf(pan - was[1]) < 0.02 and absf(pitch - was[2]) < 0.004:
		return
	_sent[key] = [vol, pan, pitch]
	js.loop(key, vol, pan, pitch, wide)


func hush() -> void:
	_sent.clear()
	js.hush()


func tick(dt: float) -> void:
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.5
		js.tick()
