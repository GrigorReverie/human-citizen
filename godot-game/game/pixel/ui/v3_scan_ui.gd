class_name V3ScanUI
extends Control
## How scanning looks and is held (Grigor's pick of the mock-up, 2027-01-01). The rules are V3Scan's.
##   - hold any SCAN control (the wrist device's for his own scan, the rover's, a ring's Scan, SQUAD's SCAN HERE, Kaia's on CREW): the choice
##     opens beside the finger. Slide and let go, or let go and tap one; picking one also scans. A quick tap = the last choice
##   - marks in the land: a rough echo is a dashed circle with a ?, a sharp one a round badge; a tap on a sharp one reads it
##   - reading: he slides until his wave lies on the echo's wave and keeps it there a moment, or Kaia does it
##   - weather: a strip with what is coming, and the wind
## The choice and the reading panel are drawn here, over the HUD and the wrist device; the marks by draw_live on the HUD.

const HOLD_S := 0.28
const ROW := 46.0                    # pt
const LIST_W := 196.0
const HEAD := 30.0
const MATCH := 0.045
const MATCH_S := 0.7
const PLATE_S := 5.0                 # s a new echo wears its name
const XRAY_S := 3.6

var hud
var main
var scan: V3Scan
var list_open := false
var hot := ""                        # the kind under the finger
var held := false                    # the finger that opened it is still down
var key := ""                        # the echo being read
var v := 0.5
var match_t := 0.0
var _list := Rect2()
var _list_way := "foot"
var _fire := Callable()
var _anchor := Vector2.ZERO
var _t := 0.0
var _open_t := 0.0
var _sliding := false
var _down := ""
var _hits: Array = []                # [key, screen pos] of the sharp marks on screen
var _ups: Array = []                 # names already placed this frame
var _bat
var _xray: PackedVector3Array = []
var _xray_at := -99.0
var _xray_r := 0.0
var _xray_c := Vector2.ZERO


func setup(h) -> void:
	hud = h
	main = h.main
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func ready_() -> bool:
	if scan == null and main.get("play") != null and main.play.get("scan") != null:
		scan = main.play.scan
		scan.scanned.connect(_on_scan)
	return scan != null


func _sound(n: String) -> void:
	if main.play.sound != null:
		main.play.sound.life.one(n)


# ------------------------------------------------------------------ which controls hold the choice
## a HUD button, a ring item or a hold button with a scan behind it: what it fires ({} = it has none)
func holds(id: String) -> Dictionary:
	if not ready_():
		return {}
	if id == "device":
		return {"way": scan.way(), "fire": func(): hud.device.scan()} if hud.device.signal_ok() else {}
	if id == "r_fire" and main.get("rover") != null and main.rover.tool == "scan" or id == "r_scan":
		return {"way": "mast" if main.rover.mast_raised() else "rover", "fire": func(): main.ui_press(id)}
	if id == "ship_scan":
		return {"way": "ship", "fire": func(): main.ui_press(id)}
	if id == "shout" or id.begins_with("spot:sq_scan:"):
		return {"way": "beacon", "fire": (func(): hud.squad.do_shout("scan")) if id == "shout" else (func(): main.ui_press(id))}
	return {}


## a quick tap on one: the last choice again; his very first asks
func tap(id: String, at: Vector2) -> bool:
	var h := holds(id)
	if h.is_empty():
		return false
	if not scan.chosen:
		open_list(h, at)
		held = false
		return true
	h["fire"].call()
	return true


# ------------------------------------------------------------------ the choice
func open_list(h: Dictionary, at: Vector2, r := 25.0) -> void:
	_fire = h["fire"]
	_list_way = h["way"]
	_anchor = at
	list_open = true
	held = true
	hot = ""
	_open_t = 0.0
	var pt := V3Style.pt(1)
	var vs: Vector2 = hud.vsize()
	var hgt := pt * (HEAD + ROW * ScanKinds.KINDS.size() + 6.0)
	if hgt > vs.y - hud.safe_top - hud.safe_bottom - pt * 8:
		hgt = vs.y - hud.safe_top - hud.safe_bottom - pt * 8
	var w := pt * LIST_W
	var x := at.x - pt * (r + 22.0) - w
	if x < pt * 6:                                  # no room on its left: over the finger, in the middle
		x = clampf(at.x - w * 0.5, pt * 6, vs.x - w - pt * 6)
	var y := clampf(at.y - hgt * 0.62, hud.safe_top + pt * 4, vs.y - hud.safe_bottom - hgt - pt * 4)
	_list = Rect2(x, y, w, hgt)
	if _list.grow(pt * 4).has_point(at):
		_list.position.y = maxf(at.y - pt * (r + 14.0) - hgt, hud.safe_top + pt * 4)
	if Input.has_method("vibrate_handheld"):
		Input.vibrate_handheld(15)
	_sound("ui_open")


