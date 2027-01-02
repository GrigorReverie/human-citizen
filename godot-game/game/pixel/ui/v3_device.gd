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
var _look_t := 0.0                    # until it looks round for places again (without the gameplay)
var places := [
	{"id": "pad", "name": "Sennet pad", "at": ValleyMap.PAD, "icon": "pad", "known": true},
	{"id": "halden", "name": "Halden Flats", "at": Vector2(108, -30), "icon": "town", "known": true},
	{"id": "pool", "name": "Seep pool", "at": ValleyMap.POOL, "icon": "water", "known": false},
	{"id": "cave", "name": "Cave mouth", "at": ValleyMap.CAVE, "icon": "cave", "known": false},
	{"id": "mesa", "name": "The mesa", "at": ValleyMap.MESA, "icon": "danger", "known": false},
	{"id": "wreck", "name": "Crashed hauler", "at": ValleyMap.WRECK, "icon": "wreck", "known": false},
	{"id": "clearing", "name": "Forest clearing", "at": ValleyMap.CLEARING, "icon": "tree", "known": false},
]
var globe: V3Globe                  # the whole planet, zoomed out past the flat map (null = this world has none)
var on_globe := false
var _drag_ms := 0
var _scan_t := -10.0
var _scan_at := Vector2.ZERO
var _scan_r := V3World.SCAN_R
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
const PLACE_ICON := {"pad": "pad", "town": "town", "water": "water", "cave": "cave", "view": "eye", "wreck": "wreck", "camp": "camp", "hostile": "danger", "city": "city", "wonder": "peak", "sight": "peak"}


func setup() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_map = ColorRect.new()
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://pixel/ui/v3_map.gdshader")
	# the ground's own two pictures (the valley and the wide land in one: pixel/land.gdshaderinc)
	_mat.set_shader_parameter("hmap", main.ground.tex_h)
	_mat.set_shader_parameter("kmap", main.ground.tex_k)
	_mat.set_shader_parameter("wide_on", 1.0 if main.ground.wide_on else 0.0)
	_map.material = _mat
	add_child(_map)
	if main.ground.planet != null:
		globe = V3Globe.new(main.ground.planet)
		add_child(globe.rect)
	_front = Control.new()
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.set_anchors_preset(Control.PRESET_FULL_RECT)
	_front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_front.draw.connect(_draw_front)
	add_child(_front)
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


## what comes first on the map when there isn't room for all of it: large cities and towns with people
static func _big(pl: Dictionary) -> bool:
	return pl["icon"] in ["city", "town"] or String(pl["id"]).begins_with("wonder_") or String(pl["id"]).begins_with("w_") and pl["icon"] == "camp"


func _cities() -> Array:
	var w = _world()
	return w.cities if w != null else []


## the nearest large cities (and Halden) that lie off the sheet, as tags on its edge when he has zoomed out: [city, tag, tip, way there]
const TAG_SPAN := 3400.0
const TAGS := 3
func _city_tags() -> Array:
	var out := []
	if on_globe or span < TAG_SPAN:
		return out
	var mr := _map_rect()
	var c := mr.get_center()
	var off := _cities().filter(func(e): return not mr.grow(-V3Style.pt(6)).has_point(_w2m(e["at"])))
	off.sort_custom(func(a, b): return centre.distance_squared_to(a["at"]) < centre.distance_squared_to(b["at"]))
	# clear of the line at the top, the buttons on the right and the scale at the bottom
	var room := Rect2(mr.position + Vector2(V3Style.pt(8), V3Style.pt(40)), mr.size - Vector2(V3Style.pt(58), V3Style.pt(74)))
	for pl in _places():                      # and the way home, wherever he is
		if pl["id"] == "halden" and not mr.grow(-V3Style.pt(6)).has_point(_w2m(pl["at"])):
			off.push_front(pl)
	for e in off.slice(0, TAGS):
		var dir := (_w2m(e["at"]) - c).normalized()
		var s := Vector2(V3Style.caps_width(_tag_name(e), 10, 600) + V3Style.pt(40), V3Style.pt(28))
		var half := room.size * 0.5 - s * 0.5
		var k := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
		var r := Rect2(room.get_center() + dir * k - s * 0.5, s)
		for q in out:                             # two the same way: the further one moves along the edge
			if (q[1] as Rect2).grow(V3Style.pt(3)).intersects(r):
				r.position.y = q[1].position.y + (s.y + V3Style.pt(5)) * (1.0 if r.position.y >= q[1].position.y else -1.0)
				if not room.grow(1.0).encloses(r):
					r.position.y = q[1].position.y - (r.position.y - q[1].position.y)
		r.position = (r.position * V3Style.phys).round() / V3Style.phys if V3Style.phys > 0.0 else r.position      # (small letters lose a row between pixels)
		out.append([e, r, dir])
	return out


static func _tag_name(e: Dictionary) -> String:
	return "Halden" if e["id"] == "halden" else String(e["name"])


func _guide_to(id: String, nm: String) -> void:
	var t: String = _play().press("guide:" + id)
	hud.toast(t if t != "" else "Waypoint: " + nm)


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
	_free_kit_art()


## KIT's pictures (the insides, him, item art) live only while KIT is up: made on first draw, dropped on close or
## on leaving the tab (phone video memory budget)
func _free_kit_art() -> void:
	if AppBuild.on():                 # an installed app has the room: they stay, and KIT opens at once the next time
		return
	V3Interiors.clear()
	_him_cache.clear()
	_art.clear()


func has_news() -> bool:
	return _news


## the sheet's rectangle: bottom half upright, right half sideways
func sheet() -> Rect2:
	var vs: Vector2 = get_viewport_rect().size
	var m := V3Style.pt(8)
	var k := ease(open_t, -2.2)
	if vs.x > vs.y * 1.1:
		var w := vs.x * 0.5
		return Rect2(Vector2(vs.x - (w + m + hud.side) * k, m + hud.safe_top), Vector2(w, vs.y - m * 2 - hud.safe_top))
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


func scan_rect() -> Rect2:
	return V3Style.touch(_tabs()[-1][3])


## which scan lies under a finger: his own (the amber SCAN) or the beacon (SCAN HERE in a crewmate's orders)
func scan_id(p: Vector2) -> String:
	if scan_rect().has_point(p):
		return "device"
	for r in _rows:
		if r[1] == "crew_scan" and (r[0] as Rect2).has_point(p):
			return "shout"
	return ""


## the finger went on to something else (the choice of what to scan for)
func drop_touch(t: Dictionary) -> void:
	for i in hud._touch:
		if is_same(hud._touch[i], t):
			for d in [_tap_ok, _list_drag, _drag_key, _drag]:
				d.erase(i)


