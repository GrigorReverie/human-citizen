class_name AppHealth
extends CanvasLayer
## How the app runs, written down in the background (1-1, Grigor: "integrate in terms of measuring performance, looking at
## what might be breaking ... more on the background for the developer side of it"). For the iPhone app; in Game in
## Claude it runs without a page and keeps nothing, and only feeds the bug reports (pixel/play/bug_reports.gd).
## Every second of play goes to the place and way of moving it was spent in: usual and lowest speed, slowest picture,
## most video memory. What the engine reports as broken is kept too, and how each session ended (V3BlackBox judges that).
## It stays on the phone: nothing is sent, nobody pays for it. The page (YOU, "How the app runs") puts it all on one
## screen, so one screenshot sent from TestFlight brings it here.

const FILE := "user://app_health.json"
const SAVE_EVERY := 20.0
const SPOTS := 9                   # on the page
const MAX_SPOTS := 60              # kept
const MAX_ERRS := 12
const SLOW := 20.0                 # pictures a second, over 20 s in one place: a bug report

var fb: FeedbackHook
var book := {"build": "", "spots": {}, "errs": {}, "ends": []}
var _t := 0.0
var _up := 0.0
var _before := ""                 # how the games before this one ran
var _ears: Ears
var _page: Control


## the engine's own error lines, from any thread
class Ears extends Logger:
	var lock := Mutex.new()
	var got: Array = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, traces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var via := ""
		for t in traces:
			if not t.is_empty():
				via = t.format(0, 2)
				break
		lock.lock()
		if got.size() < 40:
			got.append([via, "%s (%s:%d %s)" % [(rationale if rationale != "" else code).left(200), file.get_file(), line, function]])
		lock.unlock()

	func take() -> Array:
		lock.lock()
		var g := got
		got = []
		lock.unlock()
		return g


func setup(f: FeedbackHook) -> void:
	fb = f
	layer = 120
	var old = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	if old is Dictionary and old.get("spots") is Dictionary and old.get("errs") is Dictionary and old.get("ends") is Array:
		book = old
	_before = _runs()
	if book["build"] != fb.build:          # a new version starts its own measurements; the endings go on
		book["build"] = fb.build
		book["spots"] = {}
		book["errs"] = {}
		book["speed"] = []
	_ears = Ears.new()
	OS.add_logger(_ears)


func _exit_tree() -> void:
	if _ears != null:
		OS.remove_logger(_ears)


## how the last session ended, told once at the start
func ended(title: String, doing: String, up: float) -> void:
	book["ends"].append("%s, after %d min, %s" % [title, roundi(up / 60.0), doing])
	while book["ends"].size() > 5:
		book["ends"].pop_front()


## one second of play; fps INF = he stood still and the picture was held back on purpose
func second(spot: String, doing: String, fps: float, slow_ms: float, mb: int) -> void:
	if _before != "" and AppBuild.on():
		BugReports.tell("how it runs", _before)
		_before = ""
	_up += 1.0
	_t += 1.0
	for g in _ears.take():
		var e: String = g[1]
		BugReports.tell("error", e, {"stack": String(g[0]).left(900)})
		if book["errs"].has(e) or book["errs"].size() < MAX_ERRS:
			book["errs"][e] = int(book["errs"].get(e, 0)) + 1
	var s: Dictionary = book["spots"]
	if fps != INF and (s.has(spot) or s.size() < MAX_SPOTS):
		var o: Dictionary = s.get(spot, {"n": 0, "sum": 0.0, "low": 999.0, "slow": 0.0, "mb": 0, "doing": ""})
		o["n"] += 1
		o["sum"] += fps
		if fps < float(o["low"]):
			o["low"] = snappedf(fps, 0.1)
			o["doing"] = doing
		o["slow"] = maxf(o["slow"], roundf(slow_ms))
		o["mb"] = maxi(int(o["mb"]), mb)
		s[spot] = o
		if int(o["n"]) >= 20 and float(o["sum"]) / int(o["n"]) < SLOW:
			BugReports.tell("slow place", spot, {"usual": roundi(float(o["sum"]) / int(o["n"])), "slowest_ms": o["slow"]})
	if _t >= SAVE_EVERY:
		write()