func close_list() -> void:
	list_open = false
	held = false
	hot = ""


func row_rect(i: int) -> Rect2:
	var pt := V3Style.pt(1)
	var rh := (_list.size.y - pt * (HEAD + 6.0)) / ScanKinds.KINDS.size()
	return Rect2(_list.position + Vector2(pt * 4, pt * HEAD + rh * i), Vector2(_list.size.x - pt * 8, rh))


func _row_at(p: Vector2) -> String:
	var pt := V3Style.pt(1)
	for i in ScanKinds.KINDS.size():
		var r := row_rect(i)
		# with the finger still down a row reaches as far as the button: no need to cover the words with the thumb
		if held and _list.end.x < _anchor.x:
			r.size.x = maxf(r.size.x, _anchor.x - pt * 24 - r.position.x)
		if r.has_point(p):
			return ScanKinds.KINDS[i]["id"]
	return ""


func hover(p: Vector2) -> void:
	var was := hot
	hot = _row_at(p)
	if hot != was and hot != "":
		_sound("ui_tick")


func _choose(k: String) -> void:
	close_list()
	scan.choose(k)
	_sound("ui_confirm")
	_fire.call()


# ------------------------------------------------------------------ touch (from V3Hud, before anything else)
func busy() -> bool:
	return list_open or key != ""


func down(p: Vector2) -> void:
	_down = ""
	if list_open:
		held = false
		hover(p)
		return
	var g := panel()
	for k in g:
		if k != "sheet" and k != "wave" and V3Style.touch(g[k]).has_point(p):
			_down = k
	if _down == "" and g.has("track") and (g["wave"] as Rect2).has_point(p):
		_down = "track"
	if _down == "track":
		_sliding = true
		_slide(p)
	elif _down == "" and not (g["sheet"] as Rect2).has_point(p):
		_down = "out"


func move(p: Vector2) -> void:
	if list_open:
		hover(p)
	elif _sliding:
		_slide(p)


func up(p: Vector2, moved: float) -> void:
	if list_open:
		hover(p)
		if hot != "":
			_choose(hot)
		elif held and moved < V3Style.pt(20):
			held = false                     # he let go on the button: the choice stays for a tap
		else:
			close_list()
		return
	_sliding = false
	var g := panel()
	if _down == "out":
		if not (g["sheet"] as Rect2).has_point(p):
			close()
	elif _down != "" and g.has(_down) and V3Style.touch(g[_down]).has_point(p):
		match _down:
			"close": close()
			"kaia":
				scan.kaia_read(key)
			"self":
				scan.echoes[key]["again"] = true
				v = 0.5
				match_t = 0.0
			"guide":
				hud.toast(scan.guide(key))
				close()
	_down = ""


func _slide(p: Vector2) -> void:
	var tr: Rect2 = panel().get("track", Rect2())
	if tr.size.x > 0.0:
		v = clampf((p.x - tr.position.x) / tr.size.x, 0.0, 1.0)


# ------------------------------------------------------------------ reading
## a tap on an echo, in the land or on the chart
func tap_echo(k: String) -> void:
	var e: Dictionary = scan.echoes.get(k, {})
	if e.is_empty():
		return
	if not e["sharp"]:
		hud.toast("Too rough to read. Scan again from another spot.")
		return
	key = k
	v = 0.5
	match_t = 0.0
	_open_t = 0.0
	e.erase("again")
	_sound("ui_open")


func close() -> void:
	key = ""
	_sliding = false


func echo() -> Dictionary:
	return scan.echoes.get(key, {}) if scan != null else {}


func _unread(e: Dictionary) -> bool:
	return int(e["read"]) == 0 or int(e["read"]) == 1 and e.get("again", false)


## where the echo's wave lies, 0..1; what moves does not hold still
func target() -> float:
	var h := absi(hash(key))
	var f := 0.08 + 0.26 * float(h % 101) / 100.0
	if h % 2 == 0:
		f = 1.0 - f
	if echo().get("moves", false):
		f += 0.05 * sin(0.9 * _t)
	return f


