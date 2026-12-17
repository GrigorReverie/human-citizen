extends Control
## MAP (mobiGlas round 3): north-up, only the ground you or the squad have seen (the rest stays blank, caves stay
## map-free), with the terrain's height lines like the forest valley: thin every 10 m, a little darker every 50 m
## (Grigor's rule 2026-12-14). Your ship, you, your squad, people you can see.
## Tap the map to drop a pin, then WALK THERE / RUN THERE (the device closes and he goes, pathfinding on). Drag pans,
## two fingers pinch, the wheel zooms; CENTRE brings you back to the middle.
## RANGES (2026-12-16): SHIP deck plan / LOCAL (this map) / SECTOR / REGION / PLANET (the live world chart at fixed zooms) /
## SYSTEM (Tessaly, Pell, the ring); SOLAR + GALAXY later. See map_ranges.gd.

const MINOR := 10.0
const MAJOR := 50.0
const GRID := 4.0                 # metres between height samples for the lines

var mg: MobiGlas
var main: Node3D
var map: MapView
var _row: HBoxContainer
var _shrink: IconChip
var _walk: MgStyle.Chip
var _run: MgStyle.Chip
var _clear: MgStyle.Chip
var _centre: MgStyle.Chip
var bar: MapRanges.RangeBar
var ship_plan: MapRanges.ShipPlan
var system_view: MapRanges.SystemView
var town_view: TownMapView          # the plan of the settlement you stand in (LOCAL, chip TOWN MAP)
var _town_chip: MgStyle.Chip
var town_on := false
var rng := 1                     # the range shown: index into MapRanges.NAMES
var world: PlanetChartView      # the live world map (planet game): the same chart as the full-screen one, following you
var _info: Label
var pin := Vector2.INF
var show_places := true           # PLACES: the places you have found (pins), camps that move on
var show_radar := false           # RADAR: a ring round you with people, watchers and the ship (what the scanner and your eyes can't be sure of)
var show_terr := false            # TERRITORY: who holds the land you know of
var sel_place: Dictionary = {}    # the place tapped last (card at the bottom of the map)
var hits: Array = []              # [[screen point, place]] of the pins drawn last, for taps
var radar_n := 0
var _layers: HFlowContainer
var _l_places: MgStyle.Chip
var _l_radar: MgStyle.Chip
var _l_terr: MgStyle.Chip
var _l_scan: MgStyle.Chip
var _course: MgStyle.Chip
var scan_note := ""
var scan_note_t := -99.0
var lines_minor := PackedVector2Array()   # world x z pairs
var lines_major := PackedVector2Array()
var _lines_done := false


