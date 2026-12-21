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
var kit_focus := ""                  # the store shown above the pack on KIT ("" = the nearest)
var _sel := {}                       # KIT: the item picked {store, id}
var _scroll := {}                    # list screens: tab -> scroll offset (game px)
var _content := {}                   # list screens: tab -> content height last drawn
var _clip := Rect2()                 # KIT's two fields: while one is drawn, the body is that field (and _skey its scroll)
var _skey := ""
var _fields := {}                    # "kit_top" / "kit_bot" -> Rect2 (scroll areas, from the last draw)
var _drag_key := {}                  # finger -> which field it scrolls
var _list_drag := {}                 # finger -> last y while scrolling a list
const PLACE_ICON := {"pad": "pad", "town": "town", "water": "water", "cave": "cave", "view": "eye", "wreck": "wreck", "camp": "camp", "hostile": "danger"}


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


func _play():
	return main.get("play") if main else null


func _world():
	var pl = _play()
	return pl.world if pl != null and pl.world != null else null


## the gameplay's discovery (one source with the save) when it is in the build, else this device's own
func _places() -> Array:
	var w = _world()
	if w == null:
		return places
	var out := []
	for p in w.places():
		out.append({"id": p["id"], "name": p["name"], "at": p["at"], "icon": PLACE_ICON.get(p["kind"], "more"), "known": p["known"]})
	return out


func signal_ok() -> bool:
	var pl = _play()
	return pl == null or pl.cave == null or pl.cave.signal_ok()


## something on the device needs him: a body warning (thirst, cold, bleeding ...)
func warn() -> bool:
	var pl = _play()
	if pl == null:
		return false
	for e in pl.body_status().get("effects", []):
		if e.size() > 1 and e[1]:
			return true
	return false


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
	if which == "cargo":
		tab = "kit"
	_open = true
	_news = false
	_sel = {}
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
	var h := vs.y * (0.74 if tab == "kit" else 0.54)       # KIT holds two fields: a taller sheet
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
	if _clip.size.y > 0.0:
		return _clip
	var s := sheet()
	var top := _header().end.y
	return Rect2(Vector2(s.position.x + V3Style.pt(8), top), Vector2(s.size.x - V3Style.pt(16), _tabbar().position.y - top - V3Style.pt(4)))


func _tabs() -> Array:
	# [id, icon, label, rect]; the amber SCAN sits at the right end (as on Grigor's sheet)
	var tb := _tabbar()
	var scan_w := V3Style.pt(92)
	var ids := [["map", "map", "Map"], ["jobs", "journal", "Jobs"], ["kit", "cargo", "Kit"], ["crew", "crew", "Crew"], ["you", "you", "You"]]
	var n := ids.size()
	var w := (tb.size.x - scan_w - V3Style.pt(20)) / n
	var out := []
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
	var w = _world()
	if w != null:
		if w.seen_dirty or _seen_t <= -5.0:
			w.seen_dirty = false
			_seen_t = 0.0
			_seen_tex.update(w.seen_image())
		waypoint = w.waypoint
		waypoint_name = w.waypoint_name
	elif _seen_t <= 0.0 and main:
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
	if w == null and waypoint != null and _you().distance_to(waypoint) < 25.0 and main.flight.phase == "ground":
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
		_mat.set_shader_parameter("axes", Vector4(ValleyMap.EAST.x, ValleyMap.EAST.y, ValleyMap.NORTH.x, ValleyMap.NORTH.y))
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
	var gp = _play()
	if gp != null and gp.world != null:
		if not signal_ok():
			_scan_t = -10.0
		var t: String = gp.press("scan")
		if t != "":
			gp.note(t)
		_seen_tex.update(gp.world.seen_image())
		return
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
	return ValleyMap.dir_word(d)          # north = screen up (ValleyMap.NORTH)


func waypoint_line() -> String:
	var w = _world()
	if w != null:
		return w.waypoint_line()
	if waypoint == null:
		return ""
	var d := _you().distance_to(waypoint)
	var s := ("%.1f km" % (d / 1000.0)) if d >= 1000.0 else ("%d m" % int(d))
	return s + " " + _dir_word(waypoint - _you())


# ------------------------------------------------------------------ touches (from V3Hud)
func touch_down(i: int, p: Vector2) -> void:
	_tap_ok[i] = p
	if tab == "kit" and not _fields.is_empty():
		for k in _fields:
			if (_fields[k] as Rect2).has_point(p):
				_list_drag[i] = p.y
				_drag_key[i] = k
	elif tab != "map" and _body().has_point(p):
		_list_drag[i] = p.y
	if tab == "map" and _map_rect().has_point(p):
		_drag[i] = p
		if _drag.size() == 2:
			var ks := _drag.keys()
			_pinch = {"d": (_drag[ks[0]] as Vector2).distance_to(_drag[ks[1]]), "span": span}


