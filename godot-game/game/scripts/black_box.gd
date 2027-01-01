class_name BlackBox
extends Node
## The black box (Grigor 12-17 17:51Z: "a crash monitor ingame that gives you the reason and the time it crashed").
## An iPhone that runs out of memory kills the page at once: nothing in the game can run at that moment. So the game
## writes where it is every 2 s (phone storage), the page watches for the ways a session can end (hidden, left, graphics
## lost, script errors, engine error lines), and the NEXT start reads the last record and says what ended it:
##   running -> no warning at all: the page was killed (most likely out of memory)
##   hidden  -> it was in the background when it ended (the phone closed it, normal for iOS)
##   gl-lost -> the phone took the graphics back (memory pressure)
##   left    -> a clean leave / reload (only reported when the engine had printed errors)
## A card shows it a few seconds after start (tap outside closes). SPEED tab: the report again, a COPY REPORT button,
## the last unclean endings, and FAKE A CRASH (to check the whole chain on the phone).
## Native (tests): the same record in user://black_box.json; link option bb=0 turns it off.

const KEY := "hc-blackbox"
const LOG_KEY := "hc-blackbox-log"
const FILE := "user://black_box.json"
const LOG_FILE := "user://black_box_log.json"
const BEAT := 2.0
const WATCH := 0.5
const SHOW_AFTER := 4.0
const MAX_EVENTS := 15
const MAX_LOG := 8
const AMBER := Color("e0a43a")

const JS_HOOKS := """
(function(){
 if(window.hcBB) return 'exists';
 var K='hc-blackbox', L='hc-blackbox-log';
 var B=window.hcBB={st:'running',errs:[],rec:null,frozen:false,t0:Date.now(),prev:null,timer:0};
 function ld(k){try{return JSON.parse(localStorage.getItem(k)||'null')}catch(e){return null}}
 B.prev=ld(K);
 function save(){
  if(B.frozen||!B.rec) return;
  var r=B.rec; r.status=B.st; r.errs=B.errs; r.t=Date.now();
  try{localStorage.setItem(K,JSON.stringify(r))}catch(e){}
 }
 B.save=save;
 B.beat=function(json){ try{B.rec=JSON.parse(json)}catch(e){return} save(); };
 function later(){ if(B.timer) return; B.timer=setTimeout(function(){B.timer=0;save();},500); }
 function err(m){
  m=String(m).slice(0,240);
  var l=B.errs[B.errs.length-1];
  if(l&&l.m===m){l.n=(l.n||1)+1;l.t=Date.now();}
  else{B.errs.push({t:Date.now(),m:m,n:1}); if(B.errs.length>6) B.errs.shift();}
  later();
 }
 window.addEventListener('error',function(e){err('script error: '+(e.message||e.type)+(e.filename?' ('+String(e.filename).split('/').pop()+':'+e.lineno+')':''));});
 window.addEventListener('unhandledrejection',function(e){err('promise: '+((e.reason&&e.reason.message)||e.reason));});
 var ce=console.error;
 console.error=function(){try{err(Array.prototype.slice.call(arguments).join(' '));}catch(x){} return ce.apply(console,arguments);};
 document.addEventListener('visibilitychange',function(){
  if(B.st==='left') return;   /* visibilitychange follows pagehide on a reload: it must not undo 'left' */
  B.st=document.hidden?'hidden':(B.st==='gl-lost'?'gl-lost':'running'); save();
 });
 window.addEventListener('pagehide',function(e){ B.st=e.persisted?'hidden':'left'; save(); });
 window.addEventListener('pageshow',function(e){ if(e.persisted){B.st='running';save();} });
 var c=document.getElementById('canvas');
 if(c){
  c.addEventListener('webglcontextlost',function(){B.st='gl-lost';err('graphics context lost');save();},false);
  c.addEventListener('webglcontextrestored',function(){B.st='running';save();},false);
 }
 B.fake=function(){ B.st='running'; save(); B.frozen=true; location.reload(); };
 B.info=function(){
  var m={}; try{m.dm=navigator.deviceMemory||0}catch(e){}
  try{if(performance.memory) m.js=Math.round(performance.memory.usedJSHeapSize/1048576)}catch(e){}
  m.ua=(navigator.userAgent||'').slice(0,120);
  return JSON.stringify(m);
 };
 B.when=function(t){ return new Date(t).toLocaleString([],{weekday:'short',hour:'2-digit',minute:'2-digit',second:'2-digit'}); };
 B.copy=function(s){ try{navigator.clipboard.writeText(s);return true}catch(e){return false} };
 B.setlog=function(s){ try{localStorage.setItem(L,s)}catch(e){} };
 B.getlog=function(){ try{return localStorage.getItem(L)||'[]'}catch(e){return '[]'} };
 return 'ok';
})()
"""