class MapView extends Control:
	var app
	var centre := Vector2.ZERO
	var span := 160.0
	var follow := true
	var ground: TextureRect
	var _ptr := {}
	var _pinch := 0.0

	func _init() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE

	func setup() -> void:
		var bg := ColorRect.new()
		bg.color = Color(0.05, 0.05, 0.06, 0.55)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.show_behind_parent = true
		add_child(bg)
		ground = TextureRect.new()
		ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ground.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ground.stretch_mode = TextureRect.STRETCH_SCALE
		var sm := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = "shader_type canvas_item;\nuniform sampler2D mask : filter_linear;\nvoid fragment() {\n\tvec4 g = texture(TEXTURE, UV);\n\tfloat m = smoothstep(0.25, 0.75, texture(mask, UV).r);\n\tCOLOR = vec4(g.rgb, g.a * m);\n}\n"
		sm.shader = sh
		ground.material = sm
		ground.show_behind_parent = true
		add_child(ground)

	func scale_px() -> float:
		return minf(size.x, size.y) / span

	func to_map(w: Vector2) -> Vector2:
		return size * 0.5 + (w - centre) * scale_px()

	func to_world(p: Vector2) -> Vector2:
		return centre + (p - size * 0.5) / scale_px()

	func sync_ground() -> void:
		var intel: SquadIntel = app.main.intel
		if intel.ground_tex == null:
			intel.finish_ground()
		ground.texture = intel.ground_tex
		(ground.material as ShaderMaterial).set_shader_parameter("mask", intel.mask_tex)
		var a := to_map(Vector2(-SquadIntel.SPAN * 0.5, -SquadIntel.SPAN * 0.5))
		var b := to_map(Vector2(SquadIntel.SPAN * 0.5, SquadIntel.SPAN * 0.5))
		ground.position = a
		ground.size = b - a

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION and ev.pressed:
			if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
				zoom(0.85)
				accept_event()
				return
			if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				zoom(1.0 / 0.85)
				accept_event()
				return
		if ev is InputEventScreenTouch:
			_press(ev.index, ev.position, ev.pressed)
		elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.device != InputEvent.DEVICE_ID_EMULATION:
			_press(-1, ev.position, ev.pressed)
		elif ev is InputEventScreenDrag:
			_move(ev.index, ev.position)
		elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION and _ptr.has(-1):
			_move(-1, ev.position)
		accept_event()

	func zoom(k: float) -> void:
		span = clampf(span * k, 30.0, app.span_max())
		queue_redraw()

	func _press(id: int, pos: Vector2, down: bool) -> void:
		if down:
			_ptr[id] = {"start": pos, "pos": pos, "moved": false}
			if _ptr.size() == 2:
				var ps: Array = _ptr.values()
				_pinch = ps[0]["pos"].distance_to(ps[1]["pos"])
			return
		if not _ptr.has(id):
			return
		var pt: Dictionary = _ptr[id]
		_ptr.erase(id)
		if _pinch > 0.0:
			if _ptr.is_empty():
				_pinch = 0.0
			return
		if not pt["moved"]:
			if app.expand_gate():
				return
			app.tap_spot(to_world(pos))
		queue_redraw()

	func _move(id: int, pos: Vector2) -> void:
		if not _ptr.has(id):
			return
		var pt: Dictionary = _ptr[id]
		var last: Vector2 = pt["pos"]
		pt["pos"] = pos
		if _ptr.size() == 2 and _pinch > 0.0:
			var ps: Array = _ptr.values()
			var d: float = ps[0]["pos"].distance_to(ps[1]["pos"])
			if d > 10.0:
				span = clampf(span * _pinch / d, 30.0, app.span_max())
				_pinch = d
			queue_redraw()
			return
		if not pt["moved"] and pos.distance_to(pt["start"]) > 10.0:
			pt["moved"] = true
		if pt["moved"]:
			follow = false
			centre -= (pos - last) / scale_px()
			queue_redraw()

	func _hull(xf: Transform3D, pts: Array, col: Color) -> void:
		var poly := PackedVector2Array()
		for p in pts:
			var w: Vector3 = xf * Vector3(p.x, 0, p.y)
			poly.append(to_map(Vector2(w.x, w.z)))
		poly.append(poly[0])
		draw_colored_polygon(poly.slice(0, poly.size() - 1), MgStyle.a(MgStyle.CREAM, 0.10))
		draw_polyline(poly, col, 1.3, true)

	func _lines(seg: PackedVector2Array, col: Color, w: float) -> void:
		var intel: SquadIntel = app.main.intel
		var view := Rect2(to_world(Vector2.ZERO), size / scale_px()).grow(4.0)
		for i in range(0, seg.size() - 1, 2):
			var a: Vector2 = seg[i]
			var b: Vector2 = seg[i + 1]
			if not view.has_point(a) and not view.has_point(b):
				continue
			if not intel.is_seen((a + b) * 0.5):
				continue
			draw_line(to_map(a), to_map(b), col, w, true)


	func _kind_icon(c: Vector2, kind: String, col: Color, r: float) -> void:
		match kind:
			"town", "hamlet":
				draw_rect(Rect2(c - Vector2(r, r * 0.7), Vector2(r * 2.0, r * 1.4)), MgStyle.a(col, 0.25))
				draw_polyline(PackedVector2Array([c + Vector2(-r, r * 0.7), c + Vector2(-r, -r * 0.7), c + Vector2(0, -r * 1.5), c + Vector2(r, -r * 0.7), c + Vector2(r, r * 0.7), c + Vector2(-r, r * 0.7)]), col, 1.4, true)
			"outpost":
				draw_rect(Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), MgStyle.a(col, 0.25))
				draw_rect(Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), col, false, 1.4)
			"camp":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 1.3), c + Vector2(r * 1.2, r), c + Vector2(-r * 1.2, r)]), MgStyle.a(col, 0.25))
				draw_polyline(PackedVector2Array([c + Vector2(0, -r * 1.3), c + Vector2(r * 1.2, r), c + Vector2(-r * 1.2, r), c + Vector2(0, -r * 1.3)]), col, 1.4, true)
			"cave":
				draw_arc(c + Vector2(0, r * 0.6), r, PI, TAU, 14, col, 1.6, true)
				draw_line(c + Vector2(-r, r * 0.6), c + Vector2(r, r * 0.6), col, 1.4, true)
			"ruin":
				draw_polyline(PackedVector2Array([c + Vector2(0, -r * 1.2), c + Vector2(r * 1.2, 0), c + Vector2(0, r * 1.2), c + Vector2(-r * 1.2, 0), c + Vector2(0, -r * 1.2)]), col, 1.4, true)
			"water":
				draw_arc(c, r, 0, TAU, 16, MgStyle.WATER, 1.4, true)
			_:
				draw_arc(c, r * 0.8, 0, TAU, 14, col, 1.4, true)

	func _draw_territory(you: Vector2) -> void:
		var f := MgStyle.font(1, true)
		for t in app.main.systems.world.territories(true):
			var c := to_map(t["pos"])
			var r: float = float(t["r"]) * scale_px()
			if c.x + r < 0.0 or c.y + r < 0.0 or c.x - r > size.x or c.y - r > size.y or r < 3.0:
				continue
			var col: Color = t["color"]
			draw_circle(c, r, MgStyle.a(col, 0.14))
			draw_arc(c, r, 0, TAU, 48, MgStyle.a(col, 0.6), 1.3, true)
			if r > 26.0:
				draw_string(f, c + Vector2(-r, -r - 4.0), String(t["faction"]).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 10, MgStyle.a(col.lightened(0.35), 0.9))

	func _draw_places(you: Vector2) -> void:
		var f := MgStyle.font(1, true)
		var wi: WorldInfo = app.main.systems.world
		var view := Rect2(to_world(Vector2.ZERO), size / scale_px()).grow(6.0)
		var pts := []
		for p in wi.poi_list(true):
			if p["kind"] in ["building", "service", "view"] or not view.has_point(p["pos"]):
				continue
			pts.append({"pos": p["pos"], "name": p["name"], "p": p})
		app.hits.clear()
		for g in WorldInfo.fold(pts, 16.0 / scale_px()):
			var c := to_map(g["pos"])
			if g["stack"]:
				draw_circle(c, 9.0, MgStyle.a(MgStyle.INK, 0.75))
				draw_arc(c, 9.0, 0, TAU, 20, MgStyle.a(MgStyle.CREAM, 0.8), 1.2, true)
				draw_string(f, c + Vector2(-9, 4), str(g["items"].size()), HORIZONTAL_ALIGNMENT_CENTER, 18.0, 12, MgStyle.CREAM)
				app.hits.append([c, g["items"][0]["p"]])
				continue
			var p: Dictionary = g["items"][0]["p"]
			var lit: bool = not app.sel_place.is_empty() and app.sel_place.get("id", "") == p["id"]
			var col: Color = MgStyle.AMBER if lit else MgStyle.CREAM
			if p["faction"] != "" and wi.factions.has(p["faction"]) and not lit:
				col = (wi.factions[p["faction"]]["color"] as Color).lightened(0.45)
			draw_circle(c, 10.5, MgStyle.a(MgStyle.INK, 0.55))
			_kind_icon(c, p["kind"], col, 5.0)
			if p.get("mobile", false):
				draw_arc(c, 13.0, 0, TAU, 20, MgStyle.a(col, 0.5), 1.0, true)
				draw_arc(c, 17.0, 0.3, 1.0, 6, MgStyle.a(col, 0.35), 1.0, true)
			if span < 300.0 or lit:
				draw_string(f, c + Vector2(13, 4), String(p["name"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, 150.0, 11, MgStyle.a(col, 0.95))
			app.hits.append([c, p])

	func _draw_radar(you: Vector2) -> void:
		var wi: WorldInfo = app.main.systems.world
		var rr: float = app.radar_range()
		var c := to_map(you)
		var rp := rr * scale_px()
		var f := MgStyle.font(1, true)
		var green := Color(0.62, 0.78, 0.55)
		for k in [1.0, 0.5]:
			draw_arc(c, rp * k, 0, TAU, 64, MgStyle.a(green, 0.35 if k == 1.0 else 0.2), 1.1, true)
		draw_string(f, c + Vector2(4, -rp - 4.0), "%s M" % roundi(rr) if rr < 1000.0 else "%.1f KM" % (rr / 1000.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MgStyle.a(green, 0.8))
		# the sweep: a line that turns, with a fading tail
		var ang := fmod(Time.get_ticks_msec() * 0.0012, TAU)
		for i in 10:
			var a := ang - float(i) * 0.07
			draw_line(c, c + Vector2(cos(a), sin(a)) * rp, MgStyle.a(green, 0.30 * (1.0 - float(i) / 10.0)), 1.4)
		var n := 0
		for k in wi.radar(you, rr):
			if k["kind"] == "place":
				continue
			var bp := to_map(k["pos"])
			var ba := fposmod(ang - atan2(k["pos"].y - you.y, k["pos"].x - you.x), TAU)
			var glow := clampf(1.0 - ba / TAU, 0.35, 1.0)    # blips flare as the sweep passes
			match k["kind"]:
				"ship":
					draw_rect(Rect2(bp - Vector2(4, 4), Vector2(8, 8)), MgStyle.a(MgStyle.AMBER, glow), false, 1.6)
				"watcher":
					draw_circle(bp, 4.0, MgStyle.a(MgStyle.BLOOD, glow))
				_:
					draw_circle(bp, 3.2, MgStyle.a(green.lightened(0.3), glow))
			n += 1
		app.radar_n = n


	func _draw_card(f: Font, f2: Font) -> void:
		var lines: Array = app.card_lines()
		if lines.is_empty():
			return
		var h := 8.0 + 17.0 * lines.size()
		var r := Rect2(10, size.y - h - 22.0, size.x - 20.0, h)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.07, 0.08, 0.78)
		sb.border_color = MgStyle.a(MgStyle.CREAM, 0.3)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(8)
		draw_style_box(sb, r)
		for i in lines.size():
			draw_string(f2 if i == 0 else f, r.position + Vector2(10, 17 + 17 * i), String(lines[i]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20.0, 14 if i == 0 else 12, MgStyle.AMBER if i == 0 else MgStyle.a(MgStyle.CREAM, 0.85))

	func _draw() -> void:
		var m = app.main
		var intel: SquadIntel = m.intel
		var f := MgStyle.font(1, true)
		var f2 := MgStyle.font(2, true)
		# height lines on the seen ground
		_lines(app.lines_minor, Color(0.937, 0.902, 0.831, 0.16), 1.0)
		_lines(app.lines_major, Color(0.937, 0.902, 0.831, 0.34), 1.4)
		# rocks + bushes
		var view := Rect2(to_world(Vector2.ZERO), size / scale_px())
		for t in intel.things_in(view.grow(4.0)):
			var tc := to_map(t[0])
			var tr: float = maxf(t[1] * scale_px(), 1.5)
			if t[2]:
				draw_circle(tc, tr, MgStyle.a(MgStyle.CREAM, 0.30))
			else:
				draw_circle(tc, tr, Color(0.60, 0.68, 0.46, 0.26))
		var you_w := SquadIntel.flat(m.captain.global_position)
		if app.show_terr:
			_draw_territory(you_w)
		# your ship
		var ship: Node3D = m.ship
		_hull(ship.global_transform, [Vector2(29, 0), Vector2(17, -6.5), Vector2(2, -7.5), Vector2(-8, -16), Vector2(-17, -16),
				Vector2(-15, -7.5), Vector2(-29, -7), Vector2(-29, 7), Vector2(-15, 7.5), Vector2(-17, 16), Vector2(-8, 16),
				Vector2(2, 7.5), Vector2(17, 6.5)], MgStyle.a(MgStyle.CREAM, 0.7))
		draw_string(f, to_map(SquadIntel.flat(ship.global_position)) + Vector2(-20, 4), "BRASK", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MgStyle.a(MgStyle.CREAM, 0.65))
		# people you can see, then the squad
		for p in m.people.everyone:
			if m.people.squad.has(p) or not p.visible or p.mode != "world":
				continue
			var w := SquadIntel.flat(p.world_pos())
			if intel.in_sight(w):
				draw_arc(to_map(w), 3.5, 0, TAU, 14, MgStyle.a(MgStyle.CREAM, 0.6), 1.2, true)
		for p in m.people.squad:
			if p.mode != "world":
				continue
			var c := to_map(SquadIntel.flat(p.world_pos()))
			draw_circle(c, 7.0, Color(p.color.r, p.color.g, p.color.b, 0.9))
			draw_arc(c, 7.0, 0, TAU, 20, MgStyle.a(MgStyle.CREAM, 0.8), 1.0, true)
		if app.show_places:
			_draw_places(you_w)
		if app.show_radar:
			_draw_radar(you_w)
		# you, with the way you face
		var cap = m.captain
		var you := to_map(SquadIntel.flat(cap.global_position))
		var fd: Vector2 = cap.facing if cap.get("facing") != null else Vector2(0, -1)
		draw_colored_polygon(PackedVector2Array([you + fd * 12.0, you + fd.rotated(2.4) * 7.0, you + fd.rotated(-2.4) * 7.0]), MgStyle.AMBER)
		draw_arc(you, 7.5, 0, TAU, 24, MgStyle.INK, 1.2, true)
		# the pin
		if app.pin != Vector2.INF:
			var pc := to_map(app.pin)
			draw_line(you, pc, MgStyle.a(MgStyle.AMBER, 0.5), 1.2, true)
			draw_circle(pc + Vector2(0, -12), 7.0, MgStyle.AMBER)
			draw_colored_polygon(PackedVector2Array([pc, pc + Vector2(-5, -9), pc + Vector2(5, -9)]), MgStyle.AMBER)
			draw_circle(pc + Vector2(0, -12), 2.6, MgStyle.INK)
		_draw_card(f, f2)
		# north + scale + frame
		draw_string(f2, Vector2(12, 22), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MgStyle.a(MgStyle.CREAM, 0.8))
		draw_line(Vector2(16, 28), Vector2(16, 40), MgStyle.a(MgStyle.CREAM, 0.6), 1.2)
		var bar_m := 10.0 if span < 70.0 else (20.0 if span < 160.0 else 50.0)
		var bl := bar_m * scale_px()
		var by := size.y - 14.0
		draw_line(Vector2(12, by), Vector2(12 + bl, by), MgStyle.a(MgStyle.CREAM, 0.7), 1.4)
		draw_string(f, Vector2(18 + bl, by + 4), "%d M" % roundi(bar_m), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MgStyle.a(MgStyle.CREAM, 0.7))
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.border_color = MgStyle.a(MgStyle.CREAM, 0.3)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(8)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))


func build() -> void:
	map = MapView.new()
	map.app = self
	add_child(map)
	map.setup()
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 6)
	add_child(_row)
	_walk = MgStyle.Chip.new("Walk there", true)
	_walk.tapped.connect(func(): _go(false))
	_run = MgStyle.Chip.new("Run there")
	_run.tapped.connect(func(): _go(true))
	_course = MgStyle.Chip.new("Set course")
	_course.tapped.connect(_set_course)
	_clear = MgStyle.Chip.new("Clear")
	_clear.tapped.connect(func():
		pin = Vector2.INF
		sel_place = {}
		map.queue_redraw())
	_centre = MgStyle.Chip.new("Centre")
	_centre.tapped.connect(func():
		map.follow = true
		map.queue_redraw())
	_info = MgStyle.label("", 14, MgStyle.a(MgStyle.CREAM, 0.7), 0)
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_info.clip_text = true
	bar = MapRanges.RangeBar.new()
	bar.picked.connect(set_range)
	add_child(bar)
	ship_plan = MapRanges.ShipPlan.new()
	ship_plan.main = main
	add_child(ship_plan)
	system_view = MapRanges.SystemView.new()
	system_view.main = main
	add_child(system_view)
	town_view = TownMapView.new()
	town_view.main = main
	town_view.go_cb = _town_go
	town_view.visible = false
	add_child(town_view)
	_town_chip = MgStyle.Chip.new("Town map")
	_town_chip.tapped.connect(func():
		town_on = not town_on
		_show_range())
	_town_chip.visible = false
	for c in [_walk, _run, _course, _clear, _info, _centre, _town_chip]:
		_row.add_child(c)
	system_view.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventScreenTouch or ev is InputEventMouseButton) and not ev.pressed:
			expand_gate())
	_shrink = IconChip.new("back", "Smaller", false, false)
	_shrink.visible = false
	_shrink.tapped.connect(func(): mg.set_full(false))
	add_child(_shrink)
	_layers = HFlowContainer.new()
	_layers.add_theme_constant_override("separation", 6)
	add_child(_layers)
	_l_places = MgStyle.Chip.new("Places", true)
	_l_places.tapped.connect(func(): _toggle("places"))
	_l_radar = MgStyle.Chip.new("Radar")
	_l_radar.tapped.connect(func(): _toggle("radar"))
	_l_terr = MgStyle.Chip.new("Factions")
	_l_terr.tapped.connect(func(): _toggle("terr"))
	_l_scan = MgStyle.Chip.new("Scan: surface", true)
	_l_scan.tapped.connect(_scan)
	for c in [_l_scan, _l_places, _l_radar, _l_terr]:
		_layers.add_child(c)



