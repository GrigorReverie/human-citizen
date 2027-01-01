class_name MetalTrial
extends CanvasLayer
## The graphics trial's one control: a small tab that says which way the game is drawn now, and a card that measures the
## same three views in either way and keeps both results side by side. Another way needs a new start of the app.

const CFG := "user://graphics.cfg"
const BOOK := "user://graphics_trial_2.json"
const START := {"save": "0", "at": "-12,38", "t": "16"}
const FOOT := "user://app_mem.txt"     # the whole app's memory as iOS counts it, written once a second by mem_watch.cpp
const MARKET := Vector2(100, -20)
# name, where, how wide the view, how many times the pixels that are worked out: the screen hides what lies above its own rate
const VIEWS := [["Landing pad", Vector2(-12, 38), 50.0, 1.0], ["Market, close", MARKET, 26.0, 1.0], ["Market, 2x the work", MARKET, 26.0, 2.0],
	["Market, 4x the work", MARKET, 26.0, 4.0], ["Market, 8x the work", MARKET, 26.0, 8.0]]
const MEM := "Whole app's memory, MB"
const SETTLE := 5.0
const SETTLE_SAME := 2.0             # (the same place once more, only heavier)
const TAKE := 4.0
const NAMES := {"gl": "TODAY'S GRAPHICS", "metal": "METAL"}
const INK := Color(0.055, 0.052, 0.05, 0.94)
const CREAM := Color(0.94, 0.9, 0.82)
const SOFT := Color(0.94, 0.9, 0.82, 0.62)
const AMBER := Color(0.98, 0.74, 0.28)

var main
var book := {"want": "gl", "res": {}}
var way := "gl"
var page: Control
var open := false
var at := -1                       # the view being measured
var note := ""
var _t := 0.0
var _n := 0
var _sum := 0.0
var _last := 0
var _slow := 0.0
var _fps := 0.0
var _tick := 0.0
var _back := {}
var _scale := 1.0
var _hits := {}
var _f: Font = load("res://ui/fonts/BarlowCondensed-SemiBold.ttf")
var _fm: Font = load("res://ui/fonts/BarlowCondensed-Medium.ttf")


static func begin(m) -> void:
	if m.opts.get("hud", "1") == "0":
		return
	var t := MetalTrial.new()
	t.main = m
	m.add_child(t)


func _ready() -> void:
	layer = 120
	process_priority = 200001
	way = "metal" if MetalLook.on() else "gl"
	var d = JSON.parse_string(FileAccess.get_file_as_string(BOOK)) if FileAccess.file_exists(BOOK) else null
	if d is Dictionary:
		book = d
	else:
		book["want"] = way            # (the first start of this build: whichever way the last one was left in)
	if book["want"] != way:
		note = "Metal didn't start, so this is today's graphics."
		open = true
	choose(way)                    # (it has shown a picture: it may start this way again)
	page = Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.draw.connect(_draw_page)
	add_child(page)
	print("TRIAL way ", way, " at ", Time.get_ticks_msec() / 1000.0, " s")
	if OS.get_cmdline_user_args().has("trialrun=1"):
		measure()


## before anything is drawn: until this start has shown a picture, the next one goes the old way, so Metal can never lock him out
static func guard() -> void:
	if MetalLook.on():
		_write("gl")


static func _write(w: String) -> void:
	var f := FileAccess.open(CFG, FileAccess.WRITE)
	if f != null:
		var m := "mobile" if w == "metal" else "gl_compatibility"
		f.store_string("[rendering]\n\nrenderer/rendering_method=\"%s\"\nrenderer/rendering_method.mobile=\"%s\"\n" % [m, m])


func choose(w: String) -> void:
	book["want"] = w
	_write(w)
	_keep()


func _keep() -> void:
	var f := FileAccess.open(BOOK, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(book))


