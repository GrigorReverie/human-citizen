extends Control
## THE DIAL (Grigor 12-31: "small, very noticeable at the top right corner. And only if I tap it, then it becomes bigger
## at the top part of the screen with a bit more details"). Which way he goes, where the waypoint lies, how far is left.
## - folded: light glass he looks through (12-31: "more transparent and less obstructive onto the view"): an arrow the way
##   he goes, a white diamond on the rim towards the waypoint, the distance under it. Teal = on course, amber = turn.
## - open in the rover or a ship: name, distance, time, the turn, how far of the way is done, and a radar round him.
## - open on foot: NO radar (12-31: "The radar should only work in a rover, in a ship. On foot, it should be just terrain
##   and perhaps the buildings around you with whatever functions those buildings are, or places that I could use as
##   cover ... things that are beyond my view"): the land, the buildings and what they are, cover, his own ship and
##   rover, and a faint outline of what the screen already shows. No people, no raiders.
## A tap on it or on the land folds it; steering goes on while it is open. Underground: no map, no signal.
## The HUD (v3_hud.gd) lays it out, sends it its taps and hides it; footprints() carries it as "dial".

const BatchScript := preload("res://pixel/ui/v3_batch.gd")
const FOLD_R := 30.0                    # pt
const FOLD_C := Vector2(44, 40)         # pt from the right edge, under safe_top
const FOOT_M := 60.0                    # metres from the middle to the rim, on foot
const ROVER_M := 600.0
const SHIP_M := 2500.0                  # low over the land
const SHIP_HIGH_M := 12000.0            # and from HIGH m up
const HIGH := 250.0
const NAMED_M := 30.0                   # this near a building he sees what it is
const SWEEP_S := 3.0
const OK_DEG := {"ship": 10.0, "rover": 12.0, "foot": 20.0}
## what a town building is, by the start of its piece's id: [word, icon]
const WHAT := [
	["town_cantina", "Cantina", "drink"], ["town_garage", "Garage", "wrench"], ["town_store", "Store", "cargo"],
	["town_greenhouse", "Greenhouse", "tree"], ["town_office", "Office", "journal"], ["town_shed", "Shed", "box"],
	["bld_barn", "Barn", "cargo"], ["bld_tower", "Tower", "eye"], ["bld_hut", "Hut", "box"], ["bld_court", "Courtyard house", "home"], ["bld_", "House", "home"],
	["town_dome", "Dome", "globe"], ["town_cabin", "Home", "home"], ["town_conthome", "Home", "home"], ["town_hab", "Home", "home"],
	["city_arcade", "Arcade", "cargo"], ["city_corner", "Corner block", "city"], ["city_house", "Homes", "home"],
	["city_low", "Workshops", "wrench"], ["city_", "City block", "city"], ["town_", "Building", "home"],
]

var hud
var main: Node
var open := false
var shown := false                      # on screen this frame (laid out by the HUD)
var wide := false
var panel := Rect2()
var c := Vector2.ZERO                   # the face: centre and radius, folded or open
var r := 0.0
var mode := "foot"                      # foot | rover | ship
var here := Vector2.ZERO
var radar_m := ROVER_M                  # how far the radar looks: from its middle to the rim
var contacts: Array = []                # radar: {name, icon, kind, pos, list}
var builds: Array = []                  # on foot: {pos, corners, word, icon, named, d}
var cover: Array = []                   # on foot: {pos, h, d}
var _map: ColorRect
var _mat: ShaderMaterial
var _front: Control
var _bat
var _gather_t := 0.0
var _gather_at := Vector2(INF, INF)
var _gather_mode := ""
var _start := 0.0                       # how far it was when the waypoint was set
var _wp_name := ""
var _wp_was = null
var _d_was := 0.0
var _sig := []
var _cache := {}                        # chunk key -> [how many pieces, its buildings]
var _met := {}                          # buildings he has been near (this session)
var _t := 0.0


func setup(h, m: Node) -> void:
	hud = h
	main = m
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map = ColorRect.new()
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.visible = false
	add_child(_map)
	_front = Control.new()
	_front.set_anchors_preset(Control.PRESET_FULL_RECT)
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_front.draw.connect(_draw_front)
	add_child(_front)
	_bat = BatchScript.new(_front)
	visible = false


