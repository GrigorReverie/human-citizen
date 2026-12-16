extends Control
## MAP (mobiGlas round 3): north-up, only the ground you or the squad have seen (the rest stays blank, caves stay
## map-free), with the terrain's height lines like the forest valley: thin every 10 m, a little darker every 50 m
## (Grigor's rule 2026-12-14). Your ship, you, your squad, people you can see.
## Tap the map to drop a pin, then WALK THERE / RUN THERE (the device closes and he goes, pathfinding on). Drag pans,
## two fingers pinch, the wheel zooms; CENTRE brings you back to the middle.

const MINOR := 10.0
const MAJOR := 50.0
const GRID := 4.0                 # metres between height samples for the lines

var mg: MobiGlas
var main: Node3D
var map: MapView
var _row: HBoxContainer
var _walk: MgStyle.Chip
var _run: MgStyle.Chip
var _clear: MgStyle.Chip
var _centre: MgStyle.Chip
var _mode: MgStyle.Chip
var world: PlanetChartView      # the live world map (planet game): the same chart as the full-screen one, following you
var _world_on := true
var _info: Label
var pin := Vector2.INF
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
		span = clampf(span * k, 30.0, 380.0)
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
				span = clampf(span * _pinch / d, 30.0, 380.0)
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
	_clear = MgStyle.Chip.new("Clear")
	_clear.tapped.connect(func():
		pin = Vector2.INF
		map.queue_redraw())
	_centre = MgStyle.Chip.new("Centre")
	_centre.tapped.connect(func():
		map.follow = true
		map.queue_redraw())
	_info = MgStyle.label("", 14, MgStyle.a(MgStyle.CREAM, 0.7), 0)
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_info.clip_text = true
	_mode = MgStyle.Chip.new("Nearby")
	_mode.tapped.connect(_toggle_mode)
	for c in [_walk, _run, _clear, _info, _centre, _mode]:
		_row.add_child(c)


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
	world.visited = main.visited
	world.follow = true
	world.zoom = 60.0                  # about 16 km across: where you are, with the land round you
	world.pan_c = world.you
	add_child(world)
	move_child(world, 1)
	relayout(size)


func _toggle_mode() -> void:
	_world_on = not _world_on
	if _world_on:
		world.follow = true
	_apply_mode()


func _apply_mode() -> void:
	var w := _world_on and world != null
	if world != null:
		world.visible = w
	map.visible = not w
	_mode.text = "Nearby" if w else "World"
	_mode.update_minimum_size()
	_mode.queue_redraw()
	mg.header("MAP · WORLD" if w else "MAP · HALDEN FLATS")


func opened() -> void:
	mg.header("MAP · HALDEN FLATS")
	map.follow = true
	if _has_world():
		if world == null:
			_make_world()
		world.follow = true
		_apply_mode()
	_mode.visible = _has_world()
	if not _lines_done:
		_make_lines()


func relayout(sz: Vector2) -> void:
	var rh := 40.0
	map.position = Vector2.ZERO
	map.size = Vector2(sz.x, maxf(80.0, sz.y - rh - 8.0))
	if world != null:
		world.position = Vector2.ZERO
		world.size = map.size
	_row.position = Vector2(0, sz.y - rh)
	_row.size = Vector2(sz.x, rh)


func tick(_dt: float) -> void:
	if world != null and world.visible:
		for c in [_walk, _run, _clear, _centre]:
			c.visible = false
		_info.text = ""
		return
	if map.follow:
		map.centre = SquadIntel.flat(main.captain.global_position)
	map.sync_ground()
	map.queue_redraw()
	var has := pin != Vector2.INF
	_walk.visible = has
	_run.visible = has
	_clear.visible = has
	_centre.visible = not map.follow
	if has:
		var d: float = pin.distance_to(SquadIntel.flat(main.captain.global_position))
		_info.text = "%d m away · %d m up" % [roundi(d), roundi(main.ground_height(pin.x, pin.y))]
	else:
		_info.text = "Tap the map to drop a pin."


func tap_spot(w: Vector2) -> void:
	if not main.intel.is_seen(w):
		main.ui.toast("You haven't seen that ground yet.")
		return
	pin = w
	map.queue_redraw()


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