func measure() -> void:
	open = true
	note = ""
	_back = {"p": main.captain.global_position, "z": main.rig._goal, "h": main.hour, "r": main.time_run}
	main.frame_cap.set_process(false)
	FrameCap.idle = false
	RenderingServer.render_loop_enabled = true
	main.time_run = false
	_back["q"] = main.quality.auto if main.get("quality") != null else false
	if main.get("quality") != null:
		main.quality.auto = false       # (nothing may give way by itself while it measures)
	main.hour = 16.0
	at = -1
	_next()


func _next() -> void:
	at += 1
	_t = 0.0
	_n = 0
	_sum = 0.0
	_slow = 0.0
	if at >= VIEWS.size():
		_over()
		return
	var p: Vector2 = VIEWS[at][1]
	main.captain.global_position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)
	main.rig._goal = VIEWS[at][2]
	main.rig.size = VIEWS[at][2]
	if VIEWS[at][3] > 1.0:
		if VIEWS[at - 1][3] == 1.0:
			_scale = get_viewport().scaling_3d_scale
		main.pixel.set_process(false)
		get_viewport().scaling_3d_scale = minf(_scale * sqrt(VIEWS[at][3]), 2.0)


func _over() -> void:
	at = -1
	main.captain.global_position = _back["p"]
	main.rig._goal = _back["z"]
	main.hour = _back["h"]
	main.time_run = _back["r"]
	main.pixel.set_process(true)
	if main.get("quality") != null:
		main.quality.auto = _back["q"]
	Engine.max_fps = int(FrameCap.cap_fps)
	main.frame_cap.set_process(FrameCap.cap_fps > 0.0)
	_keep()
	note = "Done. Now switch and measure the other way too." if book["res"].size() < 2 else "Both are measured. A screenshot of this card is all I need."
	print("TRIAL ", way, " ", JSON.stringify(book["res"]))


func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	_fps = lerpf(_fps, 1000.0 / maxf(ms, 1.0), 0.05)
	if at >= 0:
		Engine.max_fps = 0
		_t += minf(ms, 500.0) / 1000.0
		if main.get("grass") != null:
			main.grass._slow = 0.0
		var wait := SETTLE if VIEWS[at][3] == 1.0 else SETTLE_SAME
		if _t > wait:
			_n += 1
			_sum += ms
			_slow = maxf(_slow, ms)
		if _t > wait + TAKE and _n >= 5:
			if not book["res"].has(way):
				book["res"][way] = {}
			book["res"][way][VIEWS[at][0]] = [snappedf(1000.0 * _n / _sum, 0.1), snappedf(_slow, 0.1)]
			if VIEWS[at][3] == 1.0:
				var mb := int(FileAccess.get_file_as_string(FOOT)) if FileAccess.file_exists(FOOT) else 0
				if mb == 0:                    # (on a computer: the engine's own count)
					mb = roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
				book["res"][way][MEM] = [maxi(mb, int(book["res"][way].get(MEM, [0])[0]) if at > 0 else 0)]
			_next()
	_tick += ms
	if _tick > 400.0:
		_tick = 0.0
		page.queue_redraw()


# ------------------------------------------------------------------ the picture
func _box(r: Rect2, fill: Color, line: Color) -> void:
	var q := Rect2(r.position * V3Style.unit, r.size * V3Style.unit)      # (everything here is laid out in the phone's points)
	page.draw_rect(q, fill)
	page.draw_rect(q, line, false, V3Style.unit)


func _say(p: Vector2, t: String, size: int, c: Color, w := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT, f: Font = null) -> void:
	page.draw_string(f if f != null else _f, p * V3Style.unit, t, al, w * V3Style.unit if w > 0.0 else -1.0, roundi(size * V3Style.unit), c)


