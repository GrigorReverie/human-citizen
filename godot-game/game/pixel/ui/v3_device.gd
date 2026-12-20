extends Control
## Version 3 wrist device (the mobiGlas, neutral brand; Grigor 12-15: a half sheet, bottom when upright, right half
## sideways). Four screens, one tap each, no inner menus: MAP (the valley from its own height picture, 10 m / 50 m
## height lines, only land he has seen, places found by visiting or SCAN, tap = waypoint), CREW, CARGO, YOU (vitals +
## test switches). The amber SCAN in the tab bar pings the land round him. Tap outside closes (project rule).
## Touches arrive from V3Hud (it reads every finger first); this node only draws and answers.

var hud: Node
var main: Node
var open_t := 0.0
var _open := false
var tab := "map"
var _news := false
var _front: Control
var _map: ColorRect
var _mat: ShaderMaterial

# the map
var centre := Vector2.ZERO          # world x, z at the middle of the map
var span := 900.0                   # metres across the map
var follow := true
var waypoint = null                 # Vector2 or null
var waypoint_name := ""
var _seen: Image
var _seen_tex: ImageTexture
var _seen_dirty := false
var _seen_t := 0.0
const SEEN_CELL := 16.0
var places := [
	{"id": "pad", "name": "Sennet pad", "at": ValleyMap.PAD, "icon": "pad", "known": true},
	{"id": "halden", "name": "Halden Flats", "at": Vector2(108, -30), "icon": "town", "known": true},
	{"id": "pool", "name": "Seep pool", "at": ValleyMap.POOL, "icon": "water", "known": false},
	{"id": "cave", "name": "Cave mouth", "at": ValleyMap.CAVE, "icon": "cave", "known": false},
	{"id": "mesa", "name": "The mesa", "at": ValleyMap.MESA, "icon": "danger", "known": false},
	{"id": "wreck", "name": "Crashed hauler", "at": ValleyMap.WRECK, "icon": "wreck", "known": false},
	{"id": "clearing", "name": "Forest clearing", "at": ValleyMap.CLEARING, "icon": "tree", "known": false},
]
var _scan_t := -10.0
var _scan_at := Vector2.ZERO
var _pinch := {}
var _drag := {}
var _tap_ok := {}
var show_readout := true
var _rows: Array = []               # [Rect2, id] tappable rows on list screens


func setup() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_map = ColorRect.new()
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://pixel/ui/v3_map.gdshader")
	_mat.set_shader_parameter("h_tex", load("res://pixel/valley/valley_h.png"))
	_mat.set_shader_parameter("k_tex", load("res://pixel/valley/valley_k.png"))
	_mat.set_shader_parameter("land", Vector4(ValleyMap.X0, ValleyMap.Z0, ValleyMap.W, ValleyMap.D))
	_mat.set_shader_parameter("hrange", Vector2(ValleyMap.H0, ValleyMap.H1))
	_map.material = _mat
	add_child(_map)
	_front = Control.new()
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.set_anchors_preset(Control.PRESET_FULL_RECT)
	_front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_front.draw.connect(_draw_front)
	add_child(_front)
	_seen = Image.create(int(ValleyMap.W / SEEN_CELL), int(ValleyMap.D / SEEN_CELL), false, Image.FORMAT_L8)
	_seen.fill(Color(0, 0, 0))
	_reveal(ValleyMap.PAD, 150.0)
	_reveal(Vector2(108, -30), 120.0)
	_seen_tex = ImageTexture.create_from_image(_seen)
	_mat.set_shader_parameter("seen_tex", _seen_tex)
	visible = false


func is_open() -> bool:
	return _open


func toggle() -> void:
	if _open:
		close()
	else:
		open()


func open(which := "") -> void:
	if which != "":
		tab = which
	_open = true
	_news = false
	visible = true
	follow = true
	if hud:
		hud.close_ring()


func close() -> void:
	_open = false


func has_news() -> bool:
	return _news


## the sheet's rectangle: bottom half upright, right half sideways
func sheet() -> Rect2:
	var vs: Vector2 = get_viewport_rect().size
	var m := V3Style.pt(8)
	var k := ease(open_t, -2.2)
	if vs.x > vs.y * 1.1:
		var w := vs.x * 0.5
		return Rect2(Vector2(vs.x - (w + m) * k, m + hud.safe_top), Vector2(w, vs.y - m * 2 - hud.safe_top))
	var h := vs.y * 0.54
	return Rect2(Vector2(m, vs.y - (h + hud.safe_bottom) * k), Vector2(vs.x - m * 2, h))