## the map's own copy of the device's shader, made when he first opens it on foot
func _map_ready() -> void:
	if _mat != null:
		return
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://pixel/ui/v3_map.gdshader")
	_mat.set_shader_parameter("hmap", main.ground.tex_h)
	_mat.set_shader_parameter("kmap", main.ground.tex_k)
	_mat.set_shader_parameter("wide_on", 1.0 if main.ground.wide_on else 0.0)
	_mat.set_shader_parameter("seen_tex", hud.device._seen_tex)
	_mat.set_shader_parameter("seen_wide_tex", hud.device._seen_wide_tex)
	_mat.set_shader_parameter("axes", Vector4(ValleyMap.EAST.x, ValleyMap.EAST.y, ValleyMap.NORTH.x, ValleyMap.NORTH.y))
	_map.material = _mat


# ------------------------------------------------------------------ where, which way, how far
func world():
	var pl = main.get("play")
	return pl.world if pl != null else null


func signal_ok() -> bool:
	var pl = main.get("play")
	return pl == null or pl.cave == null or pl.cave.signal_ok()


func waypoint():
	var w = world()
	return w.waypoint if w != null else null


func _mode() -> String:
	if main.in_air() or main.aboard_parked:
		return "ship"
	return "rover" if main.rover and main.rover.aboard else "foot"


## a way over the land -> the same way on the screen and the map (north up)
static func on_face(d: Vector2) -> Vector2:
	return Vector2(d.dot(ValleyMap.EAST), -d.dot(ValleyMap.NORTH))


## the way he goes, as an angle on the face. In the air with some speed it is the way she really moves (she can slide)
func heading() -> float:
	var f: Vector2 = main.captain.facing
	if mode == "ship" and main.core != null:
		f = Vector2(cos(main.core.h), -sin(main.core.h))
		if main.core.vel.length() > 6.0:
			f = main.core.vel
	elif mode == "rover":
		f = Vector2(cos(main.rover.heading), -sin(main.rover.heading))
		if main.rover.speed < -0.5:
			f = -f
	return on_face(f).angle() if f.length() > 0.01 else -PI * 0.5


## everything the dial says, worked out fresh: {wp, d, to, off (radians, + = to the right), ok}
func reading() -> Dictionary:
	var out := {"wp": false, "head": heading()}
	var wp = waypoint()
	if wp == null or not signal_ok():
		return out
	var d: Vector2 = (wp as Vector2) - here
	out["wp"] = true
	out["d"] = d.length()
	out["to"] = on_face(d).angle()
	out["off"] = angle_difference(out["head"], out["to"])
	out["ok"] = absf(rad_to_deg(out["off"])) <= float(OK_DEG[mode])
	return out


static func far(m: float) -> String:
	return "%d m" % (int(m) if m < 100.0 else roundi(m / 10.0) * 10) if m < 995.0 else ("%.1f km" % (m / 1000.0) if m < 9950.0 else "%d km" % roundi(m / 1000.0))


static func span_word(s: float) -> String:
	if s < 45.0:
		return "%d s" % (maxi(1, roundi(s / 5.0)) * 5)
	if s < 3600.0:
		return "%d min" % maxi(1, roundi(s / 60.0))
	return "%d h %d min" % [int(s / 3600.0), int(fmod(s, 3600.0) / 60.0)]


func time_line(d: float) -> String:
	match mode:
		"ship":
			var v: float = main.core.ground_speed() if main.in_air() else 0.0
			if v > 15.0:
				return span_word(d / v) + " at this speed"
			return span_word(d / (1100.0 if d > 20000.0 else float(main.core.P.flight_top))) + " at full speed"
		"rover":
			var v2: float = absf(main.rover.speed)
			return span_word(d / (v2 if v2 > 3.0 else 12.0)) + (" at this speed" if v2 > 3.0 else " driving")
	return span_word(d / 4.0) + " running"


static func turn_line(off: float, ok: bool) -> String:
	if ok:
		return "On course"
	var g := roundi(absf(rad_to_deg(off)))
	return "Turn around" if g > 160 else "Turn %d° %s" % [g, "right" if off > 0.0 else "left"]


## how much of the way is behind him: counted from where he was when the waypoint was set
func done(d: float) -> float:
	return clampf(1.0 - d / maxf(_start, 1.0), 0.0, 1.0)


func _watch_way() -> void:
	var w = world()
	var wp = waypoint()
	if wp == null:
		_wp_was = null
		return
	var d: float = here.distance_to(wp)
	# (far from home the world's numbers jump, he and the waypoint together: the distance tells a new waypoint from that)
	if _wp_was == null or String(w.waypoint_name) != _wp_name or (wp != _wp_was and absf(d - _d_was) > maxf(60.0, d * 0.02)):
		_start = d
	_start = maxf(_start, d)
	_wp_was = wp
	_wp_name = String(w.waypoint_name)
	_d_was = d


# ------------------------------------------------------------------ the HUD's calls
func hide_now() -> void:
	shown = false
	open = false