var main: Node
var web := false
var prev := {}                 # the record the last session left behind
var _away := false             # the app is not the one in front
var verdict := {}              # judge(prev)
var uptime := 0.0
var peak_vid := 0.0
var frozen := false
var log_list: Array = []
var _rec := {}
var _events: Array = []
var _watch := {}
var _t_beat := 0.0
var _t_watch := 0.0
var _card: CanvasLayer
var _shown := false
var _since_load := 0.0
var _info := {}
var _start_unix := 0.0


func setup(m: Node, opts: Dictionary) -> void:
	main = m
	web = OS.has_feature("web")
	# test runs (headless, or any -s script run) end by quit() and would leave "unexpected ending" records whose card then eats taps
	# in later UI tests: off by default there (link option bb=1 turns it on)
	var args := OS.get_cmdline_args()
	var scripted := "-s" in args or "--script" in args
	var default := "0" if DisplayServer.get_name() == "headless" or scripted else "1"
	if str(opts.get("bb", default)) == "0":
		set_process(false)
		return
	_start_unix = Time.get_unix_time_from_system()
	if web:
		JavaScriptBridge.eval(JS_HOOKS, true)
		var p = JavaScriptBridge.eval("JSON.stringify(window.hcBB.prev)", true)
		prev = _parse(p)
		_info = _parse(JavaScriptBridge.eval("window.hcBB.info()", true))
		log_list = _parse_arr(JavaScriptBridge.eval("window.hcBB.getlog()", true))
	else:
		prev = _read_file(FILE)
		log_list = _parse_arr(_read_text(LOG_FILE))
	verdict = judge(prev)
	if not verdict.is_empty() and verdict.get("unclean", false):
		log_list.append({"t": prev.get("t", 0), "code": verdict["code"], "title": verdict["title"], "doing": prev.get("doing", "")})
		while log_list.size() > MAX_LOG:
			log_list.pop_front()
		_write_log()
	_beat()


# ------------------------------------------------------------------ judging the last session
## what ended the last session. {} when there is nothing to say (first start, or a clean leave with nothing printed)
static func judge(p: Dictionary) -> Dictionary:
	if p.is_empty():
		return {}
	var st := str(p.get("status", "running"))
	var errs: Array = p.get("errs", [])
	var vid := float(p.get("vid", 0.0))
	var mem := "Memory at the last check: graphics %d MB (peak %d), engine %d MB." % [vid, float(p.get("peak_vid", vid)), float(p.get("stat", 0.0))]
	if AppBuild.on():                      # the iPhone app: closing it from the background is how an app is closed
		match st:
			"hidden", "left":
				return {"code": "clean", "unclean": false, "show": false, "title": "Closed normally", "why": ""}
			"running":
				return {"code": "killed", "unclean": true, "show": true, "title": "The app stopped without warning",
					"why": "It was on the screen and ended with no goodbye: a crash, or the phone took its memory back. " + mem}
	match st:
		"running":
			return {"code": "killed", "unclean": true, "show": true,
				"title": "The game stopped without warning",
				"why": "The page was closed from outside while it was running: no error, no way to say goodbye. On a phone this almost always means it ran out of memory and the browser killed it. " + mem}
		"hidden":
			return {"code": "background", "unclean": true, "show": true,
				"title": "The game was reloaded after being in the background",
				"why": "The page was hidden (you switched app, locked the phone or opened another tab) and the phone closed it to free memory, so it started again now. " + mem}
		"gl-lost":
			return {"code": "graphics", "unclean": true, "show": true,
				"title": "The phone took the graphics back",
				"why": "The WebGL graphics context was lost (the browser does this when memory is short). " + mem}
		"left":
			if errs.size() > 0:
				return {"code": "left-errors", "unclean": false, "show": false,
					"title": "Left cleanly, with engine messages",
					"why": "The page was left or reloaded normally, but the engine had printed errors."}
			return {"code": "clean", "unclean": false, "show": false, "title": "Left cleanly", "why": ""}
	return {"code": "unknown", "unclean": true, "show": true, "title": "Ended in an unknown way", "why": mem}