func panel() -> Dictionary:
	var e := echo()
	if e.is_empty():
		return {}
	var pt := V3Style.pt(1)
	var vs: Vector2 = hud.vsize()
	var w := minf(vs.x - pt * 16, pt * 380)
	var h := pt * (244.0 if _unread(e) else 190.0)
	var s := Rect2((vs.x - w) * 0.5, vs.y - hud.safe_bottom - pt * 6 - h, w, h)
	var out := {"sheet": s, "close": Rect2(s.end.x - pt * 40, s.position.y + pt * 4, pt * 36, pt * 36)}
	var by := s.end.y - pt * 54
	var half := (w - pt * 32) * 0.5
	if _unread(e):
		out["wave"] = Rect2(s.position.x + pt * 12, s.position.y + pt * 48, w - pt * 24, pt * 78)
		out["track"] = Rect2(s.position.x + pt * 30, s.position.y + pt * 140, w - pt * 60, pt * 36)
		if scan.kaia_here() and int(e["read"]) == 0:
			out["kaia"] = Rect2(s.position.x + pt * 12, by, w - pt * 24, pt * 42)
	else:
		out["guide"] = Rect2(s.end.x - pt * 12 - half, by, half, pt * 42)
		if int(e["read"]) == 1:
			out["self"] = Rect2(s.position.x + pt * 12, by, half, pt * 42)
	return out


func _process(delta: float) -> void:
	delta /= maxf(Engine.time_scale, 0.01)
	_t += delta
	if not ready_():
		return
	_open_t = minf(1.0, _open_t + delta * 7.0)
	if key != "":
		var e := echo()
		if e.is_empty() or not e["sharp"]:
			close()
			hud.toast("It has moved on. Scan again.")
		elif _unread(e) and scan.kaia_key != key:
			if absf(v - target()) < MATCH:
				match_t += delta
				if match_t >= MATCH_S:
					e.erase("again")
					scan.read(key, 2)
					_sliding = false
					_sound("ui_confirm")
					if Input.has_method("vibrate_handheld"):
						Input.vibrate_handheld(25)
			else:
				match_t = maxf(0.0, match_t - delta * 2.0)
	visible = busy() or sky_on()
	if visible:
		queue_redraw()


# ------------------------------------------------------------------ drawing: the choice, the panel, the forecast
func _draw() -> void:
	if not visible or hud.hidden_t > 0.0:
		return
	if _bat == null:
		_bat = hud.BatchScript.new(self)
	if sky_on() and not hud.device.is_open() and not hud.talking():
		_draw_sky(_bat)
	if list_open:
		_draw_list(_bat)
	elif key != "":
		_draw_panel(_bat)
	_bat.flush()


func _way_words() -> String:
	var r := int({"foot": V3World.SCAN_R, "beacon": V3World.BEACON_R, "rover": V3World.ROVER_R, "mast": V3World.MAST_R, "ship": V3World.SHIP_R}[_list_way])
	return "%s · %d m" % [{"foot": "On you", "beacon": "Beacon", "rover": "Rover", "mast": "Mast up", "ship": "Ship"}[_list_way], r]


func _draw_list(c) -> void:
	var pt := V3Style.pt(1)
	var al := _open_t
	V3Style.panel(c, _list, V3Style.a(V3Style.SMOKE, V3Style.GLASS_SHEET * al), V3Style.a(V3Style.HAIRLINE, al), 14)
	for i in ScanKinds.KINDS.size():
		var k: Dictionary = ScanKinds.KINDS[i]
		var r := row_rect(i)
		var on: bool = hot == k["id"]
		if on:
			V3Style.panel(c, r.grow(-pt), V3Style.a(k["col"], 0.94), Color(0, 0, 0, 0), 10)
		elif scan.kind == k["id"] and scan.chosen:
			V3Style.panel(c, r.grow(-pt), V3Style.a(V3Style.GLASS, 0.9), Color(0, 0, 0, 0), 10)
	c.flush()
	V3Style.caps(c, _list.position + Vector2(pt * 14, pt * 20), "Scan for", 12, V3Style.a(V3Style.TEXT, al), HORIZONTAL_ALIGNMENT_LEFT, -1, 650)
	V3Style.text(c, _list.position + Vector2(0, pt * 20), _way_words(), 10, V3Style.a(V3Style.DIM_TEXT, al), HORIZONTAL_ALIGNMENT_RIGHT, _list.size.x - pt * 14)
	for i in ScanKinds.KINDS.size():
		var k: Dictionary = ScanKinds.KINDS[i]
		var r := row_rect(i)
		var on: bool = hot == k["id"]
		V3Style.icon(c, k["icon"], Vector2(r.position.x + pt * 22, r.get_center().y), 18, V3Style.a(V3Style.SMOKE if on else k["col"], al))
		V3Style.caps(c, Vector2(r.position.x + pt * 42, r.get_center().y - pt * 1), k["name"], 12, V3Style.a(V3Style.SMOKE if on else V3Style.TEXT, al), HORIZONTAL_ALIGNMENT_LEFT, -1, 650)
		V3Style.text(c, Vector2(r.position.x + pt * 42, r.get_center().y + pt * 13), k["what"], 10, V3Style.a(V3Style.SMOKE if on else V3Style.DIM_TEXT, al))