## called by the HUD's _layout each frame it may show
func layout() -> void:
	var vs: Vector2 = hud.vsize()
	var pt := V3Style.unit
	wide = vs.x > vs.y
	shown = hud.got("extras") or (hud.got("device") and waypoint() != null)
	if not shown:
		open = false
		return
	if open:
		if wide:
			# sideways it keeps off the thumbs on the right and leaves the ship in the middle in sight
			panel = Rect2(Vector2(hud.side + pt * 74, hud.safe_top), Vector2(minf(pt * 316, vs.x * 0.42), pt * 164))
			r = pt * 67
		else:
			var w := minf(vs.x - pt * 16, pt * 420)
			panel = Rect2(Vector2(vs.x - pt * 8 - w, hud.safe_top), Vector2(w, pt * 194))
			r = pt * 82
		c = Vector2(panel.end.x - pt * 15 - r, panel.get_center().y)
	else:
		r = pt * FOLD_R
		c = Vector2(vs.x - hud.side - pt * FOLD_C.x, hud.safe_top + pt * FOLD_C.y)


## what it covers (footprints(): nothing may sit on it)
func rect() -> Rect2:
	if open:
		return panel
	var q := r + V3Style.pt(2)
	return Rect2(c - Vector2(q, q), Vector2(q * 2.0, q * 2.0 + V3Style.pt(23)))


func contains(p: Vector2) -> bool:
	return shown and open and panel.has_point(p)


func toggle() -> void:
	open = not open
	_gather_t = 0.0


func close() -> void:
	open = false


func _process(delta: float) -> void:
	_t += delta / maxf(Engine.time_scale, 0.01)
	visible = shown and hud.hidden_t <= 0.0
	if main.get("play") == null or main.get("captain") == null:
		return
	mode = _mode()
	var at: Vector3 = hud._focus_at()
	here = Vector2(at.x, at.z)
	_watch_way()
	if mode == "ship":
		var alt: float = main.flight.alt if main.in_air() else 0.0
		radar_m = SHIP_HIGH_M if alt > HIGH * (0.85 if radar_m == SHIP_HIGH_M else 1.0) else SHIP_M
	else:
		radar_m = ROVER_M
	if not visible:
		_map.visible = false
		return
	var foot_map := open and mode == "foot" and signal_ok()
	_map.visible = foot_map
	if open:
		_gather_t -= delta
		if _gather_t <= 0.0 or _gather_mode != mode or (mode == "foot" and _gather_at.distance_to(here) > 6.0):
			_gather_t = 1.0 if mode == "foot" else 0.5
			_gather_at = here
			_gather_mode = mode
			if mode == "foot":
				_gather_foot()
			else:
				_gather_radar()
	if foot_map:
		_map_ready()
		_map.position = c - Vector2(r, r)
		_map.size = Vector2(r, r) * 2.0
		_mat.set_shader_parameter("view", Vector4(here.x - FOOT_M, here.y - FOOT_M, FOOT_M * 2.0, FOOT_M * 2.0))
		_mat.set_shader_parameter("size_px", _map.size)
		_mat.set_shader_parameter("round_r", r)
		_mat.set_shader_parameter("px", hud.device._map_px())
		_mat.set_shader_parameter("m_per_px", FOOT_M / maxf(r, 1.0))
		_mat.set_shader_parameter("fog", 0.0)                  # this near, the land is what he can walk up to and see
		var lr: Rect2 = main.land.rect
		_mat.set_shader_parameter("charted", Vector4(lr.position.x, lr.position.y, lr.size.x, lr.size.y))
	# folded it is drawn again only when it says something new
	var n := reading()
	var sig := [open, roundi(float(n["head"]) * 57.0), roundi(float(n.get("to", 0.0)) * 57.0), far(float(n.get("d", 0.0))), n["wp"], c, r, V3Style.dark, V3Style.text_scale]
	if open or sig != _sig:
		_sig = sig
		queue_redraw()
		_front.queue_redraw()