# ------------------------------------------------------------------ the record
func _process(delta: float) -> void:
	if frozen:
		return
	uptime += delta
	_since_load += delta
	_t_watch += delta
	_t_beat += delta
	if _t_watch >= WATCH:
		_t_watch = 0.0
		_look()
	if _t_beat >= BEAT and not _away:
		_t_beat = 0.0
		_beat()
	if not _shown and _since_load > SHOW_AFTER:
		_shown = true
		if verdict.get("show", false):
			show_card()


func _notification(what: int) -> void:
	# the app goes to the background: from here the phone may close it any time, and that is no crash
	if AppBuild.on() and is_processing() and not frozen and not _rec.is_empty():
		# (swiped away from the list of open apps it only loses the focus first, it is never told of the background: 01-01, four
		# games Grigor had closed by hand read as "stopped without warning")
		if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
			_away = true
			_rec["status"] = "hidden"
			_write_file(_rec)
		elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
			_away = false
			_beat()
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not web and not frozen:
		_rec["status"] = "left"
		_write_file(_rec)


func _mem() -> Dictionary:
	var vid := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	peak_vid = maxf(peak_vid, vid)
	return {"vid": snappedf(vid, 1.0), "peak_vid": snappedf(peak_vid, 1.0),
		"tex": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 1.0),
		"stat": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 1.0),
		"fps": int(Performance.get_monitor(Performance.TIME_FPS)),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT))}


## what he is doing right now, in words and numbers
func doing() -> String:
	var parts: Array = []
	var cap = main.get("captain")
	var fl = main.get("flight")
	var t20 = main.get("t20")
	if t20 != null and t20.get("flying") and t20.get("phase") != "parked":
		parts.append("flying the T-20 (%s)" % str(t20.get("phase")))
	elif cap != null and fl != null and cap.get("mode") == "seat":
		if fl.phase == "air":
			parts.append("flying the Brask, %d m up, %d m/s" % [fl.alt, fl.vel.length()])
		else:
			parts.append("in the Brask's chair (%s)" % fl.phase)
	elif cap != null:
		var m := str(cap.get("mode"))
		parts.append({"world": "on foot", "ship": "walking inside the Brask", "seat": "in the chair", "cave": "in a cave"}.get(m, m))
	var rig = main.get("rig")
	if rig != null and rig.camera != null:
		parts.append("view %d m" % rig.camera.size)
	return ", ".join(parts)