func _button(c, r: Rect2, words: String, main_one: bool) -> void:
	V3Style.panel(c, r, V3Style.AMBER if main_one else V3Style.GLASS, Color(0, 0, 0, 0) if main_one else V3Style.HAIRLINE, 10)
	V3Style.caps_fit(c, Vector2(r.position.x + V3Style.pt(8), r.get_center().y + V3Style.pt(4.5)), words, 12, V3Style.SMOKE if main_one else V3Style.TEXT, r.size.x - V3Style.pt(16), 650)


func _draw_panel(c) -> void:
	var e := echo()
	var g := panel()
	if g.is_empty():
		return
	var pt := V3Style.pt(1)
	var s: Rect2 = g["sheet"]
	var k := ScanKinds.of(e["kind"])
	var col: Color = k["col"]
	V3Style.panel(c, s, V3Style.a(V3Style.SMOKE, V3Style.GLASS_SHEET), V3Style.HAIRLINE, 14)
	V3Style.icon(c, e["icon"], s.position + Vector2(pt * 26, pt * 24), 18, col)
	var title := String(e["name"])
	V3Style.caps(c, s.position + Vector2(pt * 46, pt * 22), title, 14, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, s.size.x - pt * 90, 650)
	var d: Vector2 = e["pos"] - main.play.world._here()
	V3Style.text(c, s.position + Vector2(pt * 46, pt * 37), "%s · %s %s" % [k["name"], V3World.dist_word(d.length()), V3World.dir_word(d)], 10, V3Style.DIM_TEXT)
	V3Style.icon(c, "close", (g["close"] as Rect2).get_center(), 12, V3Style.TEXT)
	if _unread(e):
		_draw_wave(c, g, e, col)
		return
	var lines: Array = (e["full"]["lines"] as Array).filter(func(l): return l != "")
	c.draw_multiline_string(V3Style.font(450, 100.0, 0.0), s.position + Vector2(pt * 16, pt * 66), "\n".join(lines), HORIZONTAL_ALIGNMENT_LEFT, s.size.x - pt * 32, int(round(V3Style.pt(V3Style.size_of(14)))), 4, V3Style.TEXT)
	_button(c, g["guide"], "Guide me", true)
	if g.has("self"):
		_button(c, g["self"], "Read it myself", false)