func contains(p: Vector2) -> bool:
	return sheet().has_point(p)


func _header() -> Rect2:
	var s := sheet()
	return Rect2(s.position, Vector2(s.size.x, V3Style.pt(42)))


func _tabbar() -> Rect2:
	var s := sheet()
	var h := V3Style.pt(54)
	return Rect2(Vector2(s.position.x, s.end.y - h), Vector2(s.size.x, h))


func _body() -> Rect2:
	var s := sheet()
	var top := _header().end.y
	return Rect2(Vector2(s.position.x + V3Style.pt(8), top), Vector2(s.size.x - V3Style.pt(16), _tabbar().position.y - top - V3Style.pt(4)))


func _tabs() -> Array:
	# [id, icon, label, rect]; the amber SCAN sits at the right end (as on Grigor's sheet)
	var tb := _tabbar()
	var scan_w := V3Style.pt(92)
	var n := 4
	var w := (tb.size.x - scan_w - V3Style.pt(20)) / n
	var out := []
	var ids := [["map", "map", "Map"], ["crew", "crew", "Crew"], ["cargo", "cargo", "Cargo"], ["you", "you", "You"]]
	for i in n:
		out.append([ids[i][0], ids[i][1], ids[i][2], Rect2(Vector2(tb.position.x + V3Style.pt(8) + w * i, tb.position.y + V3Style.pt(4)), Vector2(w, tb.size.y - V3Style.pt(12)))])
	out.append(["scan", "scan", "Scan", Rect2(Vector2(tb.end.x - scan_w - V3Style.pt(10), tb.position.y + V3Style.pt(8)), Vector2(scan_w, tb.size.y - V3Style.pt(18)))])
	return out


func _map_rect() -> Rect2:
	return _body().grow_individual(0, -V3Style.pt(2), 0, -V3Style.pt(2))


# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	open_t = move_toward(open_t, 1.0 if _open else 0.0, delta * 5.5)
	visible = open_t > 0.0
	_seen_t -= delta
	if _seen_t <= 0.0 and main:
		_seen_t = 0.5
		var p := _you()
		var r := 110.0
		if main.flight.phase == "air":
			r = 180.0 + main.flight.alt * 1.6
		_reveal(p, r)
		for pl in places:
			if not pl["known"] and p.distance_to(pl["at"]) < r * 0.9:
				_find(pl)
		if _seen_dirty:
			_seen_dirty = false
			_seen_tex.update(_seen)
	if waypoint != null and _you().distance_to(waypoint) < 25.0 and main.flight.phase == "ground":
		hud.toast("Arrived: " + (waypoint_name if waypoint_name != "" else "waypoint"))
		waypoint = null
		waypoint_name = ""
	if not visible:
		_map.visible = false
		return
	if follow:
		centre = _you()
	var on_map := tab == "map"
	_map.visible = on_map
	if on_map:
		var mr := _map_rect()
		_map.position = mr.position
		_map.size = mr.size
		var aspect := mr.size.y / maxf(mr.size.x, 1.0)
		var v := Vector4(centre.x - span * 0.5, centre.y - span * aspect * 0.5, span, span * aspect)
		_mat.set_shader_parameter("view", v)
		_mat.set_shader_parameter("size_px", mr.size)
		var px := maxf(1.0, round(V3Style.pt(1.5) * V3Style.phys)) / maxf(V3Style.phys, 0.001)
		_mat.set_shader_parameter("px", px)
		_mat.set_shader_parameter("m_per_px", span / maxf(mr.size.x, 1.0))
	_front.queue_redraw()
	queue_redraw()


func _you() -> Vector2:
	if main == null:
		return Vector2.ZERO
	var n: Node3D = main.rig.target if main.rig and main.rig.target else main.captain
	return Vector2(n.global_position.x, n.global_position.z)