## what the last scans found: rough circles and sharp marks, each in its kind's colour; a tap on a sharp one reads it
func _draw_echoes(c, mr: Rect2) -> void:
	var gp = _play()
	_echo_at.clear()
	var shown: Array = []
	for e in gp.scan.charted():
		var left: float = V3Scan.KEEP_S - (gp.scan.clock - float(e["born"]))
		var al := clampf(left / 30.0, 0.0, 1.0)
		var col: Color = ScanKinds.of(e["kind"])["col"]
		var p := _w2m(e["pos"])
		if not e["sharp"]:
			if e.has("place"):
				continue                          # (its ring is one of the rough marks below)
			var rr: float = float(e["r"]) * mr.size.x / span
			if not mr.grow(rr).has_point(p):
				continue
			for q in range(0, 20, 2):
				c.draw_arc(p, maxf(rr, V3Style.pt(6)), TAU * q / 20.0, TAU * (q + 1) / 20.0, 4, V3Style.a(col, 0.85 * al), maxf(1.0, V3Style.pt(1.4)), true)
			if mr.has_point(p):
				V3Style.caps(c, p + Vector2(-V3Style.pt(10), V3Style.pt(4)), "?", 10, V3Style.a(col, al), HORIZONTAL_ALIGNMENT_CENTER, V3Style.pt(20), 700)
			continue
		if not mr.has_point(p) or shown.any(func(q): return q.distance_to(p) < V3Style.pt(12)):
			continue
		shown.append(p)
		_echo_at.append([e["key"], p])
		c.draw_circle(p, V3Style.pt(9), V3Style.a(V3Style.SMOKE, 0.9 * al))
		c.draw_arc(p, V3Style.pt(9), 0, TAU, 24, V3Style.a(col, al * (1.0 if int(e["read"]) == 0 else 0.5)), maxf(1.0, V3Style.pt(1.4)), true)
		V3Style.icon(c, e["icon"], p, 10, V3Style.a(col, al))
		if span / maxf(mr.size.x, 1.0) < 3.0:
			var at := p + Vector2(V3Style.pt(13), V3Style.pt(3))
			for o in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				V3Style.caps(c, at + o, e["name"], 10, V3Style.a(V3Style.SMOKE, 0.9 * al), HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
			V3Style.caps(c, at, e["name"], 10, V3Style.a(V3Style.TEXT, al), HORIZONTAL_ALIGNMENT_LEFT, -1, 600)


var _echo_at: Array = []              # [key, where on the map] of the sharp ones


func _map_rect() -> Rect2:
	return _body().grow_individual(0, -V3Style.pt(2), 0, -V3Style.pt(2))


# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	open_t = move_toward(open_t, 1.0 if _open else 0.0, delta * 5.5)
	visible = open_t > 0.0
	_look_t -= delta
	var w = _world()
	if w != null:
		waypoint = w.waypoint
		waypoint_name = w.waypoint_name
	elif _look_t <= 0.0 and main:
		_look_t = 0.5
		var p := _you()
		var r := 110.0
		if main.in_air():
			r = 180.0 + main.flight.alt * 1.6
		for pl in places:
			if not pl["known"] and p.distance_to(pl["at"]) < r * 0.9:
				_find(pl)
	if w == null and waypoint != null and _you().distance_to(waypoint) < 25.0 and not main.in_air():
		hud.toast("Arrived: " + (waypoint_name if waypoint_name != "" else "waypoint"))
		waypoint = null
		waypoint_name = ""
	if not visible:
		_map.visible = false
		return
	if follow:
		centre = _you()
	var on_map := tab == "map"
	_map.visible = on_map and not on_globe
	if globe != null:
		globe.show(on_map and on_globe)
		if on_map and on_globe:
			globe.step(delta, _map_rect(), _you(), _map_px(), not _drag.is_empty())
	if on_map and not on_globe:
		var mr := _map_rect()
		_map.position = mr.position
		_map.size = mr.size
		var aspect := mr.size.y / maxf(mr.size.x, 1.0)
		var v := Vector4(centre.x - span * 0.5, centre.y - span * aspect * 0.5, span, span * aspect)
		_mat.set_shader_parameter("view", v)
		_mat.set_shader_parameter("axes", Vector4(ValleyMap.EAST.x, ValleyMap.EAST.y, ValleyMap.NORTH.x, ValleyMap.NORTH.y))
		_mat.set_shader_parameter("size_px", mr.size)
		_mat.set_shader_parameter("px", _map_px())
		if main.get("land") != null:
			var lr: Rect2 = main.land.rect
			_mat.set_shader_parameter("charted", Vector4(lr.position.x, lr.position.y, lr.size.x, lr.size.y))
		_mat.set_shader_parameter("m_per_px", span / maxf(mr.size.x, 1.0))
	_front.queue_redraw()
	queue_redraw()


## one map pixel in game px
func _map_px() -> float:
	return maxf(1.0, round(V3Style.pt(1.5) * V3Style.phys)) / maxf(V3Style.phys, 0.001)


## closer (k > 1) or further out; past the flat map's end lies the globe, and near enough to it the flat map again
func _zoom(k: float) -> void:
	if on_globe:
		globe.zoom = maxf(1.0, globe.zoom * k)
		if globe.zoom > V3Globe.NEAR:
			_to_flat()
		return
	var want := span / k
	if globe != null and want > _span_max() * 1.02:
		_to_globe()
		return
	span = clampf(want, 150.0, _span_max())


func _to_globe() -> void:
	on_globe = true
	globe.at = globe.planet.lat_lon(centre.x, centre.y)
	globe.zoom = 1.0
	globe.follow = follow
	globe.spin = Vector2.ZERO


func _to_flat() -> void:
	on_globe = false
	span = _span_max()
	follow = globe.follow
	if not follow:
		centre = globe.planet.here_of(globe.at, _you())


func _you() -> Vector2:
	if main == null:
		return Vector2.ZERO
	if main.aloft.on:
		return Vector2(main.where().x, main.where().z)
	var n: Node3D = main.rig.target if main.rig and main.rig.target else main.captain
	return Vector2(n.global_position.x, n.global_position.z)


## the game's x, z were moved by d (Planet's jumps)
func shift(d: Vector2) -> void:
	centre += d
	_scan_at += d
	if _world() == null and waypoint != null:
		waypoint = (waypoint as Vector2) + d


func _find(pl: Dictionary) -> void:
	pl["known"] = true
	_news = true
	hud.toast("Found: " + pl["name"])


## the answer comes on the map: that tab, his own sheet, near enough to read what came back
func _show_scan(p: Vector2, r: float) -> void:
	if tab != "map":
		if tab == "kit":
			_free_kit_art()
		tab = "map"
		_sel = {}
	on_globe = false
	if span > r * 10.0:
		span = maxf(r * 6.0, 120.0)
		centre = p
	elif not _map_rect().grow(-V3Style.pt(30)).has_point(_w2m(p)):
		centre = p


func scan() -> void:
	var p := _you()
	var gp = _play()
	if gp != null and gp.world != null:
		if not signal_ok():
			hud.toast(V3Cave.NO_SIGNAL)
			return
		if not gp.scan.can(gp.scan.way()):
			hud.toast("The scanner is still charging.")
			return
		_scan_t = hud._t
		_scan_at = p
		_scan_r = gp.world.scan_reach()
		_show_scan(p, _scan_r)
		if gp.scan.kind == "ore":
			hud.light_up(p, _scan_r)
		var t: String = gp.press("scan")
		if t != "":
			gp.note(t)
		return
	if hud._t - _scan_t < 5.0:
		return
	_scan_t = hud._t
	_scan_at = p
	var r := V3World.SCAN_R
	var found := []
	for pl in places:
		if not pl["known"] and p.distance_to(pl["at"]) < r:
			pl["known"] = true
			found.append("%s, %d m %s" % [pl["name"], int(p.distance_to(pl["at"])), _dir_word(pl["at"] - p)])
	if found.is_empty():
		hud.toast("Scan: nothing new within %d m" % int(r))
	else:
		hud.toast("Scan: " + "; ".join(found), 4.5)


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
			_pinch = {"d": (_drag[ks[0]] as Vector2).distance_to(_drag[ks[1]])}
		if globe != null:
			globe.spin = Vector2.ZERO
			_drag_ms = Time.get_ticks_msec()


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
		_zoom(d / maxf(_pinch["d"], 1.0))
		_pinch["d"] = maxf(d, 1.0)
		return
	var last: Vector2 = _drag[i]
	if on_globe:
		if not _tap_ok.has(i):
			var ms := Time.get_ticks_msec()
			globe.drag(p - last, (ms - _drag_ms) / 1000.0)
			_drag_ms = ms
	elif p.distance_to(_tap_ok.get(i, p)) > V3Style.pt(10) or not _tap_ok.has(i):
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
	if V3Style.touch(_header_close()).has_point(p):
		close()
		return
	var tabs := _tabs()
	var tk := V3Style.pick(tabs.map(func(t): return t[3]), p)
	for t in ([tabs[tk]] if tk >= 0 else []):
		if true:
			if t[0] == "scan":
				if not hud.scans.tap("device", (t[3] as Rect2).get_center()):      # his very first asks what to scan for
					scan()
			else:
				if tab == "kit" and t[0] != "kit":
					_free_kit_art()
				tab = t[0]
				_sel = {}
			return
	if tab == "map":
		var mbs := _map_buttons()
		var mk := V3Style.pick(mbs.map(func(b): return b[1]), p)
		for b in ([mbs[mk]] if mk >= 0 else []):
			if true:
				match String(b[0]):
					"plus":
						_zoom(1.6)
					"minus":
						_zoom(1.0 / 1.6)
					"globe":
						if on_globe:
							_to_flat()
						else:
							_to_globe()
					"centre":
						follow = true
						if globe != null:
							globe.follow = true
					"clear":
						_set_waypoint(null, "")
					"jump":
						hud.tester.press("jump:way")
				return
		if _map_rect().has_point(p):
			_map_tap(p)
		return
	var rk := V3Style.pick(_rows.map(func(r): return r[0]), p)
	for r in ([_rows[rk]] if rk >= 0 else []):
		if true:
			_row(String(r[1]))
			return


func wheel(p: Vector2, dir: float) -> bool:
	if tab == "map" and _map_rect().has_point(p):
		_zoom(1.2 if dir > 0.0 else 1.0 / 1.2)
		return true
	return false


## how far the map zooms out: a little past the charted land (YOU > Map size)
func _span_max() -> float:
	if globe != null:
		return 60000.0
	return maxf(3200.0, main.land.rect.size.x * 1.15) if main.get("land") != null else 3200.0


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
	if on_globe:
		_globe_tap(p)
		return
	for t in _city_tags():
		if (t[1] as Rect2).grow(V3Style.pt(4)).has_point(p):
			_guide_to(t[0]["id"], t[0]["name"])
			return
	for e in _echo_at:
		if (e[1] as Vector2).distance_to(p) < V3Style.pt(18):
			close()
			hud.scans.tap_echo(e[0])
			return
	# a known place near the tap takes the waypoint (Guide me); otherwise the spot itself
	for pl in _places():
		if pl["known"] and _w2m(pl["at"]).distance_to(p) < V3Style.pt(20):
			var gp = _play()
			if gp != null and gp.world != null:
				_guide_to(pl["id"], pl["name"])
				return
			_set_waypoint(pl["at"], pl["name"])
			hud.toast("Waypoint: %s, %s" % [pl["name"], waypoint_line()])
			return
	if waypoint != null and _w2m(waypoint).distance_to(p) < V3Style.pt(16):
		_set_waypoint(null, "")
		return
	_set_waypoint(_m2w(p), "Waypoint")
	hud.toast("Waypoint set, " + waypoint_line())


func _globe_tap(p: Vector2) -> void:
	var pl := globe.planet
	if waypoint != null:
		var wp = globe.on_sheet(pl.lat_lon(waypoint.x, waypoint.y))
		if wp != null and (wp as Vector2).distance_to(p) < V3Style.pt(16):
			_set_waypoint(null, "")
			return
	var city := {}                            # the nearest city under the finger, its name counts too
	var cd := V3Style.pt(20)
	for e in _cities():
		var cp = globe.on_sheet(e["ll"])
		if cp == null:
			continue
		var d: float = 0.0 if _names.has(e["id"]) and (_names[e["id"]] as Rect2).grow(V3Style.pt(5)).has_point(p) else (cp as Vector2).distance_to(p)
		if d < cd:
			cd = d
			city = e
	if not city.is_empty():
		_guide_to(city["id"], city["name"])
		return
	var ll = globe.under(p)
	if ll == null:
		return
	var home := pl.home_at()
	var hp = globe.on_sheet(pl.lat_lon(home.x, home.y))
	if hp != null and (hp as Vector2).distance_to(p) < V3Style.pt(18):
		_set_waypoint(home + Vector2(108, -30), "Halden Flats")
	else:
		_set_waypoint(pl.here_of(ll, _you()), globe.land_name(ll))
	hud.toast("Waypoint: %s, %s" % [waypoint_name, waypoint_line()])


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
	if globe != null:
		out.append(["globe", Rect2(Vector2(x, mr.position.y + V3Style.pt(46) + (s + V3Style.pt(6)) * 3), Vector2(s, s))])
	if waypoint != null:
		out.append(["clear", Rect2(Vector2(x, mr.position.y + V3Style.pt(46) + (s + V3Style.pt(6)) * out.size()), Vector2(s, s))])
	var gp = _play()
	if waypoint != null and gp != null and gp.testing.on and main.get("city") == null:       # the test menu's jump, to the spot he tapped
		out.append(["jump", Rect2(mr.position + Vector2(V3Style.pt(8), V3Style.pt(38)), Vector2(V3Style.pt(130), V3Style.pt(34)))])
	return out


func _header_close() -> Rect2:
	var h := _header()
	var s := V3Style.pt(30)
	return Rect2(Vector2(h.end.x - s - V3Style.pt(8), h.position.y + (h.size.y - s) * 0.5), Vector2(s, s))


func _row(id: String) -> void:
	if id.begins_with("kitcell:") or id.begins_with("kitarea:") or id.begins_with("kitsel:") or id.begins_with("kitmove:") \
			or id.begins_with("kitslot:") or id.begins_with("kitworn:") or id.begins_with("kitbar:"):
		_kit_tap(id)
		return
	if id.begins_with("crewrow:") or id.begins_with("crewsay:"):
		_crew_tap(id)
		return
	if id == "crew_scan":
		for r in _rows:
			if r[1] == id:
				hud.scans.tap("shout", (r[0] as Rect2).get_center())
				break
		return
	if id.begins_with("u:"):
		main.ui_press(id.substr(2))
		return
	if id.begins_with("sq:"):
		main.ui_press(id)
		return
	if id.begins_with("p:"):
		main.ui_press(id)
		if id.begins_with("p:role_") or id.begins_with("p:crew:"):
			_say_last()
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
			var sc = _play().scan if _play() != null else null
			var cool: bool = sc != null and not sc.can(sc.way())
			c.draw_style_box(V3Style.box(V3Style.a(V3Style.AMBER_DOWN if cool else V3Style.AMBER, 1.0), Color(0, 0, 0, 0), 6), r)
			var lw := V3Style.caps_width("SCAN", 11, 600)
			var x0 := r.get_center().x - (lw + V3Style.pt(18)) * 0.5
			V3Style.icon(c, sc.info()["icon"] if sc != null else "scan", Vector2(x0 + V3Style.pt(5), r.get_center().y), 14, V3Style.SMOKE)
			V3Style.hold_mark(c, r.position + Vector2.ONE * V3Style.pt(14), V3Style.pt(14))
			V3Style.caps(c, Vector2(x0 + V3Style.pt(16), r.get_center().y + V3Style.pt(4.5)), "SCAN", 11, V3Style.SMOKE, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
			if sc != null:                         # his four charges, the one that is filling grows
				var bw := V3Style.pt(13)
				for i in ScanKinds.CHARGES:
					var br := Rect2(Vector2(r.get_center().x + (i - ScanKinds.CHARGES * 0.5) * (bw + V3Style.pt(3)) + V3Style.pt(1.5), r.end.y - V3Style.pt(8)), Vector2(bw, V3Style.pt(3)))
					c.draw_rect(br, V3Style.a(V3Style.SMOKE, 0.25))
					c.draw_rect(Rect2(br.position, Vector2(bw * clampf(sc.charge - i, 0.0, 1.0), br.size.y)), V3Style.SMOKE)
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


## an easy way from a to b for the map's dotted route: A* on a coarse grid round the straight line, cost = length plus
## steepness (from the ground's height) plus blocked ground (main._solid); cached until either end moves 8 m
var _way_key := Vector4(INF, 0, 0, 0)
var _way: Array = []


func _easy_way(a: Vector2, b: Vector2) -> Array:
	var key := Vector4(roundf(a.x / 8.0), roundf(a.y / 8.0), roundf(b.x / 8.0), roundf(b.y / 8.0))
	if key == _way_key:
		return _way
	_way_key = key
	_way = [a, b]
	var g = main.get("ground")
	if g == null or a.distance_to(b) < 12.0 or a.distance_to(b) > 12000.0:       # (that far he flies)
		return _way
	var dist := a.distance_to(b)
	var cell := clampf(dist / 22.0, 4.0, 40.0)
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * dist * 0.35
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * dist * 0.35
	var nx := mini(int((hi.x - lo.x) / cell) + 1, 40)
	var nz := mini(int((hi.y - lo.y) / cell) + 1, 40)
	var hts := PackedFloat32Array()
	hts.resize(nx * nz)
	var bad := PackedByteArray()
	bad.resize(nx * nz)
	for j in nz:
		for i in nx:
			var w := lo + Vector2(i, j) * cell
			var hh: float = g.height_at(w.x, w.y)
			hts[j * nx + i] = hh
			bad[j * nx + i] = 1 if main.has_method("_solid") and main._solid(Vector3(w.x, hh + 0.5, w.y)) else 0
	var s := Vector2i(clampi(int(round((a.x - lo.x) / cell)), 0, nx - 1), clampi(int(round((a.y - lo.y) / cell)), 0, nz - 1))
	var t := Vector2i(clampi(int(round((b.x - lo.x) / cell)), 0, nx - 1), clampi(int(round((b.y - lo.y) / cell)), 0, nz - 1))
	var cost := {s: 0.0}
	var came := {}
	var open := [[0.0, s]]
	var steps := 0
	while not open.is_empty() and steps < 4000:
		steps += 1
		var bi := 0
		for k in open.size():
			if open[k][0] < open[bi][0]:
				bi = k
		var cur: Vector2i = open[bi][1]
		open.remove_at(bi)
		if cur == t:
			break
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var nb: Vector2i = cur + dv
			if nb.x < 0 or nb.y < 0 or nb.x >= nx or nb.y >= nz:
				continue
			var len := cell * (1.4142 if dv.x != 0 and dv.y != 0 else 1.0)
			var climb := absf(hts[nb.y * nx + nb.x] - hts[cur.y * nx + cur.x]) / len
			var c2: float = cost[cur] + len * (1.0 + climb * climb * 40.0) + (len * 30.0 if bad[nb.y * nx + nb.x] == 1 and nb != t else 0.0)
			if not cost.has(nb) or c2 < cost[nb]:
				cost[nb] = c2
				came[nb] = cur
				open.append([c2 + Vector2(nb - t).length() * cell, nb])
	if not came.has(t):
		return _way
	var pts := [b]
	var q: Vector2i = came[t]
	while q != s:
		pts.push_front(lo + Vector2(q) * cell)
		q = came[q]
	pts.push_front(a)
	_way = pts
	return _way


func _draw_map(c: Control) -> void:
	var mr := _map_rect()
	c.draw_style_box(V3Style.box(Color(0, 0, 0, 0), V3Style.a(V3Style.HAIRLINE, 0.8), 4), mr)
	if on_globe:
		_draw_globe(c, mr)
		_draw_map_top(c, mr)
		return
	# the scan ring growing out from where he pinged
	var st: float = hud._t - _scan_t
	if st < 1.6:
		var rr := (st / 1.6) * _scan_r * mr.size.x / span
		c.draw_arc(_w2m(_scan_at), rr, 0, TAU, 64, V3Style.a(_play().scan.info()["col"] if _play() != null else V3Style.TEAL, 1.0 - st / 1.6), maxf(1.0, V3Style.pt(1.5)), true)
	# worn roads, as much of them as he has seen (the land itself is charted from orbit, all of it)
	if main.land != null and main.land.roads != null and _world() != null:
		var wd = _world()
		for r in main.land.roads.list:
			var k: int = r["k"]
			if k >= 2 and span > 5200.0 or k == 3 and span > 2600.0:      # far out only what wheels follow
				continue
			if r["wear"] < WayUse.SEEN:              # nobody goes that way (any more)
				continue
			var box: Rect2 = r["box"]                # nothing of it on this piece of map
			var on_map := Rect2(_w2m(box.position), Vector2.ZERO)
			for q in [box.end, Vector2(box.position.x, box.end.y), Vector2(box.end.x, box.position.y)]:
				on_map = on_map.expand(_w2m(q))
			if not mr.intersects(on_map):
				continue
			var pts: PackedVector2Array = r["pts"]
			var ink := V3Style.a(V3Style.TEXT, [0.46, 0.34, 0.30, 0.28][k] * clampf(0.35 + 0.65 * float(r["wear"]), 0.0, 1.1))
			var w := maxf(1.0, V3Style.pt([1.6, 1.1, 0.9, 0.8][k]))
			for i in pts.size() - 1:
				var a := _w2m(pts[i])
				var b := _w2m(pts[i + 1])
				if mr.has_point(a) and mr.has_point(b) and wd.seen_at(pts[i]):
					if k < 2:
						c.draw_line(a, b, ink, w, true)
					else:                            # paths broken, walking paths in dots
						c.draw_dashed_line(a, b, ink, w, V3Style.pt(4.0 if k == 2 else 1.6), true, true)
	# places he knows: icon, name to its right (skipped where it would sit on another name or on him)
	var taken: Array[Rect2] = [Rect2(_w2m(_you()) - Vector2.ONE * V3Style.pt(10), Vector2.ONE * V3Style.pt(20))]
	var tags := _city_tags()
	for t in tags:
		taken.append(t[1])
	var pls := _places()
	if span > 3400.0:                         # far out the big places come first, the small ones only where there is room
		pls.sort_custom(func(a, b): return _big(a) and not _big(b))
	for pl in pls:
		if not pl["known"]:
			continue
		var mp := _w2m(pl["at"])
		if span > 3400.0 and not _big(pl) and taken.any(func(q): return q.grow(V3Style.pt(4)).has_point(mp)):
			continue
		if not mr.grow(-V3Style.pt(6)).has_point(mp):
			continue
		# design system 12-24: bare white pins, a smoke edge instead of a disc
		var e1 := maxf(1.0, V3Style.pt(1))
		for o in [Vector2(e1, 0), Vector2(-e1, 0), Vector2(0, e1), Vector2(0, -e1)]:
			V3Style.icon(c, pl["icon"], mp + o, 14, V3Style.a(V3Style.SMOKE, 0.9))
		V3Style.icon(c, pl["icon"], mp, 14, V3Style.TEXT)
		if span < 2200.0 or (span > 3400.0 and (_big(pl) or span < 9000.0)):
			taken.append(Rect2(mp - Vector2.ONE * V3Style.pt(8), Vector2.ONE * V3Style.pt(16)))
			var nm: String = pl["name"]
			var lw := V3Style.caps_width(nm, 12, 600)
			var lr := Rect2(mp + Vector2(V3Style.pt(14), -V3Style.pt(7)), Vector2(lw + V3Style.pt(8), V3Style.pt(14)))
			if lr.end.x > mr.end.x - V3Style.pt(48):
				lr.position.x = mp.x - V3Style.pt(14) - lr.size.x
				if lr.position.x < mr.position.x + V3Style.pt(4):       # too long for that side: under its mark
					lr.position = Vector2(mr.position.x + V3Style.pt(4), mp.y + V3Style.pt(9))
			var clash := false
			for q in taken:
				if q.intersects(lr):
					clash = true
			if clash:                             # the other side of its mark, else a line lower
				var lf := Rect2(Vector2(mp.x - V3Style.pt(14) - lr.size.x, mp.y - V3Style.pt(7)), lr.size)
				if mr.encloses(lf) and not taken.any(func(q): return q.intersects(lf)):
					lr = lf
				else:
					lr.position.y += V3Style.pt(16)
				clash = false
				for q in taken:
					if q.intersects(lr):
						clash = true
			if not clash:
				taken.append(lr)
				var at := lr.position + Vector2(V3Style.pt(4), V3Style.pt(11))
				for o in [Vector2(e1, 0), Vector2(-e1, 0), Vector2(0, e1), Vector2(0, -e1)]:
					V3Style.caps(c, at + o, nm, 12, V3Style.a(V3Style.SMOKE, 0.9), HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
				V3Style.caps(c, at, nm, 12, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
	for t in tags:
		var tr: Rect2 = t[1]
		c.draw_style_box(V3Style.box(V3Style.a(V3Style.SMOKE, 0.9), V3Style.a(V3Style.HAIRLINE, 0.95), 5), tr)
		V3Style.icon(c, t[0].get("icon", "city"), tr.position + Vector2(V3Style.pt(13), tr.size.y * 0.5), 13, V3Style.TEXT)
		V3Style.caps(c, tr.position + Vector2(V3Style.pt(25), V3Style.pt(12)), _tag_name(t[0]), 10, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
		V3Style.text(c, tr.position + Vector2(V3Style.pt(25), V3Style.pt(23)), "%d km" % roundi(_you().distance_to(t[0]["at"]) / 1000.0), 9, V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
		var tip := Vector2(tr.end.x - V3Style.pt(9), tr.position.y + V3Style.pt(19))
		var td: Vector2 = t[2]
		var ts := Vector2(-td.y, td.x)
		c.draw_colored_polygon(PackedVector2Array([tip + td * V3Style.pt(5), tip - td * V3Style.pt(3) + ts * V3Style.pt(3.5), tip - td * V3Style.pt(3) - ts * V3Style.pt(3.5)]), V3Style.AMBER)
	# the rover and the parked ship
	if main.rover and is_instance_valid(main.rover):
		var rp := _w2m(Vector2(main.rover.global_position.x, main.rover.global_position.z))
		if mr.has_point(rp):
			V3Style.icon(c, "rover", rp, 13, V3Style.TEAL)
	if main.landed():
		var sp := _w2m(Vector2(main._ship_at.x, main._ship_at.z))
		if mr.has_point(sp) and sp.distance_to(_w2m(ValleyMap.PAD)) > V3Style.pt(6) or main._ship_at.length() > 5.0:
			if mr.has_point(sp):
				V3Style.icon(c, "ship", sp, 14, V3Style.TEAL)
	for e in main.fleet.standing():
		var op := _w2m(Vector2(e[0].x, e[0].z))
		if mr.has_point(op) and op.distance_to(_w2m(ValleyMap.PAD)) > V3Style.pt(6):
			V3Style.icon(c, "ship", op, 14, V3Style.TEAL)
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
		# Kaia's beacon scans (Grigor NOTE 12-25 15:53Z): the scanned circle and what it found, for about 5 minutes,
		# fading out over the last 30 s
		var nowms := Time.get_ticks_msec()
		var sc = w.get("scans")
		if sc is Array:
			for e in sc:
				var left := (int(e["until"]) - nowms) / 1000.0
				if left <= 0.0:
					continue
				var cpm := _w2m(e["pos"])
				var rr: float = (_w2m(e["pos"] + Vector2(float(e["r"]), 0)) - cpm).length()
				if mr.grow(rr).has_point(cpm):
					c.draw_arc(cpm, rr, 0, TAU, 48, V3Style.a(V3Style.TEAL, 0.35 * clampf(left / 30.0, 0.0, 1.0)), maxf(1.0, V3Style.pt(1)), true)
					if mr.has_point(cpm):
						V3Style.icon(c, "beacon", cpm, 11, V3Style.a(V3Style.TEAL, clampf(left / 30.0, 0.0, 1.0)))
		_draw_echoes(c, mr)
		# rough marks from rover scans: a dashed ring round roughly where, with Kaia's word for it
		var rgh = w.get("rough")
		if rgh is Dictionary:
			for k in rgh:
				var e: Dictionary = rgh[k]
				var cpm := _w2m(e["pos"])
				var rr: float = (_w2m(e["pos"] + Vector2(float(e["r"]), 0)) - cpm).length()
				if not mr.grow(rr).has_point(cpm):
					continue
				for q in 16:
					if q % 2 == 0:
						var a0 := TAU * q / 16.0
						c.draw_arc(cpm, rr, a0, a0 + TAU / 16.0, 4, V3Style.a(V3Style.AMBER, 0.7), maxf(1.0, V3Style.pt(1.2)), true)
				if mr.has_point(cpm):
					V3Style.caps(c, cpm + Vector2(-V3Style.pt(40), -rr - V3Style.pt(4)), String(e["name"]).to_upper(), 7, V3Style.a(V3Style.AMBER, 0.85), HORIZONTAL_ALIGNMENT_CENTER, V3Style.pt(80), 600)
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
		# the way there bends round rock and steep ground (design system 12-24): dots along an easy-slope route
		var way: Array = _easy_way(_you(), waypoint)
		var acc := 0.0
		var step := V3Style.pt(7)
		for k in range(1, way.size()):
			var a0 := _w2m(way[k - 1])
			var a1 := _w2m(way[k])
			var seg := a1 - a0
			var sl := seg.length()
			var t := step - acc
			while t < sl:
				var q := a0 + seg * (t / sl)
				if mr.has_point(q) and q.distance_to(wp) > V3Style.pt(8):
					c.draw_rect(Rect2(q - Vector2.ONE * V3Style.pt(1.2), Vector2.ONE * V3Style.pt(2.4)), V3Style.AMBER)
				t += step
			acc = sl - (t - step)
		if mr.has_point(wp):
			_diamond(c, wp, V3Style.pt(8), V3Style.AMBER, false)
			c.draw_circle(wp, V3Style.pt(1.8), V3Style.AMBER)
	_you_mark(c, you)
	# compass + scale bar (as on the sheet)
	# full compass (design system 12-24): a ring, N E S W, a pointer to north
	var cp := Vector2(mr.end.x - V3Style.pt(84), mr.position.y + V3Style.pt(34))
	var cr := V3Style.pt(17)
	c.draw_circle(cp, cr + V3Style.pt(9), V3Style.a(V3Style.SMOKE, 0.7))
	c.draw_arc(cp, cr, 0, TAU, 40, V3Style.a(V3Style.HAIRLINE, 1.0), maxf(1.0, V3Style.pt(1)), true)
	for i in 8:
		var an := TAU * i / 8.0
		var dv := Vector2(sin(an), -cos(an))
		c.draw_line(cp + dv * (cr - V3Style.pt(3 if i % 2 == 1 else 5)), cp + dv * cr, V3Style.TEXT, maxf(1.0, V3Style.pt(1)))
	c.draw_colored_polygon(PackedVector2Array([cp + Vector2(0, -cr + V3Style.pt(5)), cp + Vector2(V3Style.pt(3), 0), cp + Vector2(-V3Style.pt(3), 0)]), V3Style.TEXT)
	c.draw_colored_polygon(PackedVector2Array([cp + Vector2(0, cr - V3Style.pt(5)), cp + Vector2(V3Style.pt(3), 0), cp + Vector2(-V3Style.pt(3), 0)]), V3Style.a(V3Style.HAIRLINE, 1.0))
	for l in [["N", Vector2(0, -1)], ["E", Vector2(1, 0)], ["S", Vector2(0, 1)], ["W", Vector2(-1, 0)]]:
		var lp: Vector2 = cp + (l[1] as Vector2) * (cr + V3Style.pt(6))
		V3Style.caps(c, lp + Vector2(-V3Style.pt(10), V3Style.pt(3.5)), l[0], 10, V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, V3Style.pt(20), 700)
	var m_per := span / mr.size.x
	var want := V3Style.pt(70) * m_per
	var nice := 50.0
	for v in [50.0, 100.0, 200.0, 250.0, 500.0, 1000.0, 2000.0, 5000.0, 10000.0, 20000.0]:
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
	_draw_map_top(c, mr)


func _you_mark(c: Control, you: Vector2) -> void:
	# you: an amber arrow along your facing (the ship's nose in flight)
	var f: Vector2 = main.captain.facing if not main.in_air() else Vector2(cos(main.core.h), -sin(main.core.h)) if main.core else Vector2(0, -1)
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


## a pin with a dark edge, and its name beside it
var _names := {}                  # what lies on the globe now: id -> its name on the sheet, id_pin -> its mark
func _pin(c: Control, p: Vector2, icon: String, nm: String, col: Color, id := "") -> void:
	var e1 := maxf(1.0, V3Style.pt(1))
	var ed := [Vector2(e1, 0), Vector2(-e1, 0), Vector2(0, e1), Vector2(0, -e1)]
	for o in ed:
		V3Style.icon(c, icon, p + o, 14, V3Style.a(V3Style.SMOKE, 0.9))
	V3Style.icon(c, icon, p, 14, col)
	var at := p + Vector2(V3Style.pt(12), V3Style.pt(4))
	var nw := V3Style.caps_width(nm, 12, 600)
	var left := at.x + nw > _map_rect().end.x - V3Style.pt(48)
	var nr := Rect2()
	for go in 4:                              # right, left, under, over: the first side that is free
		var side: int = [1, 0, 2, 3][go] if left else go
		at = p + [Vector2(V3Style.pt(12), V3Style.pt(4)), Vector2(-V3Style.pt(12) - nw, V3Style.pt(4)), Vector2(-nw * 0.5, V3Style.pt(20)), Vector2(-nw * 0.5, -V3Style.pt(12))][side]
		nr = Rect2(at - Vector2(V3Style.pt(2), V3Style.pt(10)), Vector2(nw + V3Style.pt(4), V3Style.pt(13)))
		if _map_rect().encloses(nr) and not _names.values().any(func(q): return q.intersects(nr)):
			break
	_names[id] = nr
	_names[id + "_pin"] = Rect2(p - Vector2.ONE * V3Style.pt(8), Vector2.ONE * V3Style.pt(16))
	for o in ed:
		V3Style.caps(c, at + o, nm, 12, V3Style.a(V3Style.SMOKE, 0.9), HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
	V3Style.caps(c, at, nm, 12, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)


func _draw_globe(c: Control, mr: Rect2) -> void:
	var pl := globe.planet
	var home := pl.home_at()
	var hl := pl.lat_lon(home.x, home.y)
	var you := _you()
	var yl := pl.lat_lon(you.x, you.y)
	var hp = globe.on_sheet(hl)
	var yp = globe.on_sheet(yl)
	_names = {}
	if yp != null:
		_names["you"] = Rect2(yp - Vector2.ONE * V3Style.pt(8), Vector2.ONE * V3Style.pt(16))
	var pins := []                            # the marks first, so that no name lies on another city
	for e in _cities():
		var cp = globe.on_sheet(e["ll"])
		if cp != null:
			pins.append([cp, e])
			_names[e["id"] + "_pin"] = Rect2(cp - Vector2.ONE * V3Style.pt(8), Vector2.ONE * V3Style.pt(16))
	if hp != null:
		_pin(c, hp, "town", "Halden", V3Style.TEXT, "halden")
	for q in pins:
		_names.erase(q[1]["id"] + "_pin")
		_pin(c, q[0], "city", q[1]["name"], V3Style.TEXT, q[1]["id"])
	for e in (_world().sights if _world() != null else []):        # the great wonders he has found
		var wp = globe.on_sheet(e["ll"]) if e["kind"] == "wonder" else null
		if wp != null:
			_pin(c, wp, "peak", e["name"], V3Style.TEXT, e["id"])
	if main.landed():
		var sp = globe.on_sheet(pl.lat_lon(main._ship_at.x, main._ship_at.z))
		if sp != null and (hp == null or (sp as Vector2).distance_to(hp) > V3Style.pt(16)):
			V3Style.icon(c, "ship", sp, 14, V3Style.TEAL)
	for e in main.fleet.standing():
		var op = globe.on_sheet(pl.lat_lon(e[0].x, e[0].z))
		if op != null and (hp == null or (op as Vector2).distance_to(hp) > V3Style.pt(16)):
			V3Style.icon(c, "ship", op, 14, V3Style.TEAL)
	if waypoint != null:
		# the way there in dots, over the ball
		for i in range(1, 40):
			var q := you.lerp(waypoint, i / 40.0)
			var d = globe.on_sheet(pl.lat_lon(q.x, q.y))
			if d != null:
				c.draw_rect(Rect2(d - Vector2.ONE * V3Style.pt(0.9), Vector2.ONE * V3Style.pt(1.8)), V3Style.a(V3Style.AMBER, 0.85))
		var wp = globe.on_sheet(pl.lat_lon(waypoint.x, waypoint.y))
		if wp != null:
			_diamond(c, wp, V3Style.pt(8), V3Style.AMBER, false)
			c.draw_circle(wp, V3Style.pt(1.8), V3Style.AMBER)
	if yp != null:
		_you_mark(c, yp)
	# what lies in the middle, how far from home
	var mid := globe.at if not globe.follow else yl
	var far := pl.here_of(mid, home).distance_to(home) / 1000.0       # as she flies, the same as the waypoint says
	var line := globe.land_name(mid) if far > 12.0 else "Halden Flats"
	for e in _cities():
		if pl.here_of(e["ll"], pl.here_of(mid)).distance_to(pl.here_of(mid)) < 9000.0:
			line = "%s, %s" % [e["name"], e["what"]]
	var sub := "%d km from Halden" % int(far) if far > 12.0 else "Home"
	V3Style.caps(c, Vector2(mr.position.x + V3Style.pt(10), mr.end.y - V3Style.pt(22)), line, 11, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
	V3Style.text(c, Vector2(mr.position.x + V3Style.pt(10), mr.end.y - V3Style.pt(9)), sub, 10, V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)


## no signal, the buttons and the waypoint's chip: the same on the flat map and the globe
func _draw_map_top(c: Control, mr: Rect2) -> void:
	# under rock: no fix, no map (Grigor: no cave map); the last picture greys out
	if not signal_ok():
		c.draw_rect(mr, Color(0.06, 0.065, 0.075, 0.82))
		V3Style.icon(c, "ping", mr.get_center() - Vector2(0, V3Style.pt(14)), 20, V3Style.DIM_TEXT)
		V3Style.caps(c, Vector2(mr.position.x, mr.get_center().y + V3Style.pt(14)), V3Cave.NO_SIGNAL, 10, V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, mr.size.x, 600)
		return
	# map buttons
	for b in _map_buttons():
		var r: Rect2 = b[1]
		if b[0] == "jump":
			c.draw_style_box(V3Style.box(V3Style.AMBER, Color(0, 0, 0, 0), 6), r)
			V3Style.icon(c, "wrench", r.position + Vector2(V3Style.pt(18), r.size.y * 0.5), 13, V3Style.SMOKE)
			V3Style.caps(c, Vector2(r.position.x + V3Style.pt(32), r.get_center().y + V3Style.pt(4.5)), "Jump here", 12, V3Style.SMOKE, HORIZONTAL_ALIGNMENT_LEFT, -1, 650)
			continue
		c.draw_style_box(V3Style.box(V3Style.a(V3Style.SMOKE, 0.88), V3Style.a(V3Style.HAIRLINE, 0.95), 6), r)
		var ic: String = {"plus": "plus", "minus": "minus", "centre": "centre", "clear": "close", "globe": "map" if on_globe else "globe"}[b[0]]
		V3Style.icon(c, ic, r.get_center(), 13, V3Style.AMBER if (b[0] == "centre" and (globe.follow if on_globe else follow)) else V3Style.TEXT)
	# top-left chip: what the waypoint is
	if waypoint != null:
		var t := (waypoint_name + "  " if waypoint_name != "" else "") + waypoint_line()
		var tw := V3Style.caps_width(t, 8.5, 600) + V3Style.pt(30)
		var r2 := Rect2(mr.position + Vector2(V3Style.pt(8), V3Style.pt(8)), Vector2(tw, V3Style.pt(24)))
		c.draw_style_box(V3Style.box(V3Style.a(V3Style.SMOKE, 0.9), V3Style.a(V3Style.AMBER, 0.9), 5), r2)
		_diamond(c, r2.position + Vector2(V3Style.pt(12), r2.size.y * 0.5), V3Style.pt(4.5), V3Style.AMBER)
		V3Style.caps(c, r2.position + Vector2(V3Style.pt(22), r2.size.y * 0.5 + V3Style.pt(3.5)), t, 8.5, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
	else:
		V3Style.caps(c, mr.position + Vector2(V3Style.pt(10), V3Style.pt(18)), "Drag to spin, tap to set a waypoint" if on_globe else "Tap the map to set a waypoint", 7.5, V3Style.a(V3Style.TEXT, 0.7))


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
	# the content shrank (things moved out): do not leave it scrolled past its end
	var room := maxf(0.0, float(_content[key]) - _body().size.y + V3Style.pt(10))
	if float(_scroll.get(key, 0.0)) > room:
		_scroll[key] = room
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
	var pl = _play()
	# tap a crewmate: their orders open under them, by radio (Grigor 12-22 20:57Z: "when I select crew, I should be able
	# to give them orders from there"): the plain orders as chips, then what their skills let them do
	for m in crew:
		var n := String(m.get("id", "")).trim_prefix("radio_")
		var open := n == crew_open
		var sub := String(m.get("sub", ""))
		if pl != null and pl.get("roles") != null and pl.roles.role_of(n) != "":
			var bits := sub.split(" · ")
			sub = pl.roles.role_of(n) + (" · " + bits[-1] if bits.size() > 1 else "")
		_list_row(c, Rect2(Vector2(b.position.x, y), Vector2(b.size.x, V3Style.pt(44))), m.get("icon", "you"), m["name"], m.get("value", ""), "crewrow:" + n, V3Style.AMBER if open else V3Style.TEAL, sub)
		y += V3Style.pt(50)
		if open and pl != null:
			y = _crew_orders(c, y, n, pl)
	y = _section(c, y, "Crew orders")
	for it in pl.crew.self_items():
		_list_row(c, Rect2(Vector2(b.position.x, y), Vector2(b.size.x, _row_h())), main._icon_for(String(it[1])), String(it[0]), "", "p:" + String(it[1]))
		y += _row_h() + V3Style.pt(5)
	y = _section(c, y, "Aboard the ship")
	for r in pl.crew.roster():
		if not pl.crew.home.has(String(r["name"])):
			continue
		var an := String(r["name"])
		_list_row(c, Rect2(Vector2(b.position.x, y), Vector2(b.size.x, V3Style.pt(40))), "person", an, "", "crewrow:" + an, V3Style.AMBER if an == crew_open else V3Style.TEXT, r["role"])
		y += V3Style.pt(45)
		if an == crew_open:
			y = _crew_orders(c, y, an, pl)
	y = _section(c, y, main.sk.title)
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
		y = _para(c, y, "Repairs and cleaning at her ramp." if main.sk.systems.is_empty() else "Repairs are done aboard, at each system's own mark.", V3Style.DIM_TEXT, 9.5)
	_done(y)


var crew_open := ""                  # CREW: whose orders are open under their row


## the chips under one crewmate's row: TALK, the plain orders, and what fits them now
func crew_chips(n: String, pl) -> Array:
	var chips := []
	if pl.crew.home.has(n):
		# aboard, not with him (Grigor 12-31: the squad is whoever he says comes with him)
		chips = [["COME WITH ME", "p:crew_join:" + n, false]]
		if n == "Ines" and not main.ines_chips().is_empty():
			chips += main.ines_chips()
		elif n == "Tomas":
			chips.append(["SHIP REPORT", "crewsay:Tomas", false])
	elif pl.crew.members().has(n):
		var o: String = String(pl.crew.orders.get(n, ""))
		chips = [["FOLLOW", "p:crew:follow:" + n, o == "follow"], ["HOLD", "p:crew:hold:" + n, o == "hold"],
			["COME", "p:crew:come:" + n, o == "come"], ["TO SHIP", "p:crew:ship:" + n, o == "ship"]]
		if hud.squad != null:
			# every stance as its own chip, the current one lit (Grigor NOTE 12-25 19:48Z: no cycling)
			var cur := String(pl.crew.stance_of.get(n, "relaxed"))
			if n == "Kaia":
				chips.append(["SCAN HERE", "crew_scan", String(pl.crew._then.get(n, "")) == "scan"])      # her beacon, by him
			for v in hud.squad.STANCES:
				chips.append([{"relaxed": "RELAX"}.get(v, v.to_upper()), "sq:crew_stance:%s:%s" % [n, v], v == cur])
	elif n == "Ines" and not main.ines_chips().is_empty():
		chips = main.ines_chips()
	elif n == "Tomas":
		chips = [["SHIP REPORT", "crewsay:Tomas", false]]
	# Grigor 12-31: "more orders to basically all the crews through the watch ... related to what they are doing, or how we
	# start conversations": TALK first (on the radio, wherever they are), then what fits them now
	chips.push_front(["TALK", "u:crew_radio:" + n, false])
	if pl.crew.home.has(n) and n == "Ines" and main.flight.phase != "air" and main.aboard_parked:
		chips.append(["FLY TO MARKER", "u:ines_go", main.ines_trip])
	if pl.crew.home.has(n) and n == "Ines":
		chips.append(["PLOT THE WAY", "p:role_nav", false])
	if pl.get("care") != null:
		for it in pl.care.items(n):                # maintenance and checkups (V3ShipCare)
			chips.append([it[0], "p:" + String(it[1]), false])
	if n == "Rook":
		# Grigor 12-31: the rover in and out of the Brask's hold, with him or not
		if main.rook_park_ok("in"):
			chips.append(["ROVER ABOARD", "u:rook_park_in", false])
		elif main.rook_park_ok("out"):
			chips.append(["ROVER OUT", "u:rook_park_out", false])
	return chips


## one crewmate's orders under their row: chips for the plain orders (away team), rows for their own skills
func _crew_orders(c: Control, y: float, n: String, pl) -> float:
	var b := _body()
	var x := b.position.x + V3Style.pt(14)
	var chips := crew_chips(n, pl)
	for ch in chips:
		var tw := V3Style.caps_width(String(ch[0]), 8, 600) + V3Style.pt(18)
		if x + tw > b.end.x:
			x = b.position.x + V3Style.pt(14)
			y += V3Style.pt(30)
		var r := Rect2(Vector2(x, y), Vector2(tw, V3Style.pt(26)))
		if _vis(r):
			c.draw_style_box(V3Style.box(V3Style.a(V3Style.AMBER if ch[2] else V3Style.GLASS, 0.9 if ch[2] else 0.5), V3Style.a(V3Style.HAIRLINE, 0.8), 5), r)
			V3Style.caps(c, r.position + Vector2(V3Style.pt(9), V3Style.pt(16.5)), String(ch[0]), 8, V3Style.SMOKE if ch[2] else V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
			_rows.append([r, String(ch[1])])
		x += tw + V3Style.pt(6)
	if not chips.is_empty():
		y += V3Style.pt(32)
	var info: Dictionary = pl.roles.info(n) if pl.get("roles") != null else {}
	var acts: Array = pl.roles.items_for(n) if pl.get("roles") != null and pl.crew.members().has(n) else []
	for it in acts:
		var rr := Rect2(Vector2(b.position.x + V3Style.pt(14), y), Vector2(b.size.x - V3Style.pt(14), V3Style.pt(36)))
		if _vis(rr):
			_list_row(c, rr, "crew", String(it[0]).capitalize(), "", "p:" + String(it[1]), V3Style.AMBER if it[2] else V3Style.TEXT)
		y += V3Style.pt(41)
	if not info.is_empty():
		y = _para(c, y, "%s: %s" % [String(info["role"]), String(info["does"])], V3Style.DIM_TEXT, 9, V3Style.pt(14))
	return y + V3Style.pt(4)


func _crew_tap(id: String) -> void:
	if id.begins_with("crewrow:"):
		var n := id.trim_prefix("crewrow:")
		crew_open = "" if crew_open == n else n
		return
	if id.begins_with("crewsay:"):
		var pl = _play()
		var worst := {}
		for part in pl.ship_report():
			if worst.is_empty() or float(part.get("value", 1.0)) < float(worst.get("value", 1.0)):
				worst = part
		var t := "All good down here, Captain." if worst.is_empty() or float(worst.get("value", 1.0)) > 0.8 else \
			"The %s is at %d%%. I'd see to it." % [String(worst.get("name", "ship")).to_lower(), roundi(float(worst.get("value", 1.0)) * 100.0)]
		hud.toast("Tomas: " + t, 3.5)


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
		var said_city := false
		var said_sight := false
		for pkn in places_known:
			if pkn["kind"] == "city" and not said_city:
				said_city = true
				y = _section(c, y, "Large cities · tap to be guided")
			if pkn["kind"] in ["wonder", "sight"] and not said_sight:
				said_sight = true
				y = _section(c, y, "Natural sights · tap to be guided")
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
			var col: Color = {"friendly": V3Style.TEAL, "hostile": V3Style.DANGER, "wary": V3Style.AMBER}.get(String(f["view"]), V3Style.TEXT)
			_list_row(c, Rect2(Vector2(b.position.x, y), Vector2(b.size.x, V3Style.pt(40))), "danger" if f["view"] == "hostile" else "town", String(f["name"]), String(f["view"]).capitalize(), "", col, String(f["text"]))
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
	"sealant": "wrench", "ammo": "mag", "sidearm": "pistol", "meal": "eat", "forage": "eat", "sample": "box", "scrap": "box",
	"patch": "bolt", "coil": "bolt", "seal": "bolt", "filter": "bolt", "battery": "battery", "coolant": "fan", "clamp": "settings", "fuse": "bolt", "tyre": "drive", "belt": "settings", "o2can": "oxygen", "cell": "bolt", "cell_flat": "bolt", "stew": "eat", "survey": "box", "tablet": "box"}


func _kit_other(inv: Dictionary) -> String:
	var keys: Array = (inv["stores"] as Dictionary).keys().filter(func(k): return k != "pack")
	if keys.is_empty() or kit_focus == "me":
		return ""
	var want := kit_focus
	if want == "brask" or want == "gear":
		want = "brask_supplies"
	elif want == "rover":
		want = "rover_box"
	if want in keys:
		return want
	return keys[0]


## one art pixel of the insides, in game px (the game's own pixel size on the sheet)
func _apx() -> int:
	return maxi(2, int(round(V3Style.pt(1.25))))


## KIT, look A "inside the thing" (Grigor 12-22 06:23Z + pick 06:52Z). Two views:
## - just him (nothing in reach, or the ME chip): him on the left with what he wears and carries, his body under him,
##   the pack (canvas) on the right; items move both ways (EQUIP / TO PACK).
## - at a store: the store's own inside on TOP (crate planks, hold deck plates, rover bin, locker), his pack BELOW.
## Every grid still shows the store's real spaces; a two-space item spans two.
func _draw_kit(c: Control) -> void:
	_clip = Rect2()
	_skey = ""
	_fields = {}
	if c.texture_repeat != CanvasItem.TEXTURE_REPEAT_ENABLED:
		c.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var full := _body()
	var pl = _play()
	if pl == null:
		_para(c, _top() + V3Style.pt(10), "Starting kit: torch, water, med kit.", V3Style.DIM_TEXT)
		return
	var inv: Dictionary = pl.inventory()
	var other := _kit_other(inv)
	if not _sel.is_empty() and not _sel_ok(inv, other):
		_sel = {}
	var bar_h := V3Style.pt(46) if not _sel.is_empty() else 0.0
	var area := Rect2(full.position, full.size - Vector2(0, bar_h))
	# store chips (only when something is in reach): ME, then each store
	var keys: Array = (inv["stores"] as Dictionary).keys().filter(func(k): return k != "pack")
	if not keys.is_empty():
		var y0 := area.position.y + V3Style.pt(2)
		var x := area.position.x
		var chips := [["me", "ME"]]
		for k in keys:
			chips.append([k, {"brask_supplies": "SUPPLIES", "brask_locker": "LOCKER", "brask_hold": "HOLD", "rover_box": "ROVER BOX", "odile": "ODILE"}.get(k, String(inv["stores"][k]["title"]))])
		for ch in chips:
			var on: bool = (ch[0] == "me" and other == "") or ch[0] == other
			var tw := V3Style.caps_width(String(ch[1]), 8, 600) + V3Style.pt(18)
			if x + tw > area.end.x:
				break
			var r := Rect2(Vector2(x, y0), Vector2(tw, V3Style.pt(24)))
			c.draw_style_box(V3Style.box(V3Style.a(V3Style.AMBER if on else V3Style.GLASS, 0.9 if on else 0.45), V3Style.a(V3Style.HAIRLINE, 0.8), 5), r)
			V3Style.caps(c, r.position + Vector2(V3Style.pt(9), V3Style.pt(15.5)), String(ch[1]), 8, V3Style.SMOKE if on else V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
			_rows.append([r, "kitsel:" + String(ch[0])])
			x += tw + V3Style.pt(6)
		area = Rect2(Vector2(area.position.x, y0 + V3Style.pt(30)), Vector2(area.size.x, area.end.y - y0 - V3Style.pt(30)))
	if other == "":
		_draw_kit_me(c, inv, area)
	else:
		_draw_kit_store(c, inv, area, other)
	_clip = Rect2()
	_skey = ""
	if not _sel.is_empty():
		_draw_kit_bar(c, inv, full, other)


func _sel_ok(inv: Dictionary, other: String) -> bool:
	match String(_sel.get("store", "")):
		"on":
			return String(inv["on"].get(_sel["slot"], {}).get("id", "")) == String(_sel["id"])
		"pack":
			pass
		_:
			if _sel["store"] != other:
				return false
	for it in inv["stores"].get(_sel["store"], {}).get("items", []):
		if it["id"] == _sel["id"]:
			return true
	return false


# ------------------------------------------------------------------ just him
func _draw_kit_me(c: Control, inv: Dictionary, area: Rect2) -> void:
	var gap := V3Style.pt(8)
	var lw := floorf(area.size.x * 0.45)
	_draw_him(c, inv, Rect2(area.position, Vector2(lw, area.size.y)))
	var pr := Rect2(Vector2(area.position.x + lw + gap, area.position.y), Vector2(area.size.x - lw - gap, area.size.y))
	_pack_panel(c, inv, pr, 4, false, "kit_me")


## suits go on in three steps (Grigor 12-22 22:10Z): helmet, torso, legs. Gloves come with the torso, boots with the legs.
const GEAR_L := ["helmet", "top", "legs"]
const GEAR_R := ["", "armour", ""]
const CARRY := ["hand", "belt1", "belt2", "sling"]


## him, front on, what he wears either side, what he carries on his body under, then his body (bars, load, air)
func _draw_him(c: Control, inv: Dictionary, r: Rect2) -> void:
	var x := r.position.x
	var w := r.size.x
	var y := r.position.y
	V3Style.caps(c, Vector2(x + V3Style.pt(2), y + V3Style.pt(12)), "YOU", 9.5, V3Style.AMBER, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
	var sealed: bool = inv.get("sealed", false)
	V3Style.caps(c, Vector2(x, y + V3Style.pt(12)), "SEALED" if sealed else "OPEN AIR", 7, V3Style.TEAL if sealed else V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_RIGHT, w - V3Style.pt(2), 600)
	y += V3Style.pt(20)
	var s := V3Style.pt(34)
	var g := V3Style.pt(5)
	var h := s * 3 + g * 2
	var stage := Rect2(Vector2(x, y), Vector2(w, h))
	c.draw_style_box(V3Style.box(V3Style.a(V3Style.GLASS, 0.22), Color(0, 0, 0, 0), 6), stage)
	var mid := Rect2(Vector2(x + s + g, y), Vector2(w - (s + g) * 2, h))
	var t := _him_tex(h - V3Style.pt(8))
	if t != null:
		var ts := Vector2(t.get_width(), t.get_height())
		# his shadow on the floor, then him standing on it
		var fy := mid.end.y - V3Style.pt(5)
		c.draw_set_transform(Vector2(mid.get_center().x, fy), 0.0, Vector2(1.0, 0.28))
		c.draw_circle(Vector2.ZERO, ts.x * 0.45, Color(0, 0, 0, 0.35))
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		c.draw_texture(t, Vector2(round(mid.get_center().x - ts.x * 0.5), round(fy - ts.y + V3Style.pt(2))))
	var worn: Dictionary = inv["worn"]
	for side in 2:
		var list: Array = GEAR_L if side == 0 else GEAR_R
		for i in 3:
			var sl: String = list[i]
			if sl == "":
				continue
			var sr := Rect2(Vector2(x if side == 0 else r.end.x - s, y + i * (s + g)), Vector2(s, s))
			_gear_slot(c, sr, sl, worn.get(sl, {}))
			_rows.append([sr, "kitworn:" + sl])
	y += h + V3Style.pt(8)
	V3Style.caps(c, Vector2(x + V3Style.pt(2), y + V3Style.pt(9)), "ON YOUR BODY", 7, V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
	y += V3Style.pt(14)
	var u := (w - g * 3) / 5.0
	var cx := x
	for sl in CARRY:
		var e: Dictionary = inv["on"][sl]
		var cw: float = u * int(e["size"]) + (g if int(e["size"]) > 1 else 0.0)
		var cr := Rect2(Vector2(cx, y), Vector2(cw, u))
		_carry_slot(c, cr, sl, e)
		_rows.append([cr, "kitslot:" + sl])
		cx += cw + g
	y += u + V3Style.pt(10)
	# his body, under him
	var pl = _play()
	var st: Dictionary = pl.body_status() if pl != null and pl.has_method("body_status") else {}
	var bars := [["health", "HEALTH", st.get("health", 1.0), _health_col(float(st.get("health", 1.0)))], ["drink", "WATER", st.get("water", 1.0), V3Style.TEAL],
		["eat", "FOOD", st.get("food", 1.0), V3Style.AMBER], ["rest", "REST", st.get("rest", 1.0), V3Style.TEXT]]
	for e in bars:
		var br := Rect2(Vector2(x, y), Vector2(w, V3Style.pt(18)))
		V3Style.icon(c, e[0], br.position + Vector2(V3Style.pt(7), br.size.y * 0.5), 10, e[3])
		V3Style.caps(c, Vector2(x + V3Style.pt(16), br.get_center().y + V3Style.pt(3)), e[1], 7, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
		var n := 10
		var x0 := x + w * 0.42
		var sw := (r.end.x - x0) / n
		var lit := int(round(clampf(float(e[2]), 0.0, 1.0) * n))
		for k in n:
			c.draw_rect(Rect2(Vector2(x0 + sw * k, br.get_center().y - V3Style.pt(3.5)), Vector2(sw - maxf(1.0, V3Style.pt(1.5)), V3Style.pt(7))), e[3] if k < lit else V3Style.a(V3Style.HAIRLINE, 0.6))
		y += V3Style.pt(20)
	y += V3Style.pt(4)
	var lines := ["%.1f KG · PACE %d%%" % [float(inv["carried_kg"]), int(round(float(inv["speed"]) * 100.0))]]
	var air := "AIR %d °C" % int(round(float(st.get("temp", 20.0))))
	if String(st.get("injury", "")) != "":
		air += " · %s HURT" % String(st["injury"]).to_upper()
	lines.append(air)
	if not inv["can_run"]:
		lines.append("TOO HEAVY TO RUN")
	for i in lines.size():
		var col := V3Style.AMBER if lines[i] == "TOO HEAVY TO RUN" else V3Style.DIM_TEXT
		V3Style.caps(c, Vector2(x + V3Style.pt(2), y + V3Style.pt(9)), lines[i], 7, col, HORIZONTAL_ALIGNMENT_LEFT, w, 600)
		y += V3Style.pt(13)


var _him_cache := {}
## the captain's front-facing standing frame, scaled up by whole pixels (stays crisp), in what he has on now
func _him_tex(tall: float) -> Texture2D:
	var o := ""
	if main != null and main.get("captain") != null and main.captain.get("outfit") != null:
		o = String(main.captain.outfit)
		if main.captain.has_meta("outfit"):
			o = String(main.captain.get_meta("outfit"))
	var key := "%s:%d" % [o, int(tall)]
	if _him_cache.has(key):
		return _him_cache[key]
	var dir := "res://people/captain/" + ("" if o == "" else o + "/")
	if not ResourceLoader.exists(dir + "idle_8_c.png"):
		dir = "res://people/captain/"
	var n := 7
	if FileAccess.file_exists(dir + "sprites.json"):
		var js = JSON.parse_string(FileAccess.get_file_as_string(dir + "sprites.json"))
		if js is Dictionary and js.has("idle"):
			n = int(js["idle"].get("n", 7))
	var src: Texture2D = load(dir + "idle_8_c.png")
	var out: Texture2D = null
	if src != null:
		var im := src.get_image()
		if im != null:
			if im.is_compressed():
				im.decompress()
			var fw := im.get_width() / n
			var fh := im.get_height() / 8
			var fr := im.get_region(Rect2i(0, 0, fw, fh))
			var used := fr.get_used_rect()
			if used.size.x > 0:
				fr = fr.get_region(used)
			var scale := maxi(1, int(floor(tall / float(fr.get_height()))))
			fr.resize(fr.get_width() * scale, fr.get_height() * scale, Image.INTERPOLATE_NEAREST)
			out = ImageTexture.create_from_image(fr)
	_him_cache[key] = out
	return out


func _gear_slot(c: Control, r: Rect2, slot: String, e: Dictionary) -> void:
	var has := not e.is_empty()
	c.draw_style_box(V3Style.box(V3Style.a(V3Style.SMOKE if has else V3Style.GLASS, 0.75 if has else 0.25), V3Style.a(V3Style.HAIRLINE, 0.8 if has else 0.45), 5), r)
	if has:
		var set_ := String(e["id"]).split("_")[0]
		var col: Color = {"cl": V3Style.TEXT, "ps": V3Style.TEAL, "em": V3Style.AMBER, "ar": V3Style.DIM_TEXT}.get(set_, V3Style.TEXT)
		V3Style.icon(c, "suit", r.get_center() - Vector2(0, V3Style.pt(4)), 13, col)
		var word := String(e["name"]).split(" ")[0] if set_ == "cl" else String({"helmet": "HELM", "top": "TORSO", "legs": "LEGS", "armour": "PLATE"}.get(slot, slot))
		V3Style.caps(c, Vector2(r.position.x, r.end.y - V3Style.pt(4)), word, 5.5, V3Style.TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 600)
	else:
		V3Style.caps(c, Vector2(r.position.x, r.get_center().y + V3Style.pt(2.5)), slot.to_upper(), 5.5, V3Style.a(V3Style.DIM_TEXT, 0.7), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 600)


func _carry_slot(c: Control, r: Rect2, slot: String, e: Dictionary, on_canvas := false) -> void:
	var id := String(e["id"])
	var picked: bool = _sel.get("store", "") == "on" and _sel.get("slot", "") == slot
	var aim: bool = _sel.get("store", "") not in ["", "on"] and id == "" and Items.size_of(String(_sel["id"])) <= int(e["size"])
	if on_canvas and id == "":
		V3Interiors.slot(c, r, _apx(), aim)
		V3Style.caps(c, Vector2(r.position.x, r.get_center().y + V3Style.pt(2.5)), String(e["title"]).to_upper(), 5.5, Color(0.80, 0.76, 0.60, 0.75), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 700)
		return
	c.draw_style_box(V3Style.box(V3Style.a(V3Style.SMOKE if id != "" else V3Style.GLASS, 0.75 if id != "" else 0.22),
		V3Style.a(V3Style.AMBER if picked or aim else V3Style.HAIRLINE, 1.0 if picked else (0.7 if aim else 0.45)), 5), r)
	if id != "":
		var tex := _item_art(id)
		var sq := minf(r.size.x, r.size.y)
		if tex != null:
			c.draw_texture_rect(tex, Rect2(r.get_center() - Vector2(sq, sq) * 0.5, Vector2(sq, sq)).grow(-V3Style.pt(2)), false)
		else:
			V3Style.icon(c, ITEM_ICON.get(id, "cargo"), r.get_center(), 13, V3Style.TEXT)
	else:
		V3Style.caps(c, Vector2(r.position.x, r.get_center().y + V3Style.pt(2.5)), String(e["title"]).to_upper(), 5.5, V3Style.a(V3Style.DIM_TEXT, 0.7), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 600)


# ------------------------------------------------------------------ at a store: its inside on top, his pack below
func _draw_kit_store(c: Control, inv: Dictionary, area: Rect2, other: String) -> void:
	var ost: Dictionary = inv["stores"][other]
	var gap := V3Style.pt(8)
	var top_h := floorf(area.size.y * 0.5)
	var tr := Rect2(area.position, Vector2(area.size.x, top_h))
	var inner := V3Interiors.panel(c, tr, other, String(ost["title"]), _apx())
	V3Style.caps(c, Vector2(tr.position.x, tr.position.y + _apx() * 12.5), "%d / %d" % [int(ost["used"]), int(ost["cap"])], 8, V3Style.a(V3Style.TEXT, 0.85), HORIZONTAL_ALIGNMENT_RIGHT, tr.size.x - _apx() * 7, 600)
	_clip = inner
	_skey = "kit_top"
	_fields["kit_top"] = inner
	var y := _top()
	y = _grid(c, y, ost, other, 6, true)
	if other == "brask_locker" or (inv["lockers"] as Dictionary).size() > 0 and other == "brask_supplies":
		for lk in inv["lockers"]:
			var L: Dictionary = inv["lockers"][lk]
			if (L["pieces"] as Array).is_empty():
				continue
			y = _section(c, y, String(L["title"]))
			for pc in L["pieces"]:
				if String(pc.get("slot", "")) in ["gloves", "boots"]:
					continue                            # they come on with the torso / the legs
				var rr1 := Rect2(Vector2(_clip.position.x, y), Vector2(_clip.size.x, V3Style.pt(34)))
				if _vis(rr1):
					_list_row(c, rr1, "suit", String(pc["name"]), "Wear", "p:kit_wear:" + String(pc["id"]))
				y += V3Style.pt(39)
	_done(y)
	var br := Rect2(Vector2(area.position.x, tr.end.y + gap), Vector2(area.size.x, area.end.y - tr.end.y - gap))
	_clip = Rect2()
	_pack_panel(c, inv, br, 6, true, "kit_bot")


## his pack as canvas: its name stencilled, its spaces, and (at a store) what he carries on his body along its top
func _pack_panel(c: Control, inv: Dictionary, r: Rect2, cols: int, with_body: bool, skey: String) -> void:
	_clip = Rect2()
	var pk: Dictionary = inv["stores"]["pack"]
	var inner := V3Interiors.panel(c, r, "pack", String(inv["pack"]["name"]), _apx())
	V3Style.caps(c, Vector2(r.position.x, r.position.y + _apx() * 12.5), "%d / %d" % [int(pk["used"]), int(pk["cap"])], 8, Color(0.16, 0.15, 0.10, 0.85), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - _apx() * 7, 700)
	if with_body:
		var g := V3Style.pt(5)
		var u := minf(V3Style.pt(30), (inner.size.x - g * 4) / 6.0)
		var x := inner.position.x
		for sl in CARRY:
			var e: Dictionary = inv["on"][sl]
			var cw: float = u * int(e["size"]) + (g if int(e["size"]) > 1 else 0.0)
			var cr := Rect2(Vector2(x, inner.position.y), Vector2(cw, u))
			_carry_slot(c, cr, sl, e, true)
			_rows.append([cr, "kitslot:" + sl])
			x += cw + g
		V3Style.caps(c, Vector2(x + V3Style.pt(2), inner.position.y + u * 0.5 + V3Style.pt(3)), "ON YOUR BODY", 6.5, Color(0.16, 0.15, 0.10, 0.8), HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
		inner = Rect2(Vector2(inner.position.x, inner.position.y + u + V3Style.pt(8)), Vector2(inner.size.x, inner.size.y - u - V3Style.pt(8)))
	_clip = inner
	_skey = skey
	_fields[skey] = inner
	var y := _top()
	y = _grid(c, y, pk, "pack", cols, true)
	_done(y)
	_clip = Rect2()
	_skey = ""


# ------------------------------------------------------------------ the bar for the picked thing
func _kit_actions(inv: Dictionary, other: String) -> Array:
	var id := String(_sel["id"])
	var sz := Items.size_of(id)
	var slot_free := false
	for sl in CARRY:
		var e: Dictionary = inv["on"][sl]
		if String(e["id"]) == "" and int(e["size"]) >= sz:
			slot_free = true
	var pack_fits := _free_of(inv["stores"]["pack"]) >= sz
	match String(_sel["store"]):
		"on":
			return [["TO PACK" if pack_fits else "NO ROOM", "kitbar:unequip", pack_fits]]
		"pack":
			var out := []
			if other != "":
				var fits := _free_of(inv["stores"][other]) >= sz
				out.append(["PUT AWAY" if fits else "NO ROOM", "kitmove:1", fits])
				out.append(["ALL OF IT", "kitmove:all", fits])
			out.append(["EQUIP" if slot_free else "NO SLOT", "kitbar:equip", slot_free])
			return out
	return [["INTO PACK" if pack_fits else "NO ROOM", "kitmove:1", pack_fits], ["ALL OF IT", "kitmove:all", pack_fits],
		["EQUIP" if slot_free else "NO SLOT", "kitbar:grab", slot_free and pack_fits]]


func _draw_kit_bar(c: Control, inv: Dictionary, b: Rect2, other: String) -> void:
	var id := String(_sel["id"])
	var sz := Items.size_of(id)
	var bar := Rect2(Vector2(b.position.x - V3Style.pt(4), b.end.y - V3Style.pt(46)), Vector2(b.size.x + V3Style.pt(8), V3Style.pt(46)))
	c.draw_rect(bar, V3Style.a(V3Style.SMOKE, 0.97))
	c.draw_line(bar.position, Vector2(bar.end.x, bar.position.y), V3Style.a(V3Style.HAIRLINE, 0.8), maxf(1.0, V3Style.pt(1)))
	var acts := _kit_actions(inv, other)
	var nw := b.size.x * 0.32
	var where := "ON YOU" if _sel["store"] == "on" else (("%d SPACES" % sz) if sz > 1 else "1 SPACE")
	V3Style.caps(c, Vector2(b.position.x, bar.get_center().y - V3Style.pt(1)), Items.name_of(id), 8.5, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, nw, 600)
	V3Style.caps(c, Vector2(b.position.x, bar.get_center().y + V3Style.pt(11)), where, 7, V3Style.AMBER, HORIZONTAL_ALIGNMENT_LEFT, nw, 600)
	var bw := (b.size.x - nw - V3Style.pt(3) * acts.size()) / acts.size()
	var x := b.position.x + nw + V3Style.pt(3)
	for a in acts:
		var rr := Rect2(Vector2(x, bar.position.y + V3Style.pt(7)), Vector2(bw, V3Style.pt(32)))
		var ok: bool = a[2]
		c.draw_style_box(V3Style.box(V3Style.a(V3Style.AMBER if ok else V3Style.GLASS, 0.95), Color(0, 0, 0, 0), 6), rr)
		V3Style.caps(c, Vector2(rr.position.x, rr.get_center().y + V3Style.pt(4)), a[0], 8, V3Style.SMOKE if ok else V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, 600)
		_rows.push_front([rr, a[1]])
		x += bw + V3Style.pt(3)


func _free_of(st: Dictionary) -> int:
	return int(st.get("cap", 0)) - int(st.get("used", 0))


## where every tile goes: first fit, row by row ([tile, cell] pairs, rows used). Big stores (over 48 spaces: her hold)
## show one tile per kind with its count instead of every space.
func _grid_place(st: Dictionary, cols: int) -> Array:
	var items: Array = st["items"]
	var cap := int(st.get("cap", 0))
	var big := cap > 48
	var tiles := []
	for it in items:
		var sz := Items.size_of(String(it["id"]))
		if big:
			tiles.append([String(it["id"]), int(it["n"]), mini(sz, cols)])
		else:
			# one tile per stack: small things (chalk, cells...) share a space, the count on it
			var left := int(it["n"])
			var per := Items.stack_of(String(it["id"]))
			while left > 0:
				tiles.append([String(it["id"]), mini(left, per), mini(sz, cols)])
				left -= per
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
	return [placed, rows, occ]


## a store as its real spaces, cols to a row, across the body (the field it is drawn in). Inside a store's look the
## free spaces are recesses in its floor. Returns the y below it.
func _grid(c: Control, y: float, st: Dictionary, key: String, cols := 6, inside := false) -> float:
	var b := _body()
	var gap := V3Style.pt(5)
	var cell := minf((b.size.x - gap * (cols - 1)) / cols, V3Style.pt(52))
	var items: Array = st["items"]
	var cap := int(st.get("cap", 0))
	var big := cap > 48
	var pr := _grid_place(st, cols)
	var placed: Array = pr[0]
	var rows: int = pr[1]
	var occ: Dictionary = pr[2]
	var pos := func(k: int) -> Vector2: return Vector2(b.position.x + (k % cols) * (cell + gap), y + (k / cols) * (cell + gap))
	# the free spaces (where something picked would fit: a warmer outline)
	var sel_sz := Items.size_of(_sel["id"]) if not _sel.is_empty() and _sel["store"] != key and not (_sel["store"] == "on" and key != "pack") else 0
	var fits := sel_sz > 0 and _free_of(st) >= sel_sz
	var shown_free := 0
	if not big:
		for k in rows * cols:
			if occ.has(k) or shown_free >= cap - int(st.get("used", 0)):
				continue
			shown_free += 1
			var r := Rect2(pos.call(k), Vector2(cell, cell))
			if _vis(r):
				if inside:
					V3Interiors.slot(c, r, _apx(), fits)
				else:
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
		if inside:
			# a thing lying in there: its own shadow on the floor, a dark card under it
			c.draw_rect(Rect2(r.position + Vector2(_apx(), _apx() * 2), r.size), Color(0, 0, 0, 0.30))
			c.draw_style_box(V3Style.box(Color(0.10, 0.11, 0.12, 0.78), V3Style.a(V3Style.AMBER if picked else V3Style.HAIRLINE, 1.0 if picked else 0.55), 4, 2.0 if picked else 1.0), r)
		else:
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
	var va := area.intersection(b)
	if va.size.y > 0:
		_rows.append([va, "kitarea:" + key])
	var yy := y + rows * (cell + gap)
	if big:
		yy = _para(c, yy, "%d spaces free." % _free_of(st), V3Style.TEXT, 9)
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
	var inv: Dictionary = pl.inventory()
	var other := _kit_other(inv)
	match a[0]:
		"kitsel":
			kit_focus = {"brask_supplies": "brask_supplies", "brask_locker": "brask_locker", "brask_hold": "brask_hold", "rover_box": "rover"}.get(a[1], a[1])
			_sel = {}
		"kitcell":
			if not _sel.is_empty() and _sel["store"] == "on" and a[1] == "pack":
				_say(pl.press("kit_unequip:" + String(_sel["slot"])))
				_sel = {}
			elif not _sel.is_empty() and _sel["store"] != a[1] and _sel["store"] != "on":
				_move(_sel["store"], a[1], _sel["id"], 1)
			elif not _sel.is_empty() and _sel["store"] == a[1] and _sel["id"] == a[2]:
				_sel = {}
			else:
				_sel = {"store": a[1], "id": a[2]}
		"kitarea":
			if not _sel.is_empty() and _sel["store"] == "on" and a[1] == "pack":
				_say(pl.press("kit_unequip:" + String(_sel["slot"])))
				_sel = {}
			elif not _sel.is_empty() and _sel["store"] != a[1] and _sel["store"] != "on":
				_move(_sel["store"], a[1], _sel["id"], 1)
		"kitslot":
			var e: Dictionary = inv["on"].get(a[1], {})
			if not _sel.is_empty() and _sel["store"] == "pack":
				_say(pl.press("kit_equip:%s:%s" % [_sel["id"], a[1]]))
				_sel = {}
			elif not _sel.is_empty() and _sel["store"] == other and other != "":
				_grab(pl, other, String(_sel["id"]), a[1])
			elif String(e.get("id", "")) != "":
				if _sel.get("store", "") == "on" and _sel.get("slot", "") == a[1]:
					_sel = {}
				else:
					_sel = {"store": "on", "slot": a[1], "id": String(e["id"])}
			else:
				hud.toast("Pick something from your pack, then tap the %s." % String(e.get("title", "slot")).to_lower(), 2.5)
		"kitworn":
			var w: Dictionary = inv["worn"].get(a[1], {})
			if w.is_empty():
				hud.toast("Nothing on your %s." % a[1], 2.0)
			elif not (inv["lockers"] as Dictionary).is_empty():
				_say(pl.press("kit_strip:" + a[1]))
			else:
				hud.toast("%s. Change at the lockers aboard the ship." % String(w["name"]), 2.5)
		"kitbar":
			if _sel.is_empty():
				return
			match a[1]:
				"equip":
					_say(pl.press("kit_equip:" + String(_sel["id"])))
					_sel = {}
				"unequip":
					_say(pl.press("kit_unequip:" + String(_sel["slot"])))
					_sel = {}
				"grab":
					_grab(pl, String(_sel["store"]), String(_sel["id"]), "")
		"kitmove":
			if _sel.is_empty():
				return
			var to := other if _sel["store"] == "pack" else "pack"
			var n := 1
			if a[1] == "all":
				n = 0
				for it in inv["stores"][_sel["store"]]["items"]:
					if it["id"] == _sel["id"]:
						n = int(it["n"])
			_move(_sel["store"], to, _sel["id"], maxi(n, 1))


## from a store straight onto him: into the pack, then onto a slot
func _grab(pl, from: String, id: String, slot: String) -> void:
	var t: String = pl.press("kit_move:%s:pack:%s:1" % [from, id])
	if not t.begins_with("Moved"):
		_say("%s takes %d spaces; your pack has %d free." % [Items.name_of(id), Items.size_of(id), _free_of(pl.inventory()["stores"]["pack"])])
		return
	_say(pl.press("kit_equip:%s%s" % [id, (":" + slot) if slot != "" else ""]))
	_sel = {}


## a crewmate answered an order over the radio: show their words as a toast (the bubble is out in the world)
func _say_last() -> void:
	var pl = _play()
	var ppl = pl.get("people") if pl != null else null
	if ppl != null and not ppl.log.is_empty():
		var e: Array = ppl.log[-1]
		hud.toast("%s: %s" % [String(e[0]), String(e[1])], 3.5)


func _say(t: String) -> void:
	if t != "":
		hud.toast(t, 2.5)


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
		var bars := [["health", "Health", st.get("health", 1.0), _health_col(float(st.get("health", 1.0)))], ["drink", "Water", st.get("water", 1.0), V3Style.TEAL],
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
		_bar(c, Rect2(Vector2(b.position.x, y), Vector2(b.size.x, V3Style.pt(34))), "health", "Health", v.get("health", 1.0), _health_col(float(v.get("health", 1.0))))
		y += V3Style.pt(40)
	y = _section(c, y + V3Style.pt(4), "Settings and help")
	var rows := []
	if main.get("welcome") != null:
		rows = [{"id": "w_settings", "label": "Settings", "icon": "settings"}, {"id": "w_help", "label": "Ask the crew", "icon": "talk"}]
	if pl != null and pl.get("testing") != null:      # 12-31: the test switches live in a menu of their own (pixel/ui/v3_test_menu.gd)
		rows.append({"id": "w_test", "label": "Testing", "value": "On" if pl.testing.on else "Off", "icon": "wrench"})
		if pl.save.has_copy():
			rows.append({"id": "w_back", "label": "Tap again to go back" if pl.testing.asks("back") else "Back to my game", "value": pl.testing.kept_line(), "icon": "back"})
	if AppBuild.on():
		if main.feedback != null and main.feedback.notes != null:
			rows.append({"id": "t_notes", "label": "My notes", "value": main.feedback.notes.count_line(), "icon": "talk"})
		rows.append({"id": "t_health", "label": "How the app runs", "icon": "bolt"})
	for it in rows:
		_list_row(c, Rect2(Vector2(b.position.x, y), Vector2(b.size.x, V3Style.pt(36))), it.get("icon", "more"), it["label"], it.get("value", ""), it.get("id", ""))
		y += V3Style.pt(41)
	_done(y)


## Grigor 12-24 06:37Z picked "Teal when fine, red when low": his health bar matches the squad's rings, red is trouble
const HEALTH_LOW := 0.35


static func _health_col(v: float) -> Color:
	return V3Style.TEAL if v > HEALTH_LOW else V3Style.DANGER