func _look() -> void:
	var now := {}
	var cap = main.get("captain")
	var fl = main.get("flight")
	var q = main.get("quality")
	var px = main.get("pixel")
	var it = main.get("interior")
	if cap != null:
		now["mode"] = str(cap.get("mode"))
	if fl != null:
		now["phase"] = str(fl.phase)
	if q != null:
		now["quality"] = int(q.level)
	if px != null:
		now["pixel"] = int(px.pix)
	if it != null:
		now["pictures"] = bool(it._lazy_done)
	var t20 = main.get("t20")
	if t20 != null:
		now["t20"] = str(t20.get("phase")) if t20.get("flying") else "-"
	var labels := {"mode": "captain", "phase": "ship", "quality": "quality level", "pixel": "pixel size", "pictures": "deck pictures loaded", "t20": "T-20"}
	var changed := false
	for k in now:
		if _watch.has(k) and _watch[k] != now[k]:
			_note("%s %s -> %s" % [labels[k], str(_watch[k]), str(now[k])])
			changed = true
		_watch[k] = now[k]
	if changed:
		_beat()


func _note(text: String) -> void:
	_events.append({"at": int(uptime), "e": text})
	while _events.size() > MAX_EVENTS:
		_events.pop_front()


## the last things that happened, with the second they happened in
func trail() -> Array:
	return _events.map(func(e): return "%d s: %s" % [e["at"], e["e"]])


func _beat() -> void:
	if frozen:
		return
	var rec := _mem()
	rec["status"] = "running"
	rec["start"] = _start_unix * 1000.0
	rec["up"] = int(uptime)
	rec["doing"] = doing()
	rec["events"] = _events
	var q = main.get("quality")
	var px = main.get("pixel")
	rec["quality"] = int(q.level) if q != null else -1
	rec["pixel"] = int(px.pix) if px != null else -1
	var pl = main.get("place")
	if pl != null and pl.get("loaded_fine") != null:
		rec["chunks"] = "%d fine, %d mid, %d far" % [pl.loaded_fine, pl.loaded_mid, pl.loaded_coarse]
	var ws := DisplayServer.window_get_size()
	rec["screen"] = "%dx%d" % [ws.x, ws.y]
	rec["engine"] = Engine.get_version_info().get("string", "")
	_rec = rec
	if web:
		JavaScriptBridge.eval("window.hcBB.beat(%s)" % JSON.stringify(JSON.stringify(rec)), true)
	else:
		rec["t"] = Time.get_unix_time_from_system() * 1000.0
		_write_file(rec)


# ------------------------------------------------------------------ the report
func when_text(t_ms: float) -> String:
	if web:
		return str(JavaScriptBridge.eval("window.hcBB.when(%d)" % int(t_ms), true))
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(int(t_ms / 1000.0) + bias)
	return "%02d:%02d:%02d" % [d["hour"], d["minute"], d["second"]]


func duration_text(sec: float) -> String:
	var s := int(sec)
	if s < 60:
		return "%d s" % s
	return "%d min %d s" % [s / 60, s % 60]


func report_text(p: Dictionary = {}, v: Dictionary = {}) -> String:
	if p.is_empty():
		p = prev
		v = verdict
	if p.is_empty():
		return "No earlier session on this phone yet."
	var l: Array = []
	l.append(str(v.get("title", "Last session")).to_upper())
	l.append("Time: %s (about, the last check was every 2 s)" % when_text(float(p.get("t", 0))))
	l.append("Lasted: %s" % duration_text(float(p.get("up", 0))))
	l.append("Reason: %s" % str(v.get("why", "")))
	l.append("Doing: %s" % str(p.get("doing", "?")))
	l.append("Memory: graphics %d MB (peak %d), textures %d MB, engine %d MB, %d objects" % [p.get("vid", 0), p.get("peak_vid", 0), p.get("tex", 0), p.get("stat", 0), p.get("objects", 0)])
	l.append("Speed: %d fps, quality level %d, pixel size %d, %s" % [p.get("fps", 0), p.get("quality", -1), p.get("pixel", -1), str(p.get("chunks", ""))])
	l.append("Screen %s, %s" % [str(p.get("screen", "?")), str(p.get("engine", ""))])
	var ev: Array = p.get("events", [])
	if ev.size() > 0:
		l.append("Just before:")
		for e in ev.slice(maxi(0, ev.size() - 6)):
			l.append("  +%s  %s" % [duration_text(float(e.get("at", 0))), str(e.get("e", ""))])
	var errs: Array = p.get("errs", [])
	if errs.size() > 0:
		l.append("Last engine messages:")
		for e in errs.slice(maxi(0, errs.size() - 4)):
			l.append("  %s%s" % [str(e.get("m", "")).left(160), "  (x%d)" % int(e["n"]) if int(e.get("n", 1)) > 1 else ""])
	if web and not _info.is_empty():
		l.append("Phone: %s" % str(_info.get("ua", "")))
	return "\n".join(l)