func touch_move(i: int, p: Vector2) -> void:
	if _tap_ok.has(i) and p.distance_to(_tap_ok[i]) > V3Style.pt(10):
		_tap_ok.erase(i)
	if _list_drag.has(i):
		if not _tap_ok.has(i):
			var key := String(_drag_key.get(i, tab))
			var bh: float = (_fields[key] as Rect2).size.y if _fields.has(key) else _body().size.y
			var room := maxf(0.0, float(_content.get(key, 0.0)) - bh + V3Style.pt(10))
			_scroll[key] = clampf(float(_scroll.get(key, 0.0)) - (p.y - float(_list_drag[i])), 0.0, room)
		_list_drag[i] = p.y
		return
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
	_list_drag.erase(i)
	_drag_key.erase(i)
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
				_sel = {}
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
						_set_waypoint(null, "")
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
	var d := w - centre                   # north (screen up in the world view) is up on the map too
	return mr.get_center() + Vector2(d.dot(ValleyMap.EAST), -d.dot(ValleyMap.NORTH)) * s


func _m2w(m: Vector2) -> Vector2:
	var mr := _map_rect()
	var q := (m - mr.get_center()) * span / mr.size.x
	return centre + ValleyMap.EAST * q.x - ValleyMap.NORTH * q.y


func _map_tap(p: Vector2) -> void:
	if not signal_ok():
		hud.toast(V3Cave.NO_SIGNAL)
		return
	# a known place near the tap takes the waypoint (Guide me); otherwise the spot itself
	for pl in _places():
		if pl["known"] and _w2m(pl["at"]).distance_to(p) < V3Style.pt(20):
			var gp = _play()
			if gp != null and gp.world != null:
				var t: String = gp.press("guide:" + String(pl["id"]))
				hud.toast(t if t != "" else "Waypoint: " + String(pl["name"]))
				return
			_set_waypoint(pl["at"], pl["name"])
			hud.toast("Waypoint: %s, %s" % [pl["name"], waypoint_line()])
			return
	if waypoint != null and _w2m(waypoint).distance_to(p) < V3Style.pt(16):
		_set_waypoint(null, "")
		return
	_set_waypoint(_m2w(p), "Waypoint")
	hud.toast("Waypoint set, " + waypoint_line())


func _set_waypoint(at, nm: String) -> void:
	waypoint = at
	waypoint_name = nm
	var w = _world()
	if w != null:
		w.waypoint = at
		w.waypoint_name = nm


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
	if id.begins_with("kitcell:") or id.begins_with("kitarea:") or id.begins_with("kitsel:") or id.begins_with("kitmove:"):
		_kit_tap(id)
		return
	if id.begins_with("p:"):
		main.ui_press(id)
		return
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
		"kit", "cargo":
			_draw_kit(c)
		"jobs":
			_draw_jobs(c)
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


func _diamond(c, p: Vector2, r: float, col: Color, filled := true) -> void:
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
	for pl in _places():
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
	# scan pings (teal) and the away team (from the gameplay's radar)
	var w = _world()
	if w != null:
		var now: float = w.hours()
		for e in w.pings:
			var age := now - float(e["t"])
			if age > 2.0:
				continue
			var pp := _w2m(e["pos"])
			if mr.has_point(pp):
				c.draw_arc(pp, V3Style.pt(15), 0, TAU, 24, V3Style.a(V3Style.TEAL, 0.8 * (1.0 - age / 2.0)), maxf(1.0, V3Style.pt(1)), true)
		if signal_ok():
			for r in w.radar(900.0):
				if r["kind"] != "crew":
					continue
				var cpp := _w2m(r["pos"])
				if mr.has_point(cpp):
					c.draw_circle(cpp, V3Style.pt(3.2), V3Style.SMOKE)
					c.draw_circle(cpp, V3Style.pt(2.2), V3Style.TEAL)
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
	f = Vector2(f.dot(ValleyMap.EAST), -f.dot(ValleyMap.NORTH))        # world facing -> the map (north up)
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
	# under rock: no fix, no map (Grigor: no cave map); the last picture greys out
	if not signal_ok():
		c.draw_rect(mr, Color(0.06, 0.065, 0.075, 0.82))
		V3Style.icon(c, "ping", mr.get_center() - Vector2(0, V3Style.pt(14)), 20, V3Style.DIM_TEXT)
		V3Style.caps(c, Vector2(mr.position.x, mr.get_center().y + V3Style.pt(14)), V3Cave.NO_SIGNAL, 10, V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, mr.size.x, 600)
		return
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


## a list row as on the sheet: icon, caps label, value, chevron (rows scrolled out of the body are skipped)
func _list_row(c: Control, r: Rect2, icon: String, label: String, value: String, id := "", tint := V3Style.TEXT, sub := "") -> void:
	if not _vis(r):
		return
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
		if _vis(r):
			_rows.append([r, id])