# ------------------------------------------------------------------ what lies round him
func _gather_radar() -> void:
	contacts = []
	var w = world()
	if w == null or not signal_ok():
		return
	var rng := radar_m
	var icons := {"crew": "person", "animal": "ping", "ship": "ship", "rover": "rover"}
	for e in w.radar(rng):
		var k: String = e["kind"]
		if k == "person" or (k == "crew" and mode == "ship"):
			if mode == "rover":
				contacts.append({"name": "", "icon": "dot", "kind": k, "pos": e["pos"]})
			continue
		if k in ["ship", "rover"] and (e["pos"] as Vector2).distance_to(here) < 25.0:
			continue                            # the one he sits in
		var ic: String = icons.get(k, "waypoint")
		if k == "place":
			for id in w.known:
				if w.PLACES[id]["at"] == e["pos"]:
					ic = hud.device.PLACE_ICON.get(String(w.PLACES[id].get("kind", "")), "waypoint")
		contacts.append({"name": "" if k == "crew" and mode == "ship" else e["name"], "icon": ic, "kind": k, "pos": e["pos"]})
	for e in main.play.scan.charted():      # what the last scans found
		if (e["pos"] as Vector2).distance_to(here) <= rng and not e.has("place"):
			contacts.append({"name": "" if not e["sharp"] else e["name"], "icon": e["icon"] if e["sharp"] else "search", "kind": "echo", "pos": e["pos"], "col": ScanKinds.of(e["kind"])["col"]})
	for ct in w.cities:
		if (ct["at"] as Vector2).distance_to(here) <= rng:
			contacts.append({"name": ct["name"], "icon": "city", "kind": "place", "pos": ct["at"]})
	# raiders close together are one mark
	var pl = main.play
	var gangs: Array = []
	if pl.combat != null:
		for h in pl.combat.hostiles():
			if not h["state"] in ["calm", "warn", "alert"]:
				continue
			var hp := Vector2(h["pos"].x, h["pos"].z)
			if hp.distance_to(here) > rng:
				continue
			var near := gangs.filter(func(g): return (g["pos"] as Vector2).distance_to(hp) < rng * 0.06)
			if near.is_empty():
				gangs.append({"name": "Raiders", "icon": "danger", "kind": "raider", "pos": hp})
	contacts = gangs + contacts             # the first of two marks on one spot is the one drawn
	if main.land.traffic != null:
		for q in main.land.traffic.rounds:
			if q["truck"] != null and is_instance_valid(q["truck"]):
				var tp: Vector3 = q["truck"].global_position
				if Vector2(tp.x, tp.z).distance_to(here) < rng:
					contacts.append({"name": "", "icon": "dot", "kind": "truck", "pos": Vector2(tp.x, tp.z)})


static func what_is(id: String) -> Array:
	for e in WHAT:
		if id.begins_with(e[0]):
			return [e[1], e[2]]
	return ["Building", "home"]


func _gather_foot() -> void:
	builds = []
	cover = []
	if not signal_ok():
		return
	var w = world()
	var town := false
	if w != null:
		town = w.known.keys().any(func(id): return String(w.PLACES[id].get("kind", "")) == "town" and (w.PLACES[id]["at"] as Vector2).distance_to(here) < 160.0) \
			or w.cities.any(func(e): return (e["at"] as Vector2).distance_to(here) < 1000.0)
	var ob: Dictionary = main.pieces.obs
	for k in ob:
		if String(str(k)).begins_with("walkin"):
			continue
		var l: Array = ob[k]
		if not _cache.has(k) or _cache[k][0] != l.size():
			var got := []
			for o in l:
				var pd: Dictionary = main.pieces.piece(o[0])
				if String(pd.get("kind", "")) == "building" and pd.has("footprint_m"):
					got.append([o[0], Vector2(o[1].x, o[1].z), Vector2(pd["footprint_m"][0], pd["footprint_m"][1]) * float(o[2]) * 0.5])
			_cache[k] = [l.size(), got]
		for e in _cache[k][1]:
			var d: float = (e[1] as Vector2).distance_to(here)
			if d > FOOT_M + (e[2] as Vector2).length():
				continue
			var id := "%s %s" % [e[0], (e[1] as Vector2).round()]
			if d < NAMED_M:
				_met[id] = true
			var wt := what_is(e[0])
			builds.append({"pos": e[1], "half": e[2], "word": wt[0], "icon": wt[1], "named": town or _met.has(id), "d": d})
	if _cache.size() > ob.size() + 40:
		for k in _cache.keys():
			if not ob.has(k):
				_cache.erase(k)
	builds.sort_custom(func(a, b): return a["d"] < b["d"])
	# cover: rocks, trunks and the like tall and broad enough to get behind; one mark for each few metres
	var taken := {}
	var cand := []
	var pr = main.play.props
	if pr != null:
		for e in pr.near(here, FOOT_M):
			if not e["cls"] in ["rock", "trunk"] or float(e["h"]) < 0.9 or float(e["r"]) < 0.45:
				continue
			var d2: float = (e["pos"] as Vector2).distance_to(here)
			if d2 < FOOT_M:
				cand.append({"pos": e["pos"], "h": e["h"], "r": e["r"], "d": d2})
	cand.sort_custom(func(a, b): return a["d"] < b["d"])
	for e in cand:
		var cell := Vector2i(((e["pos"] as Vector2) / 9.0).floor())
		if taken.has(cell):
			continue
		taken[cell] = true
		cover.append(e)
		if cover.size() >= 36:
			break