func copy_report() -> void:
	var t := report_text()
	DisplayServer.clipboard_set(t)
	if web:
		JavaScriptBridge.eval("window.hcBB.copy(%s)" % JSON.stringify(t), true)


func history_text() -> String:
	if log_list.is_empty():
		return "No unexpected endings recorded on this phone."
	var l: Array = []
	for e in log_list:
		l.append("%s  %s" % [when_text(float(e.get("t", 0))), str(e.get("title", ""))])
	return "\n".join(l)


## FAKE A CRASH: stop writing, leave the record at "running" and reload (web) so the next start shows the card
func fake_crash() -> void:
	if web:
		frozen = true
		JavaScriptBridge.eval("window.hcBB.fake()", true)
	else:
		_rec["status"] = "running"
		_write_file(_rec)
		frozen = true
		var pv := _rec.duplicate()
		pv["t"] = Time.get_unix_time_from_system() * 1000.0
		show_card(pv, judge(pv))


# ------------------------------------------------------------------ the card
func show_card(p: Dictionary = {}, v: Dictionary = {}) -> void:
	if p.is_empty():
		p = prev
		v = verdict
	if p.is_empty():
		return
	var ui: Node = main.get("ui")
	if ui == null:
		return
	hide_card()
	_card = CanvasLayer.new()
	_card.layer = 60
	var veil := Control.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	veil.gui_input.connect(func(ev):
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			hide_card())
	_card.add_child(veil)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", ui._box(Color(0.07, 0.07, 0.08, 0.92), AMBER, 1, 10))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(minf(360.0, get_viewport().get_visible_rect().size.x - 28.0), 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	box.add_child(ui._label(str(v.get("title", "Last session")).to_upper(), 14, AMBER))
	var body: Label = ui._label("\n".join(report_text(p, v).split("\n").slice(1)), 12)   # the title is the card's own heading
	body.custom_minimum_size = Vector2(300, 0)
	box.add_child(body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var copy: Button = ui._button("COPY REPORT", true)
	copy.pressed.connect(func():
		copy_report()
		copy.text = "COPIED")
	row.add_child(copy)
	var ok: Button = ui._button("OK")
	ok.pressed.connect(hide_card)
	row.add_child(ok)
	box.add_child(row)
	_card.add_child(panel)
	main.add_child(_card)


func hide_card() -> void:
	if _card != null and is_instance_valid(_card):
		_card.queue_free()
	_card = null


func card_open() -> bool:
	return _card != null and is_instance_valid(_card)


# ------------------------------------------------------------------ storage
static func _parse(v: Variant) -> Dictionary:
	if v == null or str(v) in ["", "null", "undefined"]:
		return {}
	var r = JSON.parse_string(str(v))
	return r if r is Dictionary else {}


static func _parse_arr(v: Variant) -> Array:
	if v == null or str(v) in ["", "null", "undefined"]:
		return []
	var r = JSON.parse_string(str(v))
	return r if r is Array else []


static func _read_text(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path)


static func _read_file(path: String) -> Dictionary:
	return _parse(_read_text(path))


static func _write_file(rec: Dictionary) -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(rec))


func _write_log() -> void:
	var s := JSON.stringify(log_list)
	if web:
		JavaScriptBridge.eval("window.hcBB.setlog(%s)" % JSON.stringify(s), true)
	else:
		var f := FileAccess.open(LOG_FILE, FileAccess.WRITE)
		if f:
			f.store_string(s)