func _reveal(p: Vector2, r: float) -> void:
	var cx := (p.x - ValleyMap.X0) / SEEN_CELL
	var cz := (p.y - ValleyMap.Z0) / SEEN_CELL
	var rr := r / SEEN_CELL
	for j in range(int(cz - rr - 1), int(cz + rr + 2)):
		for i in range(int(cx - rr - 1), int(cx + rr + 2)):
			if i < 0 or j < 0 or i >= _seen.get_width() or j >= _seen.get_height():
				continue
			var d := Vector2(i + 0.5 - cx, j + 0.5 - cz).length()
			var v := clampf((rr - d) / 1.5, 0.0, 1.0)
			if v > _seen.get_pixel(i, j).r + 0.01:
				_seen.set_pixel(i, j, Color(v, v, v))
				_seen_dirty = true


func _find(pl: Dictionary) -> void:
	pl["known"] = true
	_news = true
	hud.toast("Found: " + pl["name"])


func scan() -> void:
	if hud._t - _scan_t < 5.0:
		return
	_scan_t = hud._t
	var p := _you()
	_scan_at = p
	var r := 650.0
	_reveal(p, 260.0)
	var found := []
	for pl in places:
		if not pl["known"] and p.distance_to(pl["at"]) < r:
			pl["known"] = true
			found.append("%s, %d m %s" % [pl["name"], int(p.distance_to(pl["at"])), _dir_word(pl["at"] - p)])
	if found.is_empty():
		hud.toast("Scan: nothing new within 650 m")
	else:
		hud.toast("Scan: " + "; ".join(found), 4.5)
	_seen_tex.update(_seen)


static func _dir_word(d: Vector2) -> String:
	var a := fposmod(rad_to_deg(atan2(d.x, -d.y)), 360.0)          # 0 = north (-z), 90 = east
	return ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][int(round(a / 45.0)) % 8]


func waypoint_line() -> String:
	if waypoint == null:
		return ""
	var d := _you().distance_to(waypoint)
	var s := ("%.1f km" % (d / 1000.0)) if d >= 1000.0 else ("%d m" % int(d))
	return s + " " + _dir_word(waypoint - _you())


# ------------------------------------------------------------------ touches (from V3Hud)
func touch_down(i: int, p: Vector2) -> void:
	_tap_ok[i] = p
	if tab == "map" and _map_rect().has_point(p):
		_drag[i] = p
		if _drag.size() == 2:
			var ks := _drag.keys()
			_pinch = {"d": (_drag[ks[0]] as Vector2).distance_to(_drag[ks[1]]), "span": span}


func touch_move(i: int, p: Vector2) -> void:
	if _tap_ok.has(i) and p.distance_to(_tap_ok[i]) > V3Style.pt(10):
		_tap_ok.erase(i)
	if not _drag.has(i):
		return
	var mr := _map_rect()
	if _drag.size() >= 2 and not _pinch.is_empty():
		_drag[i] = p
		var ks := _drag.keys()
		var d := (_drag[ks[0]] as Vector2).distance_to(_drag[ks[1]])
		span = clampf(_pinch["span"] * _pinch["d"] / maxf(d, 1.0), 150.0, 3200.0)
		return
	var last: Vector2 = _drag[i]
	if p.distance_to(_tap_ok.get(i, p)) > V3Style.pt(10) or not _tap_ok.has(i):
		follow = false
		centre -= (p - last) * span / maxf(mr.size.x, 1.0)
	_drag[i] = p


func touch_up(i: int, p: Vector2) -> void:
	var tap := _tap_ok.has(i)
	_tap_ok.erase(i)
	_drag.erase(i)
	if _drag.size() < 2:
		_pinch = {}
	if not tap:
		return
	if _header_close().grow(V3Style.pt(6)).has_point(p):
		close()
		return
	for t in _tabs():
		if (t[3] as Rect2).has_point(p):
			if t[0] == "scan":
				scan()
			else:
				tab = t[0]
			return
	if tab == "map":
		for b in _map_buttons():
			if (b[1] as Rect2).grow(V3Style.pt(4)).has_point(p):
				match String(b[0]):
					"plus":
						span = clampf(span / 1.6, 150.0, 3200.0)
					"minus":
						span = clampf(span * 1.6, 150.0, 3200.0)
					"centre":
						follow = true
					"clear":
						waypoint = null
						waypoint_name = ""
				return
		if _map_rect().has_point(p):
			_map_tap(p)
		return
	for r in _rows:
		if (r[0] as Rect2).has_point(p):
			_row(String(r[1]))
			return