# ------------------------------------------------------------------ list screens (scroll by dragging the body)
func _vis(r: Rect2) -> bool:
	var b := _body()
	return r.position.y >= b.position.y - 0.5 and r.end.y <= b.end.y + 0.5


func _top() -> float:
	var key := _skey if _skey != "" else tab
	return _body().position.y + V3Style.pt(4) - float(_scroll.get(key, 0.0))


func _done(y: float) -> void:
	var key := _skey if _skey != "" else tab
	_content[key] = y - _top() + V3Style.pt(8)
	# a hint that there is more below
	var b := _body()
	if _content[key] > b.size.y + float(_scroll.get(key, 0.0)) + V3Style.pt(4):
		var cx := b.get_center().x
		var yy := b.end.y - V3Style.pt(5)
		_front.draw_polyline(PackedVector2Array([Vector2(cx - V3Style.pt(6), yy - V3Style.pt(4)), Vector2(cx, yy), Vector2(cx + V3Style.pt(6), yy - V3Style.pt(4))]), V3Style.a(V3Style.AMBER, 0.9), maxf(1.0, V3Style.pt(1.4)))


func _section(c: Control, y: float, title: String) -> float:
	var b := _body()
	if y >= b.position.y - V3Style.pt(2) and y + V3Style.pt(18) <= b.end.y:
		V3Style.caps(c, Vector2(b.position.x + V3Style.pt(2), y + V3Style.pt(14)), title, 8.5, V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
	return y + V3Style.pt(22)


## a paragraph of plain text (clues, field guide), wrapped; returns the y below it
func _para(c: Control, y: float, text: String, col := V3Style.TEXT, size := 10.5, indent := 0.0) -> float:
	var b := _body()
	var f := V3Style.font(400, 100.0, 0.0)
	var fs := int(round(V3Style.pt(size)))
	var w := b.size.x - V3Style.pt(8) - indent
	var h := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, w, fs).y
	if y >= b.position.y - 0.5 and y + h <= b.end.y + 0.5:
		c.draw_multiline_string(f, Vector2(b.position.x + V3Style.pt(4) + indent, y + fs * 0.95), text, HORIZONTAL_ALIGNMENT_LEFT, w, fs, -1, col)
	return y + h + V3Style.pt(6)


func _bar(c: Control, r: Rect2, icon: String, label: String, v: float, col: Color, value := "") -> void:
	if not _vis(r):
		return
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
	if value != "":
		var vw := V3Style.text_size(value, 9, 500).x
		V3Style.text(c, Vector2(x0 - vw - V3Style.pt(8), r.get_center().y + V3Style.pt(3.5)), value, 9, V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)


func _row_h() -> float:
	return V3Style.pt(40)


# ------------------------------------------------------------------ CREW: the away team (radio), the crew aboard, the Brask
func _draw_crew(c: Control) -> void:
	var b := _body()
	var y := _section(c, _top(), "Away team")
	var crew: Array = main.ui_crew() if main.has_method("ui_crew") else []
	if crew.is_empty():
		y = _para(c, y, "No crew with you.", V3Style.DIM_TEXT)
	for m in crew:
		_list_row(c, Rect2(Vector2(b.position.x, y), Vector2(b.size.x, V3Style.pt(44))), m.get("icon", "you"), m["name"], m.get("value", ""), m.get("id", ""), V3Style.TEAL, m.get("sub", ""))
		y += V3Style.pt(50)
	var pl = _play()
	if pl == null:
		_done(y)
		return
	y = _section(c, y, "Crew orders")
	for it in pl.crew.self_items():
		_list_row(c, Rect2(Vector2(b.position.x, y), Vector2(b.size.x, _row_h())), main._icon_for(String(it[1])), String(it[0]), "", "p:" + String(it[1]))
		y += _row_h() + V3Style.pt(5)
	y = _section(c, y, "Aboard the Brask")
	for r in pl.crew.roster():
		if String(r["doing"]) != "aboard the Brask" or String(r["name"]) in ["Rook", "Kaia", "Mira"]:
			continue
		_list_row(c, Rect2(Vector2(b.position.x, y), Vector2(b.size.x, V3Style.pt(40))), "person", r["name"], "", "", V3Style.TEXT, r["role"])
		y += V3Style.pt(45)
	y = _section(c, y, "Brask")
	var near: bool = pl.kit.brask_near()
	for part in pl.ship_report():
		var v: float = float(part.get("value", 1.0))
		var col := V3Style.TEAL if v > 0.6 else (V3Style.AMBER if v > 0.3 else V3Style.DANGER)
		_bar(c, Rect2(Vector2(b.position.x, y), Vector2(b.size.x, V3Style.pt(34))), "wrench", String(part.get("name", "")), v, col, String(part.get("read", "")))
		y += V3Style.pt(39)
	if near:
		for it in pl.wear.ship_items():
			_list_row(c, Rect2(Vector2(b.position.x, y), Vector2(b.size.x, _row_h())), main._icon_for(String(it[1])), String(it[0]).capitalize(), "", "p:" + String(it[1]), V3Style.AMBER if it[2] else V3Style.TEXT)
			y += _row_h() + V3Style.pt(5)
	else:
		y = _para(c, y, "Repairs and cleaning at her ramp.", V3Style.DIM_TEXT, 9.5)
	_done(y)