## a Speed check's numbers (speed_check.gd), the newest three, so that one screenshot carries them
func speed(where: String, got: Dictionary) -> void:
	var l := PackedStringArray()
	for k in got:
		l.append("%s %s" % [k, String.num(got[k][0], 1)])
	var b: Array = book.get("speed", [])
	b.append("%s: %s, own code %s" % [where, ", ".join(l), got.get("all", [0, 0, 0])[2]])
	book["speed"] = b.slice(-3)
	write()


## the games so far on this version, sent once at each start (Grigor picked "app reports by itself", no screenshots): usual and
## lowest speed, slowest picture, memory and seconds for each place
func _runs() -> String:
	var s: Dictionary = book["spots"]
	var l := PackedStringArray()
	for k in s:
		var o: Dictionary = s[k]
		if int(o["n"]) >= 10:
			l.append("%s %d/%d %dms %dMB %ds" % [k, roundi(float(o["sum"]) / int(o["n"])), roundi(o["low"]), o["slow"], o["mb"], o["n"]])
	return "" if l.is_empty() else ("%s: %s" % [book["build"], "; ".join(l)]).left(900)


func write() -> void:
	_t = 0.0
	if not AppBuild.on():
		return
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(book))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and fb != null:
		write()


func text() -> String:
	var l := ["HOW THE APP RUNS", String(book["build"]), "This time: %d min, drawn with %s" % [roundi(_up / 60.0), "Metal" if MetalLook.on() else "the graphics before"] + (", %d shadow pictures checked" % ChipPictures.looked if ChipPictures.looked > 0 else ""), "", "SLOWEST PLACES (usual / lowest speed, slowest picture, memory)"]
	var s: Dictionary = book["spots"]
	var ks := s.keys().filter(func(k): return int(s[k]["n"]) >= 3)
	ks.sort_custom(func(a, b): return float(s[a]["sum"]) / int(s[a]["n"]) < float(s[b]["sum"]) / int(s[b]["n"]))
	for k in ks.slice(0, SPOTS):
		var o: Dictionary = s[k]
		l.append("%s: %d / %d, %d ms, %d MB, %d s" % [k, roundi(float(o["sum"]) / int(o["n"])), roundi(o["low"]), o["slow"], o["mb"], o["n"]])
		l.append("    lowest %s" % o["doing"])
	if ks.is_empty():
		l.append("Nothing measured yet: play for a minute.")
	if not book.get("speed", []).is_empty():
		l += ["", "SPEED CHECKS (ms a picture, with each part left out)"]
		l.append_array(book["speed"])
	l += ["", "WHAT BROKE"]
	if ChipPictures.mended > 0:
		l.append(ChipPictures.says())
	for e in book["errs"]:
		l.append("%s%s" % [e, "  x%d" % int(book["errs"][e]) if int(book["errs"][e]) > 1 else ""])
	if book["errs"].is_empty() and ChipPictures.mended == 0:
		l.append("Nothing.")
	l += ["", "HOW EARLIER GAMES ENDED"]
	for i in range(book["ends"].size() - 1, -1, -1):
		l.append(String(book["ends"][i]))
	if book["ends"].is_empty():
		l.append("No earlier game yet.")
	l += ["", "Take a screenshot and share it as beta feedback to send this. Tap to close."]
	return "\n".join(l)


func open() -> void:
	close()
	write()
	var vs := get_viewport().get_visible_rect().size
	var e := AppBuild.edges(Vector2(get_viewport().get_window().size)) / maxf(V3Style.phys, 0.001)
	var pt := V3Style.unit
	_page = ColorRect.new()
	_page.color = Color(0.05, 0.055, 0.065, 0.97)
	_page.size = vs
	_page.gui_input.connect(func(ev):
		if (ev is InputEventMouseButton or ev is InputEventScreenTouch) and not ev.pressed:
			close())
	var t := Label.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.add_theme_font_size_override("font_size", roundi(pt * 9.5))
	t.add_theme_color_override("font_color", V3Style.TEXT)
	t.position = Vector2(e.x + pt * 14, e.y + pt * 10)
	t.size = Vector2(vs.x - e.x - e.z - pt * 28, vs.y - e.y - e.w - pt * 20)
	t.clip_text = false
	t.text = text()
	_page.add_child(t)
	add_child(_page)


func close() -> void:
	if _page != null:
		_page.queue_free()
		_page = null