func wheel(p: Vector2, dir: float) -> bool:
	if tab == "map" and _map_rect().has_point(p):
		span = clampf(span / (1.2 if dir > 0.0 else 1.0 / 1.2), 150.0, 3200.0)
		return true
	return false


func _w2m(w: Vector2) -> Vector2:
	var mr := _map_rect()
	var s := mr.size.x / span
	return mr.get_center() + (w - centre) * s


func _m2w(m: Vector2) -> Vector2:
	var mr := _map_rect()
	return centre + (m - mr.get_center()) * span / mr.size.x


func _map_tap(p: Vector2) -> void:
	# a known place near the tap takes the waypoint; otherwise the spot itself
	for pl in places:
		if pl["known"] and _w2m(pl["at"]).distance_to(p) < V3Style.pt(20):
			waypoint = pl["at"]
			waypoint_name = pl["name"]
			hud.toast("Waypoint: %s, %s" % [pl["name"], waypoint_line()])
			return
	if waypoint != null and _w2m(waypoint).distance_to(p) < V3Style.pt(16):
		waypoint = null
		waypoint_name = ""
		return
	waypoint = _m2w(p)
	waypoint_name = ""
	hud.toast("Waypoint set, " + waypoint_line())


func _map_buttons() -> Array:
	var mr := _map_rect()
	var s := V3Style.pt(34)
	var x := mr.end.x - s - V3Style.pt(8)
	var out := [["plus", Rect2(Vector2(x, mr.position.y + V3Style.pt(46)), Vector2(s, s))],
		["minus", Rect2(Vector2(x, mr.position.y + V3Style.pt(46) + s + V3Style.pt(6)), Vector2(s, s))],
		["centre", Rect2(Vector2(x, mr.position.y + V3Style.pt(46) + (s + V3Style.pt(6)) * 2), Vector2(s, s))]]
	if waypoint != null:
		out.append(["clear", Rect2(Vector2(x, mr.position.y + V3Style.pt(46) + (s + V3Style.pt(6)) * 3), Vector2(s, s))])
	return out


func _header_close() -> Rect2:
	var h := _header()
	var s := V3Style.pt(30)
	return Rect2(Vector2(h.end.x - s - V3Style.pt(8), h.position.y + (h.size.y - s) * 0.5), Vector2(s, s))


func _row(id: String) -> void:
	if main.has_method("ui_device_press"):
		main.ui_device_press(id)


# ------------------------------------------------------------------ drawing
func _draw() -> void:
	if open_t <= 0.0:
		return
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.02, 0.02, 0.03, 0.30 * open_t))
	var s := sheet()
	draw_style_box(V3Style.box(Color(0, 0, 0, 0.35), Color(0, 0, 0, 0), 14), s.grow(V3Style.pt(3)))
	draw_style_box(V3Style.box(V3Style.a(V3Style.SMOKE, 0.97), V3Style.a(V3Style.HAIRLINE, 1.0), 14), s)