func _draw_wave(c, g: Dictionary, e: Dictionary, col: Color) -> void:
	var pt := V3Style.pt(1)
	var w: Rect2 = g["wave"]
	var tr: Rect2 = g["track"]
	var kaia: bool = scan.kaia_key == key
	V3Style.panel(c, w, Color(0.055, 0.065, 0.075, 0.95), V3Style.a(V3Style.HAIRLINE, 0.8), 6)
	for i in range(1, 8):
		c.draw_line(Vector2(w.position.x + w.size.x * i / 8.0, w.position.y + pt * 4), Vector2(w.position.x + w.size.x * i / 8.0, w.end.y - pt * 4), V3Style.a(V3Style.HAIRLINE, 0.3), pt)
	var f := target()
	var mine := lerpf(v, f, scan.kaia_t / V3Scan.KAIA_S) if kaia else v
	var near := clampf(1.0 - absf(mine - f) / 0.3, 0.0, 1.0)
	_line(c, w, f, V3Style.a(V3Style.TEXT, 0.55), pt * 4.0)
	_line(c, w, mine, V3Style.a(col, 0.7 + 0.3 * near), pt * 2.0)
	# the track, its knob, and the match filling up round it
	var y := tr.get_center().y
	c.draw_line(Vector2(tr.position.x, y), Vector2(tr.end.x, y), V3Style.HAIRLINE, pt * 3.0)
	var kp := Vector2(tr.position.x + tr.size.x * mine, y)
	c.draw_circle(kp, pt * 15, V3Style.SMOKE)
	c.draw_circle(kp, pt * 12, V3Style.a(col, 0.95))
	if match_t > 0.0 and not kaia:
		c.draw_arc(kp, pt * 18, -PI * 0.5, -PI * 0.5 + TAU * clampf(match_t / MATCH_S, 0.0, 1.0), 32, V3Style.TEXT, pt * 3.0)
	c.flush()
	var say: String = "Kaia is reading it" if kaia else "Hold it there" if match_t > 0.0 else "Slide until the two waves lie on each other"
	if g.has("kaia") and not kaia:
		_button(c, g["kaia"], "Let Kaia read it", false)
		V3Style.text(c, Vector2(w.position.x, w.end.y - pt * 6), say, 10, V3Style.a(V3Style.TEXT, 0.8), HORIZONTAL_ALIGNMENT_CENTER, w.size.x)
	else:
		V3Style.text(c, Vector2(w.position.x, tr.end.y + pt * 26), say, 12, V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, w.size.x)


func _line(c, w: Rect2, f: float, col: Color, wd: float) -> void:
	var pts := PackedVector2Array()
	var n := 64
	for i in n + 1:
		var x := float(i) / n
		var y := sin(x * TAU * (1.4 + 5.0 * f) + _t * 2.2) * (0.35 + 0.5 * f) * sin(x * PI)
		pts.append(Vector2(w.position.x + w.size.x * x, w.get_center().y - pt_(4) + y * w.size.y * 0.36))
	c.draw_polyline(pts, col, wd)


func pt_(x: float) -> float:
	return V3Style.pt(x)


# ------------------------------------------------------------------ the forecast
func sky_on() -> bool:
	return scan != null and scan.sky_at >= 0.0 and scan.clock - scan.sky_at < V3Scan.SKY_S


func sky_rect() -> Rect2:
	if not sky_on() or hud.talking() or hud.mining():
		return Rect2()
	var pt := V3Style.pt(1)
	var vs: Vector2 = hud.vsize()
	var wide: bool = vs.x > vs.y
	var w := minf(pt * 250, vs.x - pt * 160)
	if hud.device.is_open() and wide:            # beside the open watch: he asks for the weather there
		var room: float = hud.device.sheet().position.x - pt * 66
		w = minf(w, room - pt * 8)
		return Rect2(pt * 62 + (room - w) * 0.5, hud.safe_top + pt * 34, w, pt * 52) if w > pt * 120 else Rect2()
	return Rect2((vs.x - w) * 0.5, hud.safe_top + pt * (34 if wide else 52), w, pt * 52)


func _draw_sky(c) -> void:
	var r := sky_rect()
	if r.size.x <= 0.0:
		return
	var pt := V3Style.pt(1)
	var age: float = scan.clock - scan.sky_at
	var al := clampf(age * 4.0, 0.0, 1.0) * clampf((V3Scan.SKY_S - age) * 2.0, 0.0, 1.0)
	V3Style.panel(c, r, V3Style.a(V3Style.SMOKE, 0.86 * al), V3Style.a(V3Style.HAIRLINE, al), 10)
	var b := Rect2(r.position + Vector2(pt * 12, pt * 27), Vector2(r.size.x - pt * 24, pt * 7))
	c.draw_rect(b, V3Style.a(ScanKinds.SKY["calm"][1], al))
	for e in scan.sky:
		var x0 := b.position.x + b.size.x * clampf(float(e[0]) / scan.sky_ahead, 0.0, 1.0)
		var x1 := b.position.x + b.size.x * clampf(float(e[1]) / scan.sky_ahead, 0.0, 1.0)
		c.draw_rect(Rect2(x0, b.position.y - pt, maxf(x1 - x0, pt * 3), b.size.y + pt * 2), V3Style.a(ScanKinds.SKY[e[2]][1], al))
	var nx := b.position.x + b.size.x * clampf(age / scan.sky_ahead, 0.0, 1.0)
	c.draw_line(Vector2(nx, b.position.y - pt * 3), Vector2(nx, b.end.y + pt * 3), V3Style.a(V3Style.TEXT, al), pt * 2.0)
	c.flush()
	V3Style.caps_fit(c, r.position + Vector2(pt * 10, pt * 18), scan.sky_words().trim_suffix("."), 12, V3Style.a(V3Style.TEXT, al), r.size.x - pt * 20, 650)
	V3Style.text(c, Vector2(b.position.x, r.end.y - pt * 6), "Now", 10, V3Style.a(V3Style.DIM_TEXT, al))
	V3Style.text(c, Vector2(b.position.x, r.end.y - pt * 6), V3Scan.clock_word(scan.sky_ahead), 10, V3Style.a(V3Style.DIM_TEXT, al), HORIZONTAL_ALIGNMENT_RIGHT, b.size.x)