# ------------------------------------------------------------------ JOBS: the job held, the board, clues, places, field guide
func _draw_jobs(c: Control) -> void:
	var b := _body()
	var y := _top()
	var pl = _play()
	if pl == null:
		y = _para(c, y + V3Style.pt(10), "No jobs yet.", V3Style.DIM_TEXT)
		_done(y)
		return
	var j: Dictionary = pl.journal()
	y = _section(c, y, "Job")
	var job := String(j.get("job", ""))
	y = _para(c, y, job if job != "" else "No job taken. The board is by the Halden office.", V3Style.TEXT if job != "" else V3Style.DIM_TEXT)
	var stat := "%d credits · standing %d · %d done" % [int(j.get("credits", 0)), int(round(float(j.get("standing", 0)))), int(j.get("jobs_done", 0))]
	y = _para(c, y, stat, V3Style.AMBER, 9.5)
	var board: Array = j.get("board", [])
	if not board.is_empty():
		y = _section(c, y, "On the board")
		for l in board:
			y = _para(c, y, "· " + String(l), V3Style.TEXT, 10)
	var cl: Array = j.get("clues", [])
	if not cl.is_empty():
		y = _section(c, y, "Heard round town")
		for e in cl:
			y = _para(c, y, "%s: %s" % [String(e.get("from", "")) if String(e.get("from", "")) != "" else "Someone", String(e.get("text", ""))], V3Style.TEXT, 10)
	var places_known: Array = j.get("places", [])
	if not places_known.is_empty():
		y = _section(c, y, "Places · tap to be guided")
		for pkn in places_known:
			_list_row(c, Rect2(Vector2(b.position.x, y), Vector2(b.size.x, V3Style.pt(40))), PLACE_ICON.get(pkn["kind"], "more"), String(pkn["name"]), "", "p:guide:" + String(pkn["id"]), V3Style.TEXT, String(pkn["line"]).get_slice(" · ", 2))
			y += V3Style.pt(45)
	var fg: Array = j.get("field_guide", [])
	if not fg.is_empty():
		y = _section(c, y, "Field guide")
		for e in fg:
			y = _para(c, y, String(e["title"]).to_upper(), V3Style.TEAL, 9)
			y = _para(c, y - V3Style.pt(4), String(e["text"]), V3Style.TEXT, 10)
	var fa: Array = j.get("factions", [])
	if not fa.is_empty():
		y = _section(c, y, "Factions")
		for f in fa:
			var col: Color = {"friendly": V3Style.TEAL, "hostile": V3Style.DANGER}.get(String(f["view"]), V3Style.TEXT)
			_list_row(c, Rect2(Vector2(b.position.x, y), Vector2(b.size.x, V3Style.pt(40))), "town" if f["id"] == "halden" else "danger", String(f["name"]), String(f["view"]).capitalize(), "", col, String(f["text"]))
			y += V3Style.pt(45)
	var heard: Array = j.get("heard", [])
	if not heard.is_empty():
		y = _section(c, y, "Last words")
		for h in heard:
			y = _para(c, y, "%s: %s" % [h[0], h[1]], V3Style.DIM_TEXT, 9.5)
	_done(y)


# ------------------------------------------------------------------ KIT: what he carries, the box in reach, suits
var _art := {}
func _item_art(id: String) -> Texture2D:
	if _art.has(id):
		return _art[id]
	var path := "res://ui/item_art/%s.png" % id
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_art[id] = t
	return t


const ITEM_ICON := {"water": "water_can", "medkit": "medkit", "rope": "rope", "lamp": "lamp", "chalk": "chalk", "beacon": "beacon",
	"crate": "crate", "scanner": "scan", "wrench": "wrench", "driver": "wrench", "pry": "wrench", "multitool": "wrench", "cutter": "wrench",
	"sealant": "wrench", "ammo": "target", "sidearm": "target", "meal": "eat", "forage": "eat", "sample": "box", "scrap": "box",
	"patch": "bolt", "coil": "bolt", "seal": "bolt", "filter": "bolt", "o2can": "oxygen", "cell": "bolt", "survey": "box"}