func _draw_front() -> void:
	if open_t <= 0.0:
		return
	var c := _front
	var s := sheet()
	_rows.clear()
	# header: device mark, place, clock, close
	var h := _header()
	V3Style.icon(c, "device", Vector2(h.position.x + V3Style.pt(22), h.get_center().y), 15, V3Style.TEXT)
	c.draw_line(Vector2(h.position.x + V3Style.pt(38), h.position.y + V3Style.pt(12)), Vector2(h.position.x + V3Style.pt(38), h.end.y - V3Style.pt(12)), V3Style.HAIRLINE, maxf(1.0, V3Style.pt(1)))
	var title: String = main.place_name() if main.has_method("place_name") else "Sennet Wash"
	V3Style.caps(c, Vector2(h.position.x + V3Style.pt(48), h.get_center().y + V3Style.pt(5)), title, 13, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
	var hr: float = main.hour
	var clock := "%02d:%02d" % [int(hr), int(fmod(hr, 1.0) * 60.0)]
	var pl = main.get("play")
	if pl != null and pl.has_method("clock_text"):
		clock = String(pl.clock_text())
	var cx := _header_close().position.x - V3Style.pt(12)
	var cw := V3Style.text_size(clock, 12, 500).x
	V3Style.text(c, Vector2(cx - cw, h.get_center().y + V3Style.pt(5)), clock, 12, V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
	var cr := _header_close()
	c.draw_style_box(V3Style.box(V3Style.a(V3Style.GLASS, 0.7), V3Style.a(V3Style.HAIRLINE, 0.9), 6), cr)
	V3Style.icon(c, "close", cr.get_center(), 12, V3Style.TEXT)
	c.draw_line(Vector2(s.position.x, h.end.y), Vector2(s.end.x, h.end.y), V3Style.a(V3Style.HAIRLINE, 0.7), maxf(1.0, V3Style.pt(1)))
	match tab:
		"map":
			_draw_map(c)
		"crew":
			_draw_crew(c)
		"cargo":
			_draw_cargo(c)
		"you":
			_draw_you(c)
	# tab bar
	var tb := _tabbar()
	c.draw_line(Vector2(s.position.x, tb.position.y), Vector2(s.end.x, tb.position.y), V3Style.a(V3Style.HAIRLINE, 0.7), maxf(1.0, V3Style.pt(1)))
	for t in _tabs():
		var r: Rect2 = t[3]
		if t[0] == "scan":
			var cool: bool = hud._t - _scan_t < 5.0
			c.draw_style_box(V3Style.box(V3Style.a(V3Style.AMBER_DOWN if cool else V3Style.AMBER, 1.0), Color(0, 0, 0, 0), 6), r)
			var lw := V3Style.caps_width("SCAN", 11, 600)
			var x0 := r.get_center().x - (lw + V3Style.pt(18)) * 0.5
			_diamond(c, Vector2(x0 + V3Style.pt(5), r.get_center().y), V3Style.pt(5), V3Style.SMOKE)
			V3Style.caps(c, Vector2(x0 + V3Style.pt(16), r.get_center().y + V3Style.pt(4.5)), "SCAN", 11, V3Style.SMOKE, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
			continue
		var on: bool = tab == t[0]
		V3Style.icon(c, t[1], r.get_center() - Vector2(0, V3Style.pt(6)), 17, V3Style.AMBER if on else V3Style.TEXT)
		V3Style.caps(c, Vector2(r.position.x, r.get_center().y + V3Style.pt(13)), t[2], 7, V3Style.AMBER if on else V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 600)
		if on:
			c.draw_rect(Rect2(Vector2(r.get_center().x - V3Style.pt(14), r.end.y + V3Style.pt(1)), Vector2(V3Style.pt(28), maxf(1.0, V3Style.pt(2)))), V3Style.AMBER)


func _diamond(c: CanvasItem, p: Vector2, r: float, col: Color, filled := true) -> void:
	var pts := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
	if filled:
		c.draw_colored_polygon(pts, col)
	else:
		pts.append(pts[0])
		c.draw_polyline(pts, col, maxf(1.0, V3Style.pt(1.6)))


func _draw_map(c: Control) -> void:
	var mr := _map_rect()
	c.draw_style_box(V3Style.box(Color(0, 0, 0, 0), V3Style.a(V3Style.HAIRLINE, 0.8), 4), mr)
	# the scan ring growing out from where he pinged
	var st: float = hud._t - _scan_t
	if st < 1.6:
		var rr := (st / 1.6) * 650.0 * mr.size.x / span
		c.draw_arc(_w2m(_scan_at), rr, 0, TAU, 64, V3Style.a(V3Style.TEAL, 1.0 - st / 1.6), maxf(1.0, V3Style.pt(1.5)), true)
	# places he knows: icon, name to its right (skipped where it would sit on another name or on him)
	var taken: Array[Rect2] = [Rect2(_w2m(_you()) - Vector2.ONE * V3Style.pt(10), Vector2.ONE * V3Style.pt(20))]
	for pl in places:
		if not pl["known"]:
			continue
		var mp := _w2m(pl["at"])
		if not mr.grow(-V3Style.pt(6)).has_point(mp):
			continue
		c.draw_circle(mp, V3Style.pt(11), V3Style.a(V3Style.SMOKE, 0.8))
		c.draw_arc(mp, V3Style.pt(11), 0, TAU, 24, V3Style.a(V3Style.HAIRLINE, 0.9), maxf(1.0, V3Style.pt(1)), true)
		V3Style.icon(c, pl["icon"], mp, 13, V3Style.TEXT)
		if span < 2200.0:
			var nm: String = pl["name"]
			var lw := V3Style.caps_width(nm, 7.5, 600)
			var lr := Rect2(mp + Vector2(V3Style.pt(14), -V3Style.pt(7)), Vector2(lw + V3Style.pt(8), V3Style.pt(14)))
			if lr.end.x > mr.end.x - V3Style.pt(48):
				lr.position.x = mp.x - V3Style.pt(14) - lr.size.x
			var clash := false
			for q in taken:
				if q.intersects(lr):
					clash = true
			if clash:
				lr.position.y += V3Style.pt(16)
				clash = false
				for q in taken:
					if q.intersects(lr):
						clash = true
			if not clash:
				taken.append(lr)
				c.draw_style_box(V3Style.box(V3Style.a(V3Style.SMOKE, 0.72), Color(0, 0, 0, 0), 3), lr)
				V3Style.caps(c, lr.position + Vector2(V3Style.pt(4), V3Style.pt(10.5)), nm, 7.5, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
	# the rover and the parked ship
	if main.rover and is_instance_valid(main.rover):
		var rp := _w2m(Vector2(main.rover.global_position.x, main.rover.global_position.z))
		if mr.has_point(rp):
			V3Style.icon(c, "rover", rp, 13, V3Style.TEAL)
	if main._parked:
		var sp := _w2m(Vector2(main._ship_at.x, main._ship_at.z))
		if mr.has_point(sp) and sp.distance_to(_w2m(ValleyMap.PAD)) > V3Style.pt(6) or main._ship_at.length() > 5.0:
			if mr.has_point(sp):
				V3Style.icon(c, "ship", sp, 14, V3Style.TEAL)
	# waypoint + dotted route (on the map only: the live view stays clean)
	var you := _w2m(_you())
	if waypoint != null:
		var wp := _w2m(waypoint)
		var d := wp - you
		var n := int(d.length() / V3Style.pt(7))
		for k in range(1, n):
			var q := you + d * (float(k) / n)
			if mr.has_point(q):
				c.draw_rect(Rect2(q - Vector2.ONE * V3Style.pt(1.2), Vector2.ONE * V3Style.pt(2.4)), V3Style.AMBER)
		if mr.has_point(wp):
			_diamond(c, wp, V3Style.pt(8), V3Style.AMBER, false)
			c.draw_circle(wp, V3Style.pt(1.8), V3Style.AMBER)
	# you: an amber arrow along your facing (the ship's nose in flight)
	var f: Vector2 = main.captain.facing if main.flight.phase == "ground" else Vector2(cos(main.core.h), -sin(main.core.h)) if main.core else Vector2(0, -1)
	if f.length() < 0.01:
		f = Vector2(0, 1)
	f = f.normalized()
	var side := Vector2(-f.y, f.x)
	var L := V3Style.pt(9)
	var tri := PackedVector2Array([you + f * L, you - f * L * 0.6 + side * L * 0.7, you - f * L * 0.25, you - f * L * 0.6 - side * L * 0.7])
	c.draw_colored_polygon(tri, V3Style.AMBER)
	var tri2 := tri.duplicate()
	tri2.append(tri[0])
	c.draw_polyline(tri2, V3Style.SMOKE, maxf(1.0, V3Style.pt(1)))
	# compass + scale bar (as on the sheet)
	var cp := Vector2(mr.end.x - V3Style.pt(24), mr.position.y + V3Style.pt(22))
	V3Style.caps(c, cp + Vector2(-V3Style.pt(10), -V3Style.pt(6)), "N", 8, V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, V3Style.pt(20), 600)
	c.draw_line(cp + Vector2(0, -V3Style.pt(3)), cp + Vector2(0, V3Style.pt(12)), V3Style.TEXT, maxf(1.0, V3Style.pt(1)))
	c.draw_line(cp + Vector2(-V3Style.pt(7), V3Style.pt(5)), cp + Vector2(V3Style.pt(7), V3Style.pt(5)), V3Style.TEXT, maxf(1.0, V3Style.pt(1)))
	var m_per := span / mr.size.x
	var want := V3Style.pt(70) * m_per
	var nice := 50.0
	for v in [50.0, 100.0, 200.0, 250.0, 500.0, 1000.0, 2000.0]:
		if v <= want:
			nice = v
	var bw := nice / m_per
	var by := mr.end.y - V3Style.pt(14)
	var bx := mr.end.x - V3Style.pt(14) - bw
	c.draw_line(Vector2(bx, by), Vector2(bx + bw, by), V3Style.TEXT, maxf(1.0, V3Style.pt(1.4)))
	c.draw_line(Vector2(bx, by - V3Style.pt(4)), Vector2(bx, by + V3Style.pt(1)), V3Style.TEXT, maxf(1.0, V3Style.pt(1.4)))
	c.draw_line(Vector2(bx + bw, by - V3Style.pt(4)), Vector2(bx + bw, by + V3Style.pt(1)), V3Style.TEXT, maxf(1.0, V3Style.pt(1.4)))
	var lbl := ("%.1f km" % (nice / 1000.0)) if nice >= 1000.0 else ("%d m" % int(nice))
	V3Style.text(c, Vector2(bx, by - V3Style.pt(6)), lbl, 10, V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, bw, 500)
	# map buttons
	for b in _map_buttons():
		var r: Rect2 = b[1]
		c.draw_style_box(V3Style.box(V3Style.a(V3Style.SMOKE, 0.88), V3Style.a(V3Style.HAIRLINE, 0.95), 6), r)
		var ic: String = {"plus": "plus", "minus": "minus", "centre": "centre", "clear": "close"}[b[0]]
		V3Style.icon(c, ic, r.get_center(), 13, V3Style.AMBER if (b[0] == "centre" and follow) else V3Style.TEXT)
	# top-left chip: what the waypoint is
	if waypoint != null:
		var t := (waypoint_name + "  " if waypoint_name != "" else "") + waypoint_line()
		var tw := V3Style.caps_width(t, 8.5, 600) + V3Style.pt(30)
		var r2 := Rect2(mr.position + Vector2(V3Style.pt(8), V3Style.pt(8)), Vector2(tw, V3Style.pt(24)))
		c.draw_style_box(V3Style.box(V3Style.a(V3Style.SMOKE, 0.9), V3Style.a(V3Style.AMBER, 0.9), 5), r2)
		_diamond(c, r2.position + Vector2(V3Style.pt(12), r2.size.y * 0.5), V3Style.pt(4.5), V3Style.AMBER)
		V3Style.caps(c, r2.position + Vector2(V3Style.pt(22), r2.size.y * 0.5 + V3Style.pt(3.5)), t, 8.5, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
	else:
		V3Style.caps(c, mr.position + Vector2(V3Style.pt(10), V3Style.pt(18)), "Tap the map to set a waypoint", 7.5, V3Style.a(V3Style.TEXT, 0.7))


## a list row as on the sheet: icon, caps label, value, chevron
func _list_row(c: Control, r: Rect2, icon: String, label: String, value: String, id := "", tint := V3Style.TEXT, sub := "") -> void:
	c.draw_style_box(V3Style.box(V3Style.a(V3Style.GLASS, 0.32), V3Style.a(V3Style.HAIRLINE, 0.7), 5), r)
	V3Style.icon(c, icon, Vector2(r.position.x + V3Style.pt(20), r.get_center().y), 15, tint)
	var ty := r.get_center().y + (V3Style.pt(4) if sub == "" else V3Style.pt(-1))
	V3Style.caps(c, Vector2(r.position.x + V3Style.pt(40), ty), label, 10, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
	if sub != "":
		V3Style.caps(c, Vector2(r.position.x + V3Style.pt(40), ty + V3Style.pt(12)), sub, 7, V3Style.DIM_TEXT)
	var vx := r.end.x - V3Style.pt(26 if id != "" else 12)
	var vw := V3Style.text_size(value, 12, 500).x
	V3Style.text(c, Vector2(vx - vw, r.get_center().y + V3Style.pt(4.5)), value, 12, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
	if id != "":
		var ch := Vector2(r.end.x - V3Style.pt(14), r.get_center().y)
		c.draw_polyline(PackedVector2Array([ch + Vector2(-V3Style.pt(3), -V3Style.pt(5)), ch + Vector2(V3Style.pt(2), 0), ch + Vector2(-V3Style.pt(3), V3Style.pt(5))]), V3Style.TEXT, maxf(1.0, V3Style.pt(1.3)))
		_rows.append([r, id])


func _section(c: Control, y: float, title: String) -> float:
	var b := _body()
	V3Style.caps(c, Vector2(b.position.x + V3Style.pt(2), y + V3Style.pt(14)), title, 8.5, V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
	return y + V3Style.pt(22)


func _draw_crew(c: Control) -> void:
	var b := _body()
	var y := _section(c, b.position.y + V3Style.pt(4), "Crew")
	var crew: Array = main.ui_crew() if main.has_method("ui_crew") else []
	if crew.is_empty():
		V3Style.text(c, Vector2(b.position.x, y + V3Style.pt(14)), "No crew with you.", 11, V3Style.DIM_TEXT)
	for m in crew:
		var r := Rect2(Vector2(b.position.x, y), Vector2(b.size.x, V3Style.pt(44)))
		_list_row(c, r, m.get("icon", "you"), m["name"], m.get("value", ""), m.get("id", ""), V3Style.TEAL, m.get("sub", ""))
		y += V3Style.pt(50)
		if y > b.end.y - V3Style.pt(44):
			break
	V3Style.caps(c, Vector2(b.position.x + V3Style.pt(2), minf(y + V3Style.pt(12), b.end.y - V3Style.pt(4))), "Tap someone to radio them", 7.5, V3Style.a(V3Style.TEXT, 0.6))


func _draw_cargo(c: Control) -> void:
	var b := _body()
	var y := _section(c, b.position.y + V3Style.pt(4), "Carried")
	var items: Array = main.ui_cargo() if main.has_method("ui_cargo") else []
	for it in items:
		if it.get("section", "") != "":
			y = _section(c, y, it["section"])
			continue
		var r := Rect2(Vector2(b.position.x, y), Vector2(b.size.x, V3Style.pt(36)))
		_list_row(c, r, it.get("icon", "cargo"), it["label"], it.get("value", ""), it.get("id", ""))
		y += V3Style.pt(41)
		if y > b.end.y - V3Style.pt(36):
			break


func _bar(c: Control, r: Rect2, icon: String, label: String, v: float, col: Color) -> void:
	c.draw_style_box(V3Style.box(V3Style.a(V3Style.GLASS, 0.32), V3Style.a(V3Style.HAIRLINE, 0.7), 5), r)
	var ib := Rect2(r.position + Vector2(V3Style.pt(6), V3Style.pt(6)), Vector2(r.size.y - V3Style.pt(12), r.size.y - V3Style.pt(12)))
	c.draw_style_box(V3Style.box(Color(0, 0, 0, 0), V3Style.a(col, 0.9), 4), ib)
	V3Style.icon(c, icon, ib.get_center(), 13, col)
	V3Style.caps(c, Vector2(ib.end.x + V3Style.pt(10), r.get_center().y + V3Style.pt(4)), label, 9.5, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
	# pixel segments (as on the sheet)
	var n := 12
	var x0 := r.position.x + r.size.x * 0.46
	var w := (r.end.x - V3Style.pt(10) - x0) / n
	var lit := int(round(clampf(v, 0.0, 1.0) * n))
	for k in n:
		var sr := Rect2(Vector2(x0 + w * k, r.get_center().y - V3Style.pt(5)), Vector2(w - maxf(1.0, V3Style.pt(1.5)), V3Style.pt(10)))
		c.draw_rect(sr, col if k < lit else V3Style.a(V3Style.HAIRLINE, 0.6))


func _draw_you(c: Control) -> void:
	var b := _body()
	var y := _section(c, b.position.y + V3Style.pt(4), "Vitals")
	var v: Dictionary = main.ui_vitals() if main.has_method("ui_vitals") else {"health": 1.0, "oxygen": 1.0}
	_bar(c, Rect2(Vector2(b.position.x, y), Vector2(b.size.x, V3Style.pt(34))), "health", "Health", v.get("health", 1.0), V3Style.DANGER)
	y += V3Style.pt(40)
	_bar(c, Rect2(Vector2(b.position.x, y), Vector2(b.size.x, V3Style.pt(34))), "oxygen", "Oxygen", v.get("oxygen", 1.0), V3Style.TEAL)
	y += V3Style.pt(44)
	y = _section(c, y, "Settings and test")
	var rows: Array = main.ui_test_rows() if main.has_method("ui_test_rows") else []
	for it in rows:
		var r := Rect2(Vector2(b.position.x, y), Vector2(b.size.x, V3Style.pt(36)))
		if y + r.size.y > b.end.y:
			break
		_list_row(c, r, it.get("icon", "more"), it["label"], it.get("value", ""), it.get("id", ""))
		y += V3Style.pt(41)