## the piece of land the screen shows now, as four points on the ground (his feet's height)
func view_quad() -> PackedVector2Array:
	var out := PackedVector2Array()
	var vs: Vector2 = hud.vsize()
	for q in [Vector2.ZERO, Vector2(vs.x, 0), vs, Vector2(0, vs.y)]:
		var g = hud._ground_at(main.rig.camera, q)
		if g == null:
			return PackedVector2Array()
		out.append(Vector2(g.x, g.z))
	return out


## up to three lines under the way: what is worth going to (or keeping away from), nearest first
func rows() -> Array:
	var out := []
	if mode == "foot":
		var vq := view_quad()
		var beyond := func(p: Vector2) -> bool: return vq.size() < 4 or not Geometry2D.is_point_in_polygon(p, vq)
		var said := {}
		for b in builds:
			if out.size() < 2 and b["named"] and not said.has(b["word"]) and beyond.call(b["pos"]):
				said[b["word"]] = true
				out.append([b["icon"], b["word"], b["pos"], V3Style.TEXT])
		for e in cover:
			if float(e["h"]) >= 1.1 and beyond.call(e["pos"]):
				out.append(["cover", "Cover", e["pos"], V3Style.TEXT])
				break
		for e in _own():
			if out.size() < 3:
				out.append(e)
		return out
	var wp = waypoint()
	var l := contacts.filter(func(e): return e["name"] != "" and (e["pos"] as Vector2).distance_to(here) > 25.0 \
		and (wp == null or (wp as Vector2).distance_to(e["pos"]) > 30.0))
	l.sort_custom(func(a, b): return (a["kind"] == "raider" and b["kind"] != "raider") or ((a["kind"] == "raider") == (b["kind"] == "raider") \
		and (a["pos"] as Vector2).distance_to(here) < (b["pos"] as Vector2).distance_to(here)))
	var was := {}
	for e in l:
		if out.size() < 3 and not was.has(e["name"]):
			was[e["name"]] = true
			out.append([e["icon"], e["name"], e["pos"], _col(e)])
	return out


## his own ship and rover, to walk back to
func _own() -> Array:
	var out := []
	if main.landed():
		out.append(["ship", String(main.sk.title), Vector2(main._ship_at.x, main._ship_at.z), V3Style.TEXT])
	if main.rover != null and not main.rover.aboard and main.rover.visible and not (main.aloft.on and main.rover_zone() == "hold"):
		out.append(["rover", "Rover", Vector2(main.rover.global_position.x, main.rover.global_position.z), V3Style.TEXT])
	return out


func _col(e: Dictionary) -> Color:
	if e.has("col"):
		return e["col"]
	return V3Style.DANGER_LINE if e["kind"] == "raider" else (V3Style.TEAL_LINE if e["kind"] in ["crew", "ship", "rover"] else V3Style.TEXT)


# ------------------------------------------------------------------ drawing
func _draw_front() -> void:
	if not visible:
		return
	if open:
		_draw_open(_bat)
	else:
		_draw_folded(_bat)
	_bat.flush()


func _outlined(b, at: Vector2, s: String, size_pt: float, col: Color, weight := 700) -> void:
	var fs := int(round(V3Style.pt(V3Style.size_of(size_pt))))
	var f := V3Style.font(weight, 106.0, 0.0)
	var w: float = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	at.x -= w * 0.5
	b.draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(round(V3Style.pt(3)))), V3Style.a(V3Style.SMOKE, 0.8))
	b.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _arrow(b, at: Vector2, ang: float, k: float, col: Color) -> void:
	for pass_i in 2:
		var g := k + (V3Style.pt(2.4) if pass_i == 0 else 0.0)
		var o := at - Vector2.from_angle(ang) * (V3Style.pt(0.6) if pass_i == 0 else 0.0)
		var pts := PackedVector2Array()
		for e in [[0.0, 1.0], [2.45, 1.0], [PI, 0.35], [-2.45, 1.0]]:
			pts.append(o + Vector2.from_angle(ang + e[0]) * g * e[1])
		var cc := V3Style.SMOKE if pass_i == 0 else col
		b.draw_colored_polygon(PackedVector2Array([pts[0], pts[1], pts[2]]), cc)
		b.draw_colored_polygon(PackedVector2Array([pts[0], pts[2], pts[3]]), cc)


func _diamond(b, at: Vector2, k: float, col: Color) -> void:
	for e in [[k + V3Style.pt(1.6), V3Style.SMOKE], [k, col]]:
		var q: float = e[0]
		b.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -q), at + Vector2(q, 0), at + Vector2(0, q), at + Vector2(-q, 0)]), e[1])