# ------------------------------------------------------------------ drawing: in the land (on the HUD's canvas)
func draw_live(c) -> void:
	_hits.clear()
	if not ready_():
		return
	_draw_xray(c)                        # also over the open watch: he scans from there and sees the land answer above it
	_draw_wind(c)
	_ups.clear()
	var cam: Camera3D = main.rig.camera
	var room := Rect2(Vector2.ZERO, hud.vsize()).grow(V3Style.pt(60))
	var show: Array = scan.live()
	show.sort_custom(func(a, b): return float(a["r"]) > float(b["r"]))
	for e in show:
		var y: float = main.ground.height_at(e["pos"].x, e["pos"].y)
		var p := Vector3(e["pos"].x, y + (1.5 if e["kind"] == "life" and e["sharp"] else 0.3), e["pos"].y)
		if cam.is_position_behind(p):
			continue
		var sp := cam.unproject_position(p)
		var age: float = scan.clock - float(e["show"])
		var al := clampf(age * 4.0, 0.0, 1.0) * clampf((V3Scan.LIVE_S - age) / 2.0, 0.0, 1.0)
		if e["sharp"]:
			if room.has_point(sp):
				_draw_sharp(c, e, sp, al, age)
		else:
			_draw_rough(c, cam, e, sp, al, room)
	hud._flush(c)


func _draw_rough(c, cam: Camera3D, e: Dictionary, sp: Vector2, al: float, room: Rect2) -> void:
	var col: Color = ScanKinds.of(e["kind"])["col"]
	var pts := PackedVector2Array()
	var n := 32
	var any := room.has_point(sp)
	for i in n + 1:
		var q: Vector2 = e["pos"] + Vector2.from_angle(TAU * i / n + _t * 0.12) * float(e["r"])
		var p := Vector3(q.x, main.ground.height_at(q.x, q.y) + 0.2, q.y)
		if cam.is_position_behind(p):
			return
		pts.append(cam.unproject_position(p))
		any = any or room.has_point(pts[i])
	if not any:
		return
	var w := V3Style.pt(1.8)
	for i in range(0, n, 2):
		c.draw_line(pts[i], pts[i + 1], V3Style.a(V3Style.SMOKE, 0.7 * al), w + V3Style.pt(2.4))
	for i in range(0, n, 2):
		c.draw_line(pts[i], pts[i + 1], V3Style.a(col, 0.95 * al), w)
	if room.has_point(sp):
		c.draw_circle(sp, V3Style.pt(11), V3Style.a(V3Style.SMOKE, 0.6 * al))
		hud._flush(c)
		V3Style.text(c, sp + Vector2(-V3Style.pt(20), V3Style.pt(5)), "?", 14, V3Style.a(col, al), HORIZONTAL_ALIGNMENT_CENTER, V3Style.pt(40), 650)