## Grigor 2026-12-17: tap the map in the half sheet and it goes full screen. The first tap only grows it (no pin);
## once it is full a tap works as before, and the SMALLER button (top right) brings the half sheet back.
func expand_gate() -> bool:
	if mg.full:
		return false
	mg.set_full(true)
	return true


func _has_world() -> bool:
	return main.get("map") is PlanetMap


func _make_world() -> void:
	world = PlanetChartView.new()
	world.embedded = true
	world.map = main.map
	world.you = main.map_you()
	world.you_cb = main.map_you
	world.travel_cb = main.travel_to
	world.way_cb = main.set_waypoint
	world.waypoint = main.waypoint
	if main.waypoint != Vector2.INF:
		world.marker = main.waypoint
	world.close_cb = mg.close
	world.tap_gate = expand_gate
	world.visited = main.visited
	world.follow = true
	world.zoom = 200.0                 # SECTOR: about 5 km across, where you are
	world.pan_c = world.you
	add_child(world)
	move_child(_shrink, -1)
	relayout(size)


func _inside() -> bool:
	var cap = main.captain
	return main.get("interior") != null and (cap.mode == "ship" or cap.mode == "seat")


## which range to show: SHIP while you are aboard, else SECTOR (the live land round you), or LOCAL without a planet map
func _default_range() -> int:
	if _inside():
		return 0
	return 2 if _has_world() else 1