## a slice of the face from angle a, d wide
func _slice(b, k: float, a: float, d: float, col: Color) -> void:
	var n := maxi(2, int(ceil(absf(d) / 0.16)))
	for i in n:
		b.draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a + d * i / n) * k, c + Vector2.from_angle(a + d * (i + 1) / n) * k]), col)


func _draw_folded(b) -> void:
	var n := reading()
	var ok: bool = n.get("ok", false)
	b.draw_circle(c, r, V3Style.a(V3Style.SMOKE, 0.34))
	b.draw_arc(c, r, 0, TAU, 48, V3Style.a(V3Style.SMOKE, 0.35), V3Style.pt(4))
	if n["wp"] and not ok:
		_slice(b, r - V3Style.pt(2), n["head"], n["off"], V3Style.a(V3Style.AMBER, 0.22))
	b.draw_arc(c, r, 0, TAU, 48, V3Style.a(V3Style.TEAL_LINE, 0.85) if ok else V3Style.a(V3Style.TEXT, 0.6), V3Style.pt(2))
	for k in 4:
		var u := Vector2.from_angle(k * PI * 0.5)
		b.draw_line(c + u * (r - V3Style.pt(3)), c + u * (r - V3Style.pt(8)), V3Style.a(V3Style.TEXT, 0.75), V3Style.pt(1.5))
	_arrow(b, c, n["head"], V3Style.pt(15), V3Style.TEXT if not n["wp"] else (V3Style.TEAL_LINE if ok else V3Style.AMBER))
	if n["wp"]:
		_diamond(b, c + Vector2.from_angle(n["to"]) * r, V3Style.pt(7.5), V3Style.TEXT)
		_outlined(b, c + Vector2(0, V3Style.pt(51)), far(n["d"]), 14, V3Style.TEXT)


func _p(w: Vector2, rng: float) -> Vector2:
	return c + on_face(w - here) * (r / rng)


## the part of a line inside the round face ([] = none of it)
func _clip_line(a: Vector2, z: Vector2, k: float) -> Array:
	var d := z - a
	var f := a - c
	var aa := d.dot(d)
	if aa < 0.0001:
		return []
	var bb := 2.0 * f.dot(d)
	var q := bb * bb - 4.0 * aa * (f.dot(f) - k * k)
	if q <= 0.0:
		return []
	q = sqrt(q)
	var t0 := maxf(0.0, (-bb - q) / (2.0 * aa))
	var t1 := minf(1.0, (-bb + q) / (2.0 * aa))
	return [a + d * t0, a + d * t1] if t1 > t0 else []


func _draw_open(b) -> void:
	var n := reading()
	var sig := signal_ok()
	var ok: bool = n.get("ok", false)
	# the panel lies under the map picture, so its glass is drawn by this node itself (_draw)
	if mode == "foot":
		if sig:
			_draw_land(b)
	elif sig:
		_draw_radar(b)
	if n["wp"] and not ok:
		_slice(b, r - V3Style.pt(2), n["head"], n["off"], V3Style.a(V3Style.AMBER, 0.2))
	for k in 36:
		var u := Vector2.from_angle(k * TAU / 36.0)
		var big := k % 9 == 0
		b.draw_line(c + u * (r - V3Style.pt(3)), c + u * (r - V3Style.pt(9.0 if big else 6.5)), V3Style.TEXT if big else V3Style.HAIRLINE, V3Style.pt(1.6 if big else 1.0))
	b.draw_arc(c, r, 0, TAU, 72, V3Style.TEAL_LINE if ok else V3Style.HAIRLINE, V3Style.pt(2))
	for e in [["N", -PI * 0.5], ["E", 0.0], ["S", PI * 0.5], ["W", PI]]:
		_outlined(b, c + Vector2.from_angle(e[1]) * (r - V3Style.pt(17)) + Vector2(0, V3Style.pt(4.4)), e[0], 12, V3Style.TEXT if e[0] == "N" else V3Style.DIM_TEXT)
	_arrow(b, c, n["head"], V3Style.pt(13 if mode == "foot" else 16), V3Style.TEXT if not n["wp"] else (V3Style.TEAL_LINE if ok else V3Style.AMBER))
	if n["wp"]:
		_diamond(b, c + Vector2.from_angle(n["to"]) * (r - V3Style.pt(1)), V3Style.pt(8), V3Style.TEXT)
	_draw_words(b, n, sig, ok)