func _draw_sharp(c, e: Dictionary, sp: Vector2, al: float, age: float) -> void:
	var pt := V3Style.pt(1)
	var col: Color = ScanKinds.of(e["kind"])["col"]
	var read: bool = int(e["read"]) > 0
	var r := pt * (9.0 if read else 13.0)
	_decor(c, e, sp, al * clampf((4.0 - age) / 1.5, 0.0, 1.0), age, col)
	c.draw_circle(sp, r + pt * 2.5, V3Style.a(V3Style.SMOKE, 0.55 * al))
	if read:
		c.draw_circle(sp, r, V3Style.a(col, 0.95 * al))
	else:
		c.draw_circle(sp, r, V3Style.a(V3Style.SMOKE, 0.9 * al))
		c.draw_arc(sp, r, 0, TAU, 32, V3Style.a(col, al), pt * 1.8, true)
	hud._flush(c)
	V3Style.icon(c, e["icon"], sp, 11 if read else 14, V3Style.a(V3Style.SMOKE if read else col, al))
	_hits.append([e["key"], sp])
	var cp: Vector3 = main.captain.global_position
	if age < PLATE_S or main.captain.visible and Vector2(cp.x, cp.z).distance_to(e["pos"]) < 7.0:
		var nm := String(e["name"])
		var w := V3Style.caps_width(nm, 10, 600) + pt * 12
		var pr := Rect2(sp + Vector2(-w * 0.5, r + pt * 5), Vector2(w, pt * 17))
		pr.position.x = clampf(pr.position.x, pt * 4, hud.vsize().x - w - pt * 4)
		if not _ups.any(func(q): return q.intersects(pr)):
			_ups.append(pr)
			V3Style.panel(c, pr, V3Style.a(V3Style.SMOKE, 0.8 * al), Color(0, 0, 0, 0), 6)
			hud._flush(c)
			V3Style.caps(c, Vector2(pr.position.x, pr.end.y - pt * 5), nm, 10, V3Style.a(V3Style.TEXT, al), HORIZONTAL_ALIGNMENT_CENTER, w, 600)


## each kind answers in its own way for a moment
func _decor(c, e: Dictionary, sp: Vector2, al: float, age: float, col: Color) -> void:
	if al <= 0.01:
		return
	var pt := V3Style.pt(1)
	match String(e["kind"]):
		"ore":
			for i in 5:
				var a := TAU * i / 5.0 + age * 0.7
				var k := maxf(0.0, sin(age * 5.0 + i * 1.7)) * pt * 4.0
				var q := sp + Vector2(cos(a), sin(a)) * pt * 25
				c.draw_line(q - Vector2(k, 0), q + Vector2(k, 0), V3Style.a(col, al), pt * 1.5)
				c.draw_line(q - Vector2(0, k), q + Vector2(0, k), V3Style.a(col, al), pt * 1.5)
		"life":
			for i in 2:
				var k := fmod(age * 1.1 + i * 0.25, 1.0)
				c.draw_arc(sp, pt * (13.0 + 20.0 * k), 0, TAU, 32, V3Style.a(col, al * (1.0 - k)), pt * 2.0, true)
		"tech":
			for i in 4:
				var a := TAU * i / 4.0 + 0.6
				var u := Vector2(cos(a), sin(a))
				var side := Vector2(-u.y, u.x) * pt * 4.0
				if sin(age * 14.0 + i * 2.1) > -0.2:
					c.draw_polyline(PackedVector2Array([sp + u * pt * 18, sp + u * pt * 22 + side, sp + u * pt * 25 - side, sp + u * pt * 30]), V3Style.a(col, al), pt * 1.6)


## the nearest sharp echo under a finger
func mark_at(p: Vector2) -> String:
	var best := V3Style.pt(22)
	var out := ""
	for h in _hits:
		if p.distance_to(h[1]) < best:
			best = p.distance_to(h[1])
			out = h[0]
	return out


## the charges round a scan button: four pieces, the one that is filling grows
func draw_charge(c, at: Vector2, r: float, col := Color(0, 0, 0, 0)) -> void:
	if not ready_():
		return
	var pt := V3Style.pt(1)
	if col.a == 0.0:
		col = scan.info()["col"]
	var n := ScanKinds.CHARGES
	for i in n:
		var a0 := -PI * 0.5 + TAU * i / n + 0.09
		var a1 := -PI * 0.5 + TAU * (i + 1) / n - 0.09
		var k := clampf(scan.charge - i, 0.0, 1.0)
		c.draw_arc(at, r, a0, a1, 10, V3Style.a(V3Style.SMOKE, 0.75), pt * 4.0, true)
		if k > 0.02:
			c.draw_arc(at, r, a0, lerpf(a0, a1, k), 10, V3Style.a(col, 1.0 if k >= 1.0 else 0.5), pt * 2.2, true)


# ------------------------------------------------------------------ underground and wind
func _on_scan(d: Dictionary) -> void:
	if d["kind"] == "under":
		_make_xray(d["at"], minf(float(d["r"]), 110.0))
	else:
		_xray_at = minf(_xray_at, scan.clock - XRAY_S + 1.2)      # a new scan for something else: the lines go
	if d.get("heard", false):
		hud.toast("Someone heard that scan.")