func set_range(i: int) -> void:
	var av: Array = bar.avail
	if i < 0 or i >= av.size():
		return
	if not av[i]:
		main.ui.toast("%s comes later, with the other worlds." % MapRanges.NAMES[i].capitalize())
		return
	rng = i
	bar.sel = i
	if i in MapRanges.SPANS and world != null:
		if i == 4:
			world.follow = false
			world.pan_c = Vector2.ZERO
		else:
			world.follow = true
		# the chart's zoom 1 fits the whole 1,000 km across its short side
		var want: float = PlanetMap.SIZE / MapRanges.SPANS[i]
		world.zoom_smooth(want / world.zoom, world.size * 0.5)
		if i == 4:
			world._fit()
	_show_range()


func _show_range() -> void:
	map.visible = rng == 1 and not (town_on and not _near_town().is_empty())
	town_view.visible = rng == 1 and not map.visible
	ship_plan.visible = rng == 0
	system_view.visible = rng == 5
	if world != null:
		world.visible = rng in MapRanges.SPANS
	_row.visible = rng == 1
	_layers.visible = rng == 1
	mg.header("MAP · " + MapRanges.TITLES[rng])
	bar.queue_redraw()
	relayout(size)


func opened() -> void:
	map.follow = true
	if _has_world() and world == null:
		_make_world()
	bar.avail = [main.get("interior") != null, true, _has_world(), _has_world(), _has_world(), true, false, false]
	if world != null:
		world.follow = true
	set_range(_default_range())
	if not _lines_done:
		_make_lines()