func _kit_other(inv: Dictionary) -> String:
	var keys: Array = (inv["stores"] as Dictionary).keys().filter(func(k): return k != "pack")
	if keys.is_empty():
		return ""
	var want := kit_focus
	if want == "brask" or want == "gear":
		want = "brask_supplies"
	elif want == "rover":
		want = "rover_box"
	if want in keys:
		return want
	return keys[0]


## KIT, split in two (Grigor 12-21 23:16Z: "two separated top and bottom fields for what's on me and what am I looking
## at, whether it is a cargo hold or a box"): ON YOU on top (the pack, what he wears), LOOKING AT below (the store in
## reach: her hold, lockers, the rover's box ...). Every grid shows the store's real spaces, and an item that takes two
## spaces spans two ("if something is taking more than one box space, it should be ... displayed").
func _draw_kit(c: Control) -> void:
	_clip = Rect2()
	_skey = ""
	_fields = {}
	var full := _body()
	var pl = _play()
	if pl == null:
		_para(c, _top() + V3Style.pt(10), "Starting kit: torch, water, med kit.", V3Style.DIM_TEXT)
		return
	var inv: Dictionary = pl.inventory()
	var other := _kit_other(inv)
	var head := V3Style.pt(24)
	var mid := full.position.y + full.size.y * 0.5
	var bar_h := V3Style.pt(46) if not _sel.is_empty() and other != "" else 0.0
	# ---- ON YOU (top field: its title stays, the rest scrolls inside the field)
	var pk: Dictionary = inv["stores"]["pack"]
	_clip = full
	_field_head(c, full.position.y, "ON YOU", "%s · %d of %d spaces" % [String(inv["pack"]["name"]), int(pk["used"]), int(pk["cap"])])
	_clip = Rect2(Vector2(full.position.x, full.position.y + head), Vector2(full.size.x, mid - full.position.y - head - V3Style.pt(6)))
	_skey = "kit_top"
	_fields["kit_top"] = _clip
	var y := _top()
	var pace := "%.1f kg · pace %d%%" % [float(inv["carried_kg"]), int(round(float(inv["speed"]) * 100.0))]
	if not inv["can_run"]:
		pace += " · too heavy to run"
	y = _para(c, y, pace, V3Style.AMBER if not inv["can_run"] else V3Style.DIM_TEXT, 9)
	y = _grid(c, y, pk, "pack")
	var worn: Dictionary = inv["worn"]
	if (inv["lockers"] as Dictionary).is_empty():
		y = _para(c, y, "Wearing: " + String(inv["outfit"]), V3Style.DIM_TEXT, 9)
	else:
		for slot in worn:
			var rr0 := Rect2(Vector2(_clip.position.x, y), Vector2(_clip.size.x, V3Style.pt(34)))
			if _vis(rr0):
				_list_row(c, rr0, "suit", String(worn[slot]["name"]), String(slot).capitalize(), "p:kit_strip:" + String(slot))
			y += V3Style.pt(38)
	_done(y)
	# ---- the line between the two fields
	c.draw_line(Vector2(full.position.x - V3Style.pt(4), mid), Vector2(full.end.x + V3Style.pt(4), mid), V3Style.a(V3Style.AMBER, 0.55), maxf(1.0, V3Style.pt(1.2)))
	# ---- LOOKING AT (bottom field)
	_clip = full
	_skey = ""
	var ost: Dictionary = inv["stores"].get(other, {})
	_field_head(c, mid + V3Style.pt(4), "LOOKING AT", "" if other == "" else "%s · %d of %d spaces" % [String(ost["title"]), int(ost["used"]), int(ost["cap"])])
	_clip = Rect2(Vector2(full.position.x, mid + V3Style.pt(4) + head), Vector2(full.size.x, full.end.y - mid - V3Style.pt(4) - head - bar_h))
	_skey = "kit_bot"
	_fields["kit_bot"] = _clip
	y = _top()
	if other == "":
		y = _para(c, y, "Nothing in reach. Her lockers and hold are at the Brask's ramp; the rover has a box; crates and caches open when you stand by them.", V3Style.DIM_TEXT, 9.5)
	else:
		var keys: Array = (inv["stores"] as Dictionary).keys().filter(func(k): return k != "pack")
		if keys.size() > 1:
			# more than one store in reach: chips to switch which one he looks at
			var x := _clip.position.x
			for k in keys:
				var st: Dictionary = inv["stores"][k]
				var tw := V3Style.caps_width(String(st["title"]), 8, 600) + V3Style.pt(18)
				if x + tw > _clip.end.x:
					x = _clip.position.x
					y += V3Style.pt(30)
				var r := Rect2(Vector2(x, y), Vector2(tw, V3Style.pt(24)))
				if _vis(r):
					c.draw_style_box(V3Style.box(V3Style.a(V3Style.AMBER if k == other else V3Style.GLASS, 0.9 if k == other else 0.4), V3Style.a(V3Style.HAIRLINE, 0.8), 5), r)
					V3Style.caps(c, r.position + Vector2(V3Style.pt(9), V3Style.pt(15.5)), String(st["title"]), 8, V3Style.SMOKE if k == other else V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
					_rows.append([r, "kitsel:" + String(k)])
				x += tw + V3Style.pt(6)
			y += V3Style.pt(30)
		y = _grid(c, y, ost, other)
	for lk in inv["lockers"]:
		var L: Dictionary = inv["lockers"][lk]
		if (L["pieces"] as Array).is_empty():
			continue
		y = _section(c, y, String(L["title"]))
		for pc in L["pieces"]:
			var rr1 := Rect2(Vector2(_clip.position.x, y), Vector2(_clip.size.x, V3Style.pt(38)))
			if _vis(rr1):
				_list_row(c, rr1, "suit", String(pc["name"]), "Wear", "p:kit_wear:" + String(pc["id"]))
			y += V3Style.pt(43)
	_done(y)
	_clip = Rect2()
	_skey = ""
	var b := full
	# the picked item: a move bar pinned to the bottom of the sheet
	if not _sel.is_empty() and other != "":
		var to := other if _sel["store"] == "pack" else "pack"
		var nm := Items.name_of(_sel["id"])
		var sz := Items.size_of(_sel["id"])
		var bar := Rect2(Vector2(b.position.x - V3Style.pt(4), b.end.y - V3Style.pt(46)), Vector2(b.size.x + V3Style.pt(8), V3Style.pt(46)))
		c.draw_rect(bar, V3Style.a(V3Style.SMOKE, 0.97))
		c.draw_line(bar.position, Vector2(bar.end.x, bar.position.y), V3Style.a(V3Style.HAIRLINE, 0.8), maxf(1.0, V3Style.pt(1)))
		var bw := (b.size.x - V3Style.pt(6)) / 3.0
		V3Style.caps(c, Vector2(b.position.x, bar.get_center().y - V3Style.pt(1)), nm, 8.5, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, bw, 600)
		var fits: bool = _free_of(inv["stores"][to]) >= sz
		V3Style.caps(c, Vector2(b.position.x, bar.get_center().y + V3Style.pt(11)), ("%d SPACES" % sz) if sz > 1 else "1 SPACE", 7, V3Style.AMBER if fits else V3Style.DANGER, HORIZONTAL_ALIGNMENT_LEFT, bw, 600)
		var r1 := Rect2(Vector2(b.position.x + bw + V3Style.pt(3), bar.position.y + V3Style.pt(7)), Vector2(bw, V3Style.pt(32)))
		var r2 := Rect2(Vector2(r1.end.x + V3Style.pt(3), r1.position.y), Vector2(bw, V3Style.pt(32)))
		for pair in [[r1, ("INTO PACK" if to == "pack" else "PUT AWAY") if fits else "NO ROOM", "kitmove:1"], [r2, "ALL OF IT", "kitmove:all"]]:
			var rr: Rect2 = pair[0]
			var off: bool = not fits
			c.draw_style_box(V3Style.box(V3Style.a(V3Style.GLASS if off else V3Style.AMBER, 0.95), Color(0, 0, 0, 0), 6), rr)
			V3Style.caps(c, Vector2(rr.position.x, rr.get_center().y + V3Style.pt(4)), pair[1], 8.5, V3Style.DIM_TEXT if off else V3Style.SMOKE, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, 600)
			_rows.push_front([rr, pair[2]])


## a field's title: the big word on the left (ON YOU / LOOKING AT), the store and its spaces on the right
func _field_head(c: Control, y: float, word: String, info: String) -> float:
	var b := _body()
	if y >= b.position.y - V3Style.pt(2) and y + V3Style.pt(20) <= b.end.y:
		V3Style.caps(c, Vector2(b.position.x + V3Style.pt(2), y + V3Style.pt(15)), word, 9.5, V3Style.AMBER, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
		if info != "":
			V3Style.caps(c, Vector2(b.position.x, y + V3Style.pt(15)), info, 8, V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_RIGHT, b.size.x - V3Style.pt(2), 600)
	return y + V3Style.pt(24)


func _free_of(st: Dictionary) -> int:
	return int(st.get("cap", 0)) - int(st.get("used", 0))


## a store as its real spaces, 6 to a row: every item sits in as many spaces as it takes (a med kit spans two), the
## spaces still free are empty outlines. Big stores (more than 48 spaces: her hold) show one tile per kind with its
## count instead of every space, and the free spaces as a number. Returns the y below it.
func _grid(c: Control, y: float, st: Dictionary, key: String) -> float:
	var b := _body()
	var cols := 6
	var gap := V3Style.pt(5)
	var cell := (b.size.x - gap * (cols - 1)) / cols
	var items: Array = st["items"]
	var cap := int(st.get("cap", 0))
	var big := cap > 48
	# the tiles: [id, n shown, size]
	var tiles := []
	for it in items:
		var sz := Items.size_of(String(it["id"]))
		if big:
			tiles.append([String(it["id"]), int(it["n"]), mini(sz, cols)])
		else:
			for k in int(it["n"]):
				tiles.append([String(it["id"]), 1, mini(sz, cols)])
	# first fit, row by row; the spaces past the store's size are not drawn
	var spaces := cap if not big else 0
	var rows := maxi(1, int(ceil(maxf(spaces, 1) / float(cols))))
	var occ := {}
	var placed := []
	for t in tiles:
		var put := -1
		var r0 := 0
		while put < 0:
			if r0 >= rows:
				rows += 1
			for cx in cols - int(t[2]) + 1:
				var free := true
				for d in int(t[2]):
					if occ.has(r0 * cols + cx + d):
						free = false
						break
				if free:
					put = r0 * cols + cx
					break
			if put < 0:
				r0 += 1
		for d in int(t[2]):
			occ[put + d] = true
		placed.append([t, put])
	var pos := func(k: int) -> Vector2: return Vector2(b.position.x + (k % cols) * (cell + gap), y + (k / cols) * (cell + gap))
	# the free spaces (where something picked would fit: a warmer outline)
	var sel_sz := Items.size_of(_sel["id"]) if not _sel.is_empty() and _sel["store"] != key else 0
	var fits := sel_sz > 0 and _free_of(st) >= sel_sz
	var shown_free := 0
	for k in rows * cols:
		if occ.has(k) or (not big and shown_free >= cap - int(st.get("used", 0))):
			continue
		if big:
			break
		shown_free += 1
		var r := Rect2(pos.call(k), Vector2(cell, cell))
		if _vis(r):
			var col := V3Style.a(V3Style.AMBER, 0.55) if fits else V3Style.a(V3Style.HAIRLINE, 0.5)
			c.draw_style_box(V3Style.box(V3Style.a(V3Style.GLASS, 0.18), col, 5), r)
	for pt_ in placed:
		var t: Array = pt_[0]
		var k: int = pt_[1]
		var w: float = cell * int(t[2]) + gap * (int(t[2]) - 1)
		var r := Rect2(pos.call(k), Vector2(w, cell))
		if not _vis(r):
			continue
		var id := String(t[0])
		var picked: bool = not _sel.is_empty() and _sel["store"] == key and _sel["id"] == id
		c.draw_style_box(V3Style.box(V3Style.a(V3Style.GLASS, 0.55), V3Style.a(V3Style.AMBER if picked else V3Style.HAIRLINE, 1.0 if picked else 0.7), 5), r)
		var tex := _item_art(id)
		if tex != null:
			var ir := Rect2(r.get_center() - Vector2(cell, cell) * 0.5, Vector2(cell, cell)).grow(-V3Style.pt(4))
			c.draw_texture_rect(tex, ir, false)
		else:
			V3Style.icon(c, ITEM_ICON.get(id, "cargo"), r.get_center(), 18, V3Style.TEXT)
		if int(t[2]) > 1:
			# how many spaces it takes: one small pip per space, bottom left
			for d in int(t[2]):
				c.draw_circle(r.position + Vector2(V3Style.pt(6) + d * V3Style.pt(6), r.size.y - V3Style.pt(6)), V3Style.pt(1.8), V3Style.a(V3Style.AMBER, 0.9))
		if int(t[1]) > 1:
			var ns := "%d" % int(t[1])
			var nw := V3Style.text_size(ns, 9, 600).x
			V3Style.text(c, Vector2(r.end.x - nw - V3Style.pt(4), r.end.y - V3Style.pt(4)), ns, 9, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
		_rows.append([r, "kitcell:%s:%s" % [key, id]])
	var area := Rect2(Vector2(b.position.x, y), Vector2(b.size.x, rows * (cell + gap)))
	if _vis(Rect2(area.position, Vector2(area.size.x, minf(area.size.y, V3Style.pt(10))))):
		_rows.append([area, "kitarea:" + key])
	var yy := y + rows * (cell + gap)
	if big:
		yy = _para(c, yy, "%d spaces free." % _free_of(st), V3Style.DIM_TEXT, 9)
	elif sel_sz > 0 and not fits:
		yy = _para(c, yy, "%s takes %d spaces; %d free here." % [Items.name_of(_sel["id"]), sel_sz, _free_of(st)], V3Style.DANGER, 9)
	elif items.is_empty() and cap == 0:
		yy = _para(c, yy, "Nothing here.", V3Style.DIM_TEXT, 9)
	return yy + V3Style.pt(4)


func _kit_tap(id: String) -> void:
	var a := id.split(":")
	var pl = _play()
	if pl == null:
		return
	match a[0]:
		"kitsel":
			kit_focus = {"brask_supplies": "brask_supplies", "brask_locker": "brask_locker", "brask_hold": "brask_hold", "rover_box": "rover"}.get(a[1], a[1])
			_sel = {}
		"kitcell":
			if not _sel.is_empty() and _sel["store"] != a[1]:
				_move(_sel["store"], a[1], _sel["id"], 1)
			elif not _sel.is_empty() and _sel["id"] == a[2]:
				_sel = {}
			else:
				_sel = {"store": a[1], "id": a[2]}
		"kitarea":
			if not _sel.is_empty() and _sel["store"] != a[1]:
				_move(_sel["store"], a[1], _sel["id"], 1)
		"kitmove":
			if _sel.is_empty():
				return
			var inv: Dictionary = pl.inventory()
			var other := _kit_other(inv)
			var to := other if _sel["store"] == "pack" else "pack"
			var n := 1
			if a[1] == "all":
				n = 0
				for it in inv["stores"][_sel["store"]]["items"]:
					if it["id"] == _sel["id"]:
						n = int(it["n"])
			_move(_sel["store"], to, _sel["id"], maxi(n, 1))


func _move(from: String, to: String, id: String, n: int) -> void:
	var pl = _play()
	var dest: Dictionary = pl.inventory()["stores"].get(to, {})
	var t: String = pl.press("kit_move:%s:%s:%s:%d" % [from, to, id, n])
	if t == "No room." and not dest.is_empty():
		# say why: what it takes against what is free (Grigor 12-21: "2 empty spaces ... it says no more space")
		t = "%s takes %d spaces; %s has %d free." % [Items.name_of(id), Items.size_of(id), String(dest.get("title", "it")), _free_of(dest)]
	if t != "":
		hud.toast(t, 2.5)
	# keep it picked while some is left where it was
	var left := false
	for it in pl.inventory()["stores"].get(from, {}).get("items", []):
		if it["id"] == id:
			left = true
	if not left:
		_sel = {}


# ------------------------------------------------------------------ YOU: body, then settings
func _draw_you(c: Control) -> void:
	var b := _body()
	var y := _section(c, _top(), "Body")
	var pl = _play()
	if pl != null:
		var st: Dictionary = pl.body_status()
		var bars := [["health", "Health", st.get("health", 1.0), V3Style.DANGER], ["drink", "Water", st.get("water", 1.0), V3Style.TEAL],
			["eat", "Food", st.get("food", 1.0), V3Style.AMBER], ["rest", "Rest", st.get("rest", 1.0), V3Style.TEXT]]
		for e in bars:
			_bar(c, Rect2(Vector2(b.position.x, y), Vector2(b.size.x, V3Style.pt(34))), e[0], e[1], float(e[2]), e[3])
			y += V3Style.pt(39)
		var line := "Canteen %.1f / %.1f L · air %d °C" % [float(st.get("canteen", 0.0)), float(st.get("canteen_max", 1.0)), int(round(float(st.get("temp", 20.0))))]
		if String(st.get("injury", "")) != "":
			line += " · " + String(st["injury"]) + " hurt"
		y = _para(c, y, line, V3Style.DIM_TEXT, 9.5)
		var eff: Array = st.get("effects", [])
		for e in eff:
			var warn: bool = e.size() > 1 and e[1]
			_list_row(c, Rect2(Vector2(b.position.x, y), Vector2(b.size.x, V3Style.pt(34))), "danger" if warn else "health", String(e[0]), "", "", V3Style.DANGER if warn else V3Style.TEAL)
			y += V3Style.pt(39)
		var acts: Array = pl.body.self_items()
		if not acts.is_empty():
			y = _section(c, y, "Look after yourself")
			for it in acts:
				_list_row(c, Rect2(Vector2(b.position.x, y), Vector2(b.size.x, _row_h())), main._icon_for(String(it[1])), String(it[0]).capitalize(), "", "p:" + String(it[1]), V3Style.AMBER if it[2] else V3Style.TEXT)
				y += _row_h() + V3Style.pt(5)
	else:
		var v: Dictionary = main.ui_vitals() if main.has_method("ui_vitals") else {"health": 1.0, "oxygen": 1.0}
		_bar(c, Rect2(Vector2(b.position.x, y), Vector2(b.size.x, V3Style.pt(34))), "health", "Health", v.get("health", 1.0), V3Style.DANGER)
		y += V3Style.pt(40)
	y = _section(c, y + V3Style.pt(4), "Settings and test")
	var rows: Array = main.ui_test_rows() if main.has_method("ui_test_rows") else []
	for it in rows:
		_list_row(c, Rect2(Vector2(b.position.x, y), Vector2(b.size.x, V3Style.pt(36))), it.get("icon", "more"), it["label"], it.get("value", ""), it.get("id", ""))
		y += V3Style.pt(41)
	_done(y)