## the land's height lines round the scan, worked out once: pairs of points, drawn while the ring runs out
func _make_xray(at: Vector2, r: float) -> void:
	_xray = PackedVector3Array()
	_xray_at = scan.clock
	_xray_r = r
	_xray_c = at
	var n := 30
	var s := r * 2.0 / n
	var h := PackedFloat32Array()
	var lo := INF
	var hi := -INF
	for j in n + 1:
		for i in n + 1:
			var y: float = main.ground.height_at(at.x - r + i * s, at.y - r + j * s)
			h.append(y)
			lo = minf(lo, y)
			hi = maxf(hi, y)
	var step := maxf((hi - lo) / 9.0, 0.12)
	for j in n:
		for i in n:
			var q := [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]
			var z := [h[j * (n + 1) + i], h[j * (n + 1) + i + 1], h[(j + 1) * (n + 1) + i + 1], h[(j + 1) * (n + 1) + i]]
			var l := ceilf((minf(minf(z[0], z[1]), minf(z[2], z[3])) - lo) / step)
			while lo + l * step < maxf(maxf(z[0], z[1]), maxf(z[2], z[3])):
				var y := lo + l * step
				var cut := []
				for k in 4:
					var a: float = z[k]
					var b: float = z[(k + 1) % 4]
					if (a < y) != (b < y):
						var m: Vector2 = (q[k] as Vector2).lerp(q[(k + 1) % 4], (y - a) / (b - a))
						cut.append(Vector3(at.x - r + m.x * s, y, at.y - r + m.y * s))
				if cut.size() >= 2 and Vector2(cut[0].x, cut[0].z).distance_to(at) < r:
					_xray.append(cut[0])
					_xray.append(cut[1])
				l += 1.0


func _draw_xray(c) -> void:
	var age: float = scan.clock - _xray_at
	if age < 0.0 or age > XRAY_S or _xray.is_empty():
		return
	var al := clampf(age * 4.0, 0.0, 1.0) * clampf((XRAY_S - age) / 1.2, 0.0, 1.0)
	c.draw_rect(Rect2(Vector2.ZERO, hud.vsize()), Color(0.05, 0.04, 0.09, 0.5 * al))
	var cam: Camera3D = main.rig.camera
	var reach := _xray_r * clampf(age / 1.4, 0.0, 1.0)
	var col := V3Style.a(ScanKinds.of("under")["col"], 0.6 * al)
	var w := maxf(1.0, V3Style.pt(1.2))
	for i in range(0, _xray.size(), 2):
		var p := _xray[i]
		if Vector2(p.x, p.z).distance_to(_xray_c) < reach and not cam.is_position_behind(p):
			c.draw_line(cam.unproject_position(p), cam.unproject_position(_xray[i + 1]), col, w)


func _draw_wind(c) -> void:
	if not sky_on():
		return
	var age: float = scan.clock - scan.sky_at
	var al := 0.5 * clampf(age * 2.0, 0.0, 1.0) * clampf((6.0 - age) / 1.5, 0.0, 1.0)
	if al <= 0.01:
		return
	# it blows the way the storms come: down the valley, world +z
	var cam: Camera3D = main.rig.camera
	var o: Vector3 = main.rig.target.global_position if main.rig.target != null else main.captain.global_position
	var dir := (cam.unproject_position(o + Vector3(0, 0, 4)) - cam.unproject_position(o)).normalized()
	var vs: Vector2 = hud.vsize()
	var span := vs.length()
	var side := Vector2(-dir.y, dir.x)
	var col: Color = ScanKinds.of("weather")["col"]
	for i in 16:
		var h := float(absi(hash(i * 77 + 5)) % 1000) / 1000.0
		var k := fmod(h + age * (0.22 + 0.16 * h), 1.0)
		var p := vs * 0.5 + dir * (k - 0.5) * span + side * ((i + 0.5) / 16.0 - 0.5) * span
		var l := V3Style.pt(26 + 40 * h)
		var pts := PackedVector2Array()
		for q in 7:
			pts.append(p + dir * l * q / 6.0 + side * sin(q * 0.9 + age * 3.0 + i) * V3Style.pt(2.5))
		c.draw_polyline(pts, V3Style.a(V3Style.SMOKE, al * 0.35), V3Style.pt(3.0))
		c.draw_polyline(pts, V3Style.a(col, al), V3Style.pt(1.4))