func relayout(sz: Vector2) -> void:
	var rh := 40.0
	var top := 34.0
	bar.position = Vector2.ZERO
	bar.size = Vector2(sz.x, 30.0)
	var full := Vector2(sz.x, maxf(80.0, sz.y - top))
	var lay := 40.0
	var near := Vector2(sz.x, maxf(80.0, sz.y - top - rh - lay - 8.0))
	for v in [map, ship_plan, system_view, town_view]:
		var is_near: bool = v == map or v == town_view
		v.position = Vector2(0, top + (lay if is_near else 0.0))
		v.size = near if is_near else full
	_layers.position = Vector2(0, top)
	_layers.size = Vector2(sz.x, lay - 2.0)
	if world != null:
		world.position = Vector2(0, top)
		world.size = full
	_row.position = Vector2(0, sz.y - rh)
	_row.size = Vector2(sz.x, rh)
	_shrink.visible = mg.full
	_shrink.size = Vector2(58, 54)
	_shrink.position = Vector2(sz.x - 64.0, top + 6.0)


func tick(_dt: float) -> void:
	# a range chosen by pinching the chart: light up the nearest of SECTOR / REGION / PLANET
	if world != null and world.visible:
		var best := 2
		var bd := 1e9
		for k in MapRanges.SPANS:
			var d := absf(log(PlanetMap.SIZE / MapRanges.SPANS[k] / world.zoom))
			if d < bd:
				bd = d
				best = k
		if best != rng and world._zleft == 0.0:
			rng = best
			bar.sel = best
			mg.header("MAP · " + MapRanges.TITLES[rng])
			bar.queue_redraw()
		return
	if ship_plan.visible:
		ship_plan.tick()
		return
	if system_view.visible:
		system_view.tick()
		return
	var tn := _near_town()
	_town_chip.visible = not tn.is_empty()
	if tn.is_empty() and town_on:
		town_on = false
		_show_range()
	if town_on:
		town_view.set_town(tn)
		_walk.visible = false
		_run.visible = false
		_clear.visible = false
		_centre.visible = false
		_info.text = "Tap a building. Guide me walks you to its door."
		return
	if map.follow:
		map.centre = SquadIntel.flat(main.captain.global_position)
	map.sync_ground()
	map.queue_redraw()
	var has := pin != Vector2.INF
	_walk.visible = has
	_run.visible = has
	_clear.visible = has
	_course.visible = has and _has_world()
	_centre.visible = not map.follow
	_l_places.lit = show_places
	_l_radar.lit = show_radar
	_l_terr.lit = show_terr
	var st: String = "Scan: " + main.systems.scan_mode
	if _l_scan.text != st:
		_l_scan.text = st
		_l_scan.update_minimum_size()
	for c in [_l_scan, _l_places, _l_radar, _l_terr]:
		c.queue_redraw()
	if has:
		var d: float = pin.distance_to(SquadIntel.flat(main.captain.global_position))
		_info.text = "%d m away · %d m up" % [roundi(d), roundi(main.ground_height(pin.x, pin.y))]
	elif show_radar:
		_info.text = "%d contact%s" % [radar_n, "" if radar_n == 1 else "s"]
	else:
		_info.text = "Tap the map to drop a pin."