func _draw_words(b, n: Dictionary, sig: bool, ok: bool) -> void:
	var x := panel.position.x + V3Style.pt(14)
	var y := panel.position.y
	var w := c.x - r - V3Style.pt(14) - x
	var step := 0.84 if wide else 1.0
	if n["wp"]:
		_fit(b, Vector2(x, y + V3Style.pt(27 * step)), String(world().waypoint_name) if String(world().waypoint_name) != "" else "Waypoint", 14, V3Style.DIM_TEXT, w)
		V3Style.text(b, Vector2(x, y + V3Style.pt(51 * step)), far(n["d"]), 20, V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
		V3Style.text(b, Vector2(x, y + V3Style.pt(68 * step)), time_line(n["d"]), 12, V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
		_fit(b, Vector2(x, y + V3Style.pt(92 * step)), turn_line(n["off"], ok), 14, V3Style.TEAL_LINE if ok else V3Style.AMBER, w, 700)
		var by := y + V3Style.pt(101 * step)
		b.draw_rect(Rect2(Vector2(x, by), Vector2(w, V3Style.pt(4))), V3Style.GLASS)
		b.draw_rect(Rect2(Vector2(x, by), Vector2(maxf(V3Style.pt(4), w * done(n["d"])), V3Style.pt(4))), V3Style.TEAL_LINE)
	else:
		_fit(b, Vector2(x, y + V3Style.pt(27 * step)), "Heading" if sig else "No signal", 14, V3Style.DIM_TEXT, w)
		var g := fposmod(rad_to_deg(float(n["head"])) + 90.0, 360.0)
		V3Style.text(b, Vector2(x, y + V3Style.pt(51 * step)), ["North", "Northeast", "East", "Southeast", "South", "Southwest", "West", "Northwest"][int(round(g / 45.0)) % 8], 20, V3Style.TEXT,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
		b.draw_multiline_string(V3Style.font(500, 100.0, 0.0), Vector2(x, y + V3Style.pt(68 * step)), "No way set. Tap a place on the map to set one." if sig else "Too much rock above. The compass still works.",
			HORIZONTAL_ALIGNMENT_LEFT, w, int(round(V3Style.pt(V3Style.size_of(12)))), 3, V3Style.DIM_TEXT)
	var yy := y + V3Style.pt(127 * step)
	var rl := rows() if sig else []
	for q in rl:
		var icol: Color = q[3]
		if q[0] == "cover":
			b.draw_rect(Rect2(Vector2(x + V3Style.pt(7 - 3.5), yy - V3Style.pt(4 + 3.5)), Vector2(V3Style.pt(7), V3Style.pt(7))), icol)
		else:
			V3Style.icon(b, q[0], Vector2(x + V3Style.pt(7), yy - V3Style.pt(4)), 14, icol)
		var ds := far((q[2] as Vector2).distance_to(here))
		var dw := V3Style.text_size(ds, 12, 600).x
		var nm := String(q[1])
		while nm.length() > 3 and V3Style.text_size(nm, 12, 600).x > w - V3Style.pt(26) - dw:
			nm = nm.left(nm.length() - 1)
		V3Style.text(b, Vector2(x + V3Style.pt(20), yy), nm.strip_edges(), 12, icol if icol != V3Style.TEAL_LINE else V3Style.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
		V3Style.text(b, Vector2(x + w - dw, yy), ds, 12, V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
		yy += V3Style.pt(20 * step)


## caps from the left that keep inside a width: the tracking goes first, then the letters narrow
func _fit(b, at: Vector2, s: String, size_pt: float, col: Color, w: float, weight := 600) -> void:
	var fs := int(round(V3Style.pt(V3Style.size_of(size_pt))))
	for v in [[106.0, fs * 0.08], [106.0, 0.0], [88.0, 0.0], [75.0, 0.0], [62.0, 0.0]]:
		var f := V3Style.font(weight, v[0], v[1])
		if v[0] == 62.0 or f.get_string_size(s.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
			b.draw_string(f, at, s.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, w if v[0] == 62.0 else -1.0, fs, col)
			return


func _draw() -> void:
	if open and visible:
		V3Style.panel(self, panel, V3Style.a(V3Style.SMOKE, 0.92), V3Style.HAIRLINE, 14)
		draw_circle(c, r, V3Style.a(V3Style.SMOKE, 0.94))


func _draw_radar(b) -> void:
	# how far it looks, in the free corner by the face
	V3Style.text(b, panel.end - V3Style.pt(1) * Vector2(50, 9), far(radar_m), 10, V3Style.DIM_TEXT, HORIZONTAL_ALIGNMENT_RIGHT, V3Style.pt(40), 600)
	var rng := radar_m
	for k in [0.36, 0.68]:
		b.draw_arc(c, r * k, 0, TAU, 40, V3Style.GLASS, V3Style.pt(1))
	b.draw_line(c - Vector2(r, 0), c + Vector2(r, 0), V3Style.GLASS, V3Style.pt(1))
	b.draw_line(c - Vector2(0, r), c + Vector2(0, r), V3Style.GLASS, V3Style.pt(1))
	var sw := fposmod(_t / SWEEP_S, 1.0) * TAU
	for k in 16:
		_slice(b, r, sw - (k + 1) * 0.085, 0.085, V3Style.a(V3Style.TEAL_LINE, 0.36 * pow(1.0 - k / 16.0, 1.4)))
	b.draw_line(c, c + Vector2.from_angle(sw) * r, V3Style.a(V3Style.TEAL_LINE, 0.9), V3Style.pt(1.2))
	var spots: Array[Vector2] = [c]
	for e in contacts:
		var at := _p(e["pos"], rng)
		var pic: bool = e["icon"] != "dot"
		if at.distance_to(c) > r - V3Style.pt(8) or (pic and spots.any(func(q): return at.distance_to(q) < V3Style.pt(12))):
			continue
		if pic:
			spots.append(at)
		var ago := fposmod(sw - (at - c).angle(), TAU) / TAU          # 0 = just swept
		var col := V3Style.a(_col(e), maxf(0.45, 1.0 - ago * 0.8))
		if not pic:
			b.draw_circle(at, V3Style.pt(2.0), col)
		else:
			V3Style.icon(b, e["icon"], at, 12, col)
		if ago < 0.14 and pic:
			b.draw_arc(at, V3Style.pt(8.0 + ago * 60.0), 0, TAU, 20, V3Style.a(col, 0.7 * (1.0 - ago / 0.14)), V3Style.pt(1.3))


func _draw_land(b) -> void:
	var k := r - V3Style.pt(3)
	# what the screen shows already
	var vq := view_quad()
	for i in vq.size():
		var l := _clip_line(_p(vq[i], FOOT_M), _p(vq[(i + 1) % vq.size()], FOOT_M), k)
		if l.size() == 2:
			b.draw_line(l[0], l[1], V3Style.a(V3Style.TEXT, 0.32), V3Style.pt(1))
	# the letters keep their spots
	var icons: Array[Vector2] = [c]
	for i in 4:
		icons.append(c + Vector2.from_angle(i * PI * 0.5) * (r - V3Style.pt(17)))
	for e in cover:
		var at := _p(e["pos"], FOOT_M)
		if icons.any(func(q): return at.distance_to(q) < V3Style.pt(9)):
			continue
		if at.distance_to(c) < r - V3Style.pt(10):
			var q := V3Style.pt(2.6 if float(e["h"]) >= 1.1 else 1.8)
			b.draw_rect(Rect2(at - Vector2(q, q), Vector2(q, q) * 2.0).grow(V3Style.pt(0.8)), V3Style.a(V3Style.SMOKE, 0.8))
			b.draw_rect(Rect2(at - Vector2(q, q), Vector2(q, q) * 2.0), V3Style.a(V3Style.TEXT, 0.85 if float(e["h"]) >= 1.1 else 0.5))
	for e in builds:
		var h: Vector2 = e["half"]
		var pts := PackedVector2Array()
		var inside := true
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var at := _p((e["pos"] as Vector2) + h * q, FOOT_M)
			inside = inside and at.distance_to(c) < k
			pts.append(at)
		if inside:
			b.draw_colored_polygon(pts, V3Style.a(V3Style.HAIRLINE, 0.75))
		for i in 4:
			var l := _clip_line(pts[i], pts[(i + 1) % 4], k)
			if l.size() == 2:
				b.draw_line(l[0], l[1], V3Style.a(V3Style.TEXT, 0.8), V3Style.pt(1.2))
		var m := _p(e["pos"], FOOT_M)
		if e["named"] and m.distance_to(c) < r - V3Style.pt(12) and not icons.any(func(q): return m.distance_to(q) < V3Style.pt(13)):
			icons.append(m)
			V3Style.icon(b, e["icon"], m + Vector2(0, V3Style.pt(1)), 11, V3Style.a(V3Style.SMOKE, 0.9))
			V3Style.icon(b, e["icon"], m, 11, V3Style.TEXT)
	for e in _own():
		var d := on_face((e[2] as Vector2) - here)
		if d.length() < 12.0:
			continue
		var at := c + d.normalized() * minf(d.length() * r / FOOT_M, r - V3Style.pt(27))      # further off: at the rim, inside the letters
		b.draw_circle(at, V3Style.pt(9), V3Style.a(V3Style.SMOKE, 0.85))
		V3Style.icon(b, e[0], at, 12, V3Style.TEAL_LINE)