func _draw_page() -> void:
	_hits = {}
	var u := maxf(V3Style.unit, 0.001)
	var s := page.size / u
	var e := AppBuild.edges(Vector2(get_window().size)) / maxf(V3Style.phys * u, 0.001)
	var tab := Rect2(e.x + 12.0, e.y + 78.0, 152.0, 34.0)
	_box(tab, INK, CREAM if way == "metal" else SOFT)
	_say(tab.position + Vector2(10, 22), "%s  %d" % ["METAL" if way == "metal" else "TODAY'S", roundi(_fps)], 17, CREAM)
	_say(tab.position + Vector2(0, 22), "a second" if at < 0 else "measuring", 13, SOFT, 144.0, HORIZONTAL_ALIGNMENT_RIGHT, _fm)
	_hits["tab"] = tab
	if not open:
		return
	var w := minf(s.x - 24.0, 360.0)
	var c := Rect2(tab.position + Vector2(0, 42), Vector2(w, 364))
	c.position.y = minf(c.position.y, s.y - c.size.y - 12.0)
	_box(c, INK, SOFT)
	_hits["card"] = c
	var x := c.position.x + 14.0
	var y := c.position.y + 28.0
	_say(Vector2(x, y), "NOW: " + NAMES[way], 21, CREAM)
	y += 26.0
	var c1 := c.end.x - 14.0 - 160.0
	_say(Vector2(x, y), "Pictures a second", 15, SOFT, -1.0, HORIZONTAL_ALIGNMENT_LEFT, _fm)
	_say(Vector2(c1, y), "TODAY'S", 15, SOFT, 76.0, HORIZONTAL_ALIGNMENT_RIGHT)
	_say(Vector2(c1 + 84.0, y), "METAL", 15, SOFT, 76.0, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in VIEWS.size() + 1:
		y += 29.0
		var row: String = VIEWS[i][0] if i < VIEWS.size() else MEM
		_say(Vector2(x, y), row, 18, AMBER if at == i else CREAM, -1.0, HORIZONTAL_ALIGNMENT_LEFT, _fm)
		for k in 2:
			var r: Dictionary = book["res"].get(["gl", "metal"][k], {})
			_say(Vector2(c1 + 84.0 * k, y), (str(int(r[row][0])) if row == MEM else str(r[row][0])) if r.has(row) else "...", 21, CREAM, 76.0, HORIZONTAL_ALIGNMENT_RIGHT)
	y += 14.0
	page.draw_multiline_string(_fm, Vector2(x, y + 14.0) * u, ("Measuring %d of %d. Please don't touch the screen." % [at + 1, VIEWS.size()]) if at >= 0 else note,
			HORIZONTAL_ALIGNMENT_LEFT, (w - 28.0) * u, roundi(16 * u), 3, AMBER)
	if at >= 0:
		return
	var b := Rect2(x, c.end.y - 58.0, (w - 38.0) * 0.5, 44.0)
	_box(b, Color(0.98, 0.74, 0.28, 0.16), AMBER)
	_say(b.position + Vector2(0, 29), "MEASURE", 18, CREAM, b.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_hits["measure"] = b
	var b2 := Rect2(b.end.x + 10.0, b.position.y, b.size.x, 44.0)
	_box(b2, Color(1, 1, 1, 0.04), CREAM)
	_say(b2.position + Vector2(0, 29), "USE METAL" if book["want"] == "gl" else "USE TODAY'S", 18, CREAM, b2.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_hits["switch"] = b2


func _input(e: InputEvent) -> void:
	if not (e is InputEventScreenTouch or e is InputEventScreenDrag or e is InputEventMouseButton or e is InputEventMouseMotion):
		return
	if at >= 0:
		get_viewport().set_input_as_handled()     # (nothing moves while it measures)
		return
	var p: Vector2 = e.position / maxf(V3Style.unit, 0.001)
	var on := ""
	for k in _hits:
		if _hits[k].has_point(p) and (k != "card" or on == ""):
			on = k
	if on == "" and not open:
		return
	get_viewport().set_input_as_handled()
	if not (e is InputEventScreenTouch and e.pressed or e is InputEventMouseButton and e.pressed and e.device != InputEvent.DEVICE_ID_EMULATION):
		return
	match on:
		"tab": open = not open
		"measure": measure()
		"switch":
			choose("gl" if book["want"] == "metal" else "metal")
			note = "Set to %s. Close the app fully (swipe it away) and open it again." % ("Metal" if book["want"] == "metal" else "today's graphics") if book["want"] != way else "It stays as it is now."
		"": open = false
	page.queue_redraw()