## SCAN here (on foot) or under the ship (flying); the result shows on the card at the foot of the map
func _scan() -> void:
	scan_note = main.systems.scan_here()
	scan_note_t = Time.get_ticks_msec() / 1000.0
	if not show_places:
		show_places = true
	map.queue_redraw()


func _toggle(k: String) -> void:
	match k:
		"places":
			show_places = not show_places
			if not show_places:
				sel_place = {}
		"radar":
			show_radar = not show_radar
			if show_radar:
				map.span = clampf(maxf(map.span, radar_range() * 2.2), 30.0, span_max())
				map.follow = true
		"terr":
			show_terr = not show_terr
	map.queue_redraw()


## the radar reaches 300 m on foot and 3 km from a flying ship
func radar_range() -> float:
	var sky = main.get("sky")
	return 3000.0 if sky != null and sky.flying else 300.0


func span_max() -> float:
	return maxf(380.0, radar_range() * 2.4) if show_radar else 380.0


## the lines of the card at the foot of the map: the tapped place, or whose land you stand on
func card_lines() -> Array:
	var wi: WorldInfo = main.systems.world
	var you := SquadIntel.flat(main.captain.global_position)
	if not sel_place.is_empty():
		var parts: PackedStringArray = wi.describe(sel_place, you).split(" · ")
		var head := "%s · %s" % [parts[0], parts[1]] if parts.size() > 1 else parts[0]
		return [head, " · ".join(parts.slice(2))] if parts.size() > 2 else [head]
	if Time.get_ticks_msec() / 1000.0 - scan_note_t < 9.0:
		return ["Scan", scan_note]
	if show_terr:
		var t := wi.territory_at(you, true)
		if t != "":
			return ["You are on %s land" % t, "They feel %s towards you." % wi.standing_word(t)]
		return ["Factions", "No claimed land here. Walk near a camp or outpost to learn who holds it."]
	if show_places:
		var best: Dictionary = {}
		var bd := 1e9
		var n := 0
		for p in wi.poi_list(true):
			if p["kind"] in ["building", "service", "view"] or p.get("start", false):
				continue
			n += 1
			var d: float = (p["pos"] as Vector2).distance_to(you)
			if d < bd:
				bd = d
				best = p
		if n == 0:
			return ["Places", "None found yet. Walk up to a camp or cave, or tap SCAN."]
		return ["%d place%s found" % [n, "" if n == 1 else "s"], "Nearest: " + " · ".join(wi.describe(best, you).split(" · ").slice(0, 1) + wi.describe(best, you).split(" · ").slice(-1)) + ". Tap a pin."]
	return []


func tap_spot(w: Vector2) -> void:
	# a pin of a place first
	var best: Dictionary = {}
	var bd := 22.0
	var sp: Vector2 = map.to_map(w)
	for h in hits:
		var d: float = (h[0] as Vector2).distance_to(sp)
		if d < bd:
			bd = d
			best = h[1]
	if not best.is_empty():
		sel_place = best
		pin = best["pos"]
		map.queue_redraw()
		return
	sel_place = {}
	if not main.intel.is_seen(w):
		main.ui.toast("You haven't seen that ground yet.")
		return
	pin = w
	map.queue_redraw()


## the settlement the captain stands in or beside (within 90 m of its centre), with its plan: {plan, q, name, size} or {}
func _near_town() -> Dictionary:
	var pl = main.get("place")
	if pl == null or not (pl is PlanetStream) or main.get("captain") == null:
		return {}
	var cp3: Vector3 = main.captain.global_position
	var me := Vector2(cp3.x, cp3.z)
	var best := {}
	var bd := 90.0
	for st in pl.settlements:
		if not st.has("plan"):
			continue
		var d: float = me.distance_to(st["q"])
		if d < bd:
			bd = d
			best = {"plan": st["plan"], "q": st["q"], "name": st.get("name", ""), "size": st["size"]}
	return best


func _town_go(pt: Vector2) -> void:
	var cap = main.captain
	if cap.mode == "seat":
		main.ui.toast("You're in the chair. Stand up first.")
		return
	cap.go_to("world", pt, false)
	main.touch.ping("world", pt)
	mg.close()


## a course arrow to the pinned spot (works while flying: the arrow points the way, the map shows the camp)
func _set_course() -> void:
	if pin == Vector2.INF or not _has_world():
		return
	main.set_waypoint(main.place.anchor + pin)


func _go(run: bool) -> void:
	if pin == Vector2.INF:
		return
	var cap = main.captain
	if cap.mode == "seat":
		main.ui.toast("You're in the chair. Stand up first.")
		return
	cap.go_to("world", pin, run)
	main.touch.ping("world", pin)
	mg.close()


## height lines: marching squares over the known square, once (the ground does not move)
func _make_lines() -> void:
	_lines_done = true
	var half := SquadIntel.SPAN * 0.5
	var n := int(SquadIntel.SPAN / GRID) + 1
	var h := PackedFloat32Array()
	h.resize(n * n)
	var lo := 1e9
	var hi := -1e9
	for j in n:
		for i in n:
			var v: float = main.ground_height(-half + i * GRID, -half + j * GRID)
			h[j * n + i] = v
			lo = minf(lo, v)
			hi = maxf(hi, v)
	var level := ceilf(lo / MINOR) * MINOR
	while level <= hi:
		var major := is_zero_approx(fmod(absf(level), MAJOR))
		var out := lines_major if major else lines_minor
		for j in n - 1:
			for i in n - 1:
				var a := h[j * n + i]
				var b := h[j * n + i + 1]
				var c := h[(j + 1) * n + i + 1]
				var d := h[(j + 1) * n + i]
				var pts := PackedVector2Array()
				var x0 := -half + i * GRID
				var z0 := -half + j * GRID
				for e in [[a, b, Vector2(x0, z0), Vector2(x0 + GRID, z0)], [b, c, Vector2(x0 + GRID, z0), Vector2(x0 + GRID, z0 + GRID)],
						[c, d, Vector2(x0 + GRID, z0 + GRID), Vector2(x0, z0 + GRID)], [d, a, Vector2(x0, z0 + GRID), Vector2(x0, z0)]]:
					var u: float = e[0]
					var v2: float = e[1]
					if (u < level) != (v2 < level):
						var t := (level - u) / (v2 - u)
						pts.append((e[2] as Vector2).lerp(e[3], t))
				if pts.size() >= 2:
					out.append(pts[0])
					out.append(pts[1])
				if pts.size() == 4:
					out.append(pts[2])
					out.append(pts[3])
		if major:
			lines_major = out
		else:
			lines_minor = out
		level += MINOR
