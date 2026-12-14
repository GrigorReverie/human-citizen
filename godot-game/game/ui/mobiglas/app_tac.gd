extends Control
## Tactical (Grigor 2026-12-13): a top-down window to give the squad orders beyond what you can see.
## North up. Solid ground = discovered (by you or the squad), the rest is blank; faces are the squad (dashed =
## out of sight, at their last radio fix); ? blips = the ship's scanner contacts, fading over 30 s.
## Tap a face to pick it (or ALL SQUAD), then tap a spot: they go there. Drag a face onto a spot does the same.
## Orders: GO HERE, HOLD, COVER, SCAN, DISTRACT, FIX, COME BACK. Orders go by radio, so a face out of sight still
## takes them. While the window is open the game runs at a fifth of its speed (MobiGlas.SLOW).
## One finger on empty map pans, two fingers pinch, the mouse wheel zooms.

const ORDERS := [["Go here", "go"], ["Hold", "hold"], ["Cover", "cover"], ["Scan", "scan"], ["Distract", "distract"], ["Fix", "fix"], ["Come back", "back"]]
const SIDE_W := 176.0

var mg: MobiGlas
var main: Node3D
var map: TacMap
var side: VBoxContainer
var _sel_lbl: Label
var _sel_card: PanelContainer
var _chips := {}
var _all: MgStyle.Chip
var _want_spot := false
var _t := 0.0


class TacMap extends Control:
	var tac
	var centre := Vector2.ZERO        # world x z at the middle
	var span := 120.0                 # metres across the short side
	var follow := true                # keeps the captain in the middle until you pan
	var ground: TextureRect
	var _ptr := {}                    # id -> {start, pos, face, moved}
	var _pinch := 0.0
	var _drag_face: Person
	var _drag_at := Vector2.ZERO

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
		ground.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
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
		var intel: SquadIntel = tac.main.intel
		if intel.ground_tex == null:
			intel.finish_ground()
		ground.texture = intel.ground_tex
		(ground.material as ShaderMaterial).set_shader_parameter("mask", intel.mask_tex)
		var a := to_map(Vector2(-SquadIntel.SPAN * 0.5, -SquadIntel.SPAN * 0.5))
		var b := to_map(Vector2(SquadIntel.SPAN * 0.5, SquadIntel.SPAN * 0.5))
		ground.position = a
		ground.size = b - a

	func face_at(p: Vector2) -> Person:
		var best: Person = null
		var bd := 26.0
		for q in tac.main.people.squad:
			var fp: Vector2 = q.get_meta("tac_px", to_map(tac.face_pos(q)))
			var d := fp.distance_to(p)
			if d < bd:
				bd = d
				best = q
		return best

	func _gui_input(ev: InputEvent) -> void:
		var id := -99
		var pos := Vector2.ZERO
		if ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION:
			if ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_UP:
				zoom(0.85)
				accept_event()
				return
			if ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				zoom(1.0 / 0.85)
				accept_event()
				return
		if ev is InputEventScreenTouch:
			id = ev.index
			pos = ev.position
			_press(id, pos, ev.pressed)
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
			_ptr[id] = {"start": pos, "pos": pos, "face": face_at(pos), "moved": false}
			if _ptr.size() == 2:
				var ps: Array = _ptr.values()
				_pinch = ps[0]["pos"].distance_to(ps[1]["pos"])
				_drag_face = null
			return
		if not _ptr.has(id):
			return
		var pt: Dictionary = _ptr[id]
		_ptr.erase(id)
		if _pinch > 0.0:
			if _ptr.is_empty():
				_pinch = 0.0
			return
		var face: Person = pt["face"]
		if not pt["moved"]:
			if face:
				tac.tap_face(face)
			else:
				tac.tap_spot(to_world(pos))
		elif face and _drag_face == face:
			tac.drag_face(face, to_world(pos))
		_drag_face = null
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
		if not pt["moved"]:
			return
		if pt["face"]:
			_drag_face = pt["face"]
			_drag_at = pos
		else:
			follow = false
			centre -= (pos - last) / scale_px()
		queue_redraw()

	func _dashed_circle(c: Vector2, r: float, col: Color, w := 1.4) -> void:
		var n := 14
		for i in n:
			var a0 := TAU * i / n
			draw_arc(c, r, a0, a0 + TAU / n * 0.55, 4, col, w, true)

	func _dashed_line(a: Vector2, b: Vector2, col: Color, w := 1.6) -> void:
		var L := a.distance_to(b)
		var k := 0.0
		while k < L:
			draw_line(a.lerp(b, k / L), a.lerp(b, minf(k + 6.0, L) / L), col, w, true)
			k += 11.0

	func _hull(xf: Transform3D, pts: Array, col: Color) -> void:
		var poly := PackedVector2Array()
		for p in pts:
			var w: Vector3 = xf * Vector3(p.x, 0, p.y)
			poly.append(to_map(Vector2(w.x, w.z)))
		poly.append(poly[0])
		draw_colored_polygon(poly.slice(0, poly.size() - 1), MgStyle.a(MgStyle.CREAM, 0.10))
		draw_polyline(poly, col, 1.3, true)

	func _draw() -> void:
		var m = tac.main
		var intel: SquadIntel = m.intel
		var f := MgStyle.font(1, true)
		var f2 := MgStyle.font(2, true)
		# bushes (cover) and rocks on discovered ground, as clean shapes
		var view := Rect2(to_world(Vector2.ZERO), size / scale_px())
		for t in intel.things_in(view.grow(4.0)):
			var tc := to_map(t[0])
			var tr: float = maxf(t[1] * scale_px(), 1.5)
			if t[2]:
				draw_circle(tc, tr, MgStyle.a(MgStyle.CREAM, 0.30))
				draw_arc(tc, tr, 0, TAU, 20, MgStyle.a(MgStyle.CREAM, 0.55), 1.0, true)
			else:
				draw_circle(tc, tr, Color(0.60, 0.68, 0.46, 0.26))
		# sight: a faint ring round you and each squad member someone can see
		var sr := intel.sight() * scale_px()
		for e in intel.eyes():
			var live := true
			if not e[2]:
				live = intel.fixes.get(e[0], {}).get("live", true)
			if live:
				draw_arc(to_map(e[1]), sr, 0, TAU, 64, MgStyle.a(MgStyle.CREAM, 0.12), 1.0, true)
		# the ships (always known: yours, and the T-20 you parked beside)
		var ship: Node3D = m.ship
		_hull(ship.global_transform, [Vector2(29, 0), Vector2(17, -6.5), Vector2(2, -7.5), Vector2(-8, -16), Vector2(-17, -16),
				Vector2(-15, -7.5), Vector2(-29, -7), Vector2(-29, 7), Vector2(-15, 7.5), Vector2(-17, 16), Vector2(-8, 16),
				Vector2(2, 7.5), Vector2(17, 6.5)], MgStyle.a(MgStyle.CREAM, 0.7))
		var bc := to_map(SquadIntel.flat(ship.global_position))
		draw_string(f, bc + Vector2(-20, 4), "BRASK", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MgStyle.a(MgStyle.CREAM, 0.6))
		var t2 = m.get("t20")
		if t2 and not t2.flying:
			var hx: float = T20Ship.HALF.x
			var hz: float = T20Ship.HALF.z
			_hull(t2.global_transform, [Vector2(hx, 0), Vector2(hx * 0.6, -hz), Vector2(-hx, -hz), Vector2(-hx, hz), Vector2(hx * 0.6, hz)], MgStyle.a(MgStyle.CREAM, 0.55))
		# scanner blips
		for b in intel.blips:
			var al := clampf(1.0 - float(b["t"]) / SquadIntel.BLIP_LIFE, 0.0, 1.0)
			var c := to_map(b["pos"])
			_dashed_circle(c, 9.0, MgStyle.a(MgStyle.CREAM, 0.75 * al))
			draw_string(f2, c + Vector2(-3.5, 5), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MgStyle.a(MgStyle.CREAM, 0.85 * al))
		# others in sight (pad people, crew not with you, watchers)
		for p in m.people.everyone:
			if m.people.squad.has(p) or not p.visible or p.mode != "world":
				continue
			var w := SquadIntel.flat(p.world_pos())
			if intel.in_sight(w):
				draw_arc(to_map(w), 4.0, 0, TAU, 16, MgStyle.a(MgStyle.CREAM, 0.6), 1.2, true)
		for wt in (m.get("watchers") if m.get("watchers") != null else []):
			var w2 := SquadIntel.flat(wt.global_position)
			if intel.in_sight(w2):
				draw_arc(to_map(w2), 4.5, 0, TAU, 16, MgStyle.a(MgStyle.AMBER, 0.7), 1.4, true)
		# orders under way: dashed amber line to where they were sent
		for p in m.people.squad:
			if p.order == "goto" and not p.path.is_empty():
				var last: Dictionary = p.path[-1]
				var tw: Vector2 = last["p"]
				if last["m"] == "ship":
					var w3: Vector3 = m.ship.global_transform * Vector3(tw.x, 0, tw.y)
					tw = Vector2(w3.x, w3.z)
				var a := to_map(tac.face_pos(p))
				var b := to_map(tw)
				_dashed_line(a, b, MgStyle.a(MgStyle.AMBER, 0.85))
				draw_arc(b, 5.0, 0, TAU, 16, MgStyle.AMBER, 1.6, true)
		# you
		var you := to_map(SquadIntel.flat(m.captain.global_position))
		draw_circle(you, 6.5, MgStyle.CREAM)
		draw_string(f, you + Vector2(-10, 20), "YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MgStyle.a(MgStyle.CREAM, 0.8))
		# the squad faces (two on the same spot step apart so both can be tapped)
		var placed: Array[Vector2] = []
		for p in m.people.squad:
			var fx: Dictionary = intel.fixes.get(p.id, {})
			var live: bool = fx.get("live", true)
			var c := to_map(tac.face_pos(p))
			for k in 6:
				var clash := false
				for q in placed:
					if q.distance_to(c) < 27.0:
						clash = true
						break
				if not clash:
					break
				c += Vector2(28.0, 0).rotated(-0.6 + k * 1.1)
			placed.append(c)
			p.set_meta("tac_px", c)
			var sel: bool = p.get_meta("sel", false)
			var ring := MgStyle.AMBER if sel else MgStyle.a(MgStyle.CREAM, 0.85)
			if live:
				draw_circle(c, 13.0, Color(p.color.r, p.color.g, p.color.b, 0.85))
				draw_arc(c, 13.0, 0, TAU, 32, ring, 2.5 if sel else 1.3, true)
			else:
				draw_circle(c, 13.0, Color(0.07, 0.07, 0.08, 0.6))
				_dashed_circle(c, 13.0, ring, 2.0 if sel else 1.4)
				var age := roundi(float(fx.get("t", 0.0)))
				draw_string(f, c + Vector2(16, 4), "%d S" % age, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MgStyle.a(MgStyle.CREAM, 0.6))
			draw_string(f2, c + Vector2(-13, 5), p.first.substr(0, 1), HORIZONTAL_ALIGNMENT_CENTER, 26, 14, Color("fff6e2"))
		if _drag_face:
			var a2: Vector2 = _drag_face.get_meta("tac_px", to_map(tac.face_pos(_drag_face)))
			_dashed_line(a2, _drag_at, MgStyle.AMBER)
			draw_arc(_drag_at, 6.0, 0, TAU, 16, MgStyle.AMBER, 1.8, true)
		# north + scale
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
		sb.set_corner_radius_all(6)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))


func build() -> void:
	map = TacMap.new()
	map.tac = self
	add_child(map)
	map.setup()
	side = VBoxContainer.new()
	side.add_theme_constant_override("separation", 10)
	add_child(side)
	var sc: Array = MgStyle.card("Selected", true)
	_sel_card = sc[0]
	_sel_lbl = MgStyle.label("", 17, MgStyle.CREAM, 1)
	_sel_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_sel_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_sel_lbl)
	_all = MgStyle.Chip.new("All")
	_all.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_all.tapped.connect(select_all)
	row.add_child(_all)
	sc[1].add_child(row)
	side.add_child(sc[0])
	var oc: Array = MgStyle.card("Orders")
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 2)
	for o in ORDERS:
		var ch := MgStyle.Chip.new(o[0])
		var k: String = o[1]
		ch.tapped.connect(func(): order(k))
		flow.add_child(ch)
		_chips[k] = ch
	oc[1].add_child(flow)
	side.add_child(oc[0])


func opened() -> void:
	mg.header("TACTICAL · TIME ×%s" % str(MobiGlas.SLOW))
	map.follow = true
	_fit_squad()
	_want_spot = false


func closed() -> void:
	_want_spot = false


func _fit_squad() -> void:
	var cap := SquadIntel.flat(main.captain.global_position)
	var far := 30.0
	for p in main.people.squad:
		far = maxf(far, face_pos(p).distance_to(cap))
	map.span = clampf(far * 2.4, 60.0, 380.0)
	map.centre = cap


func relayout(sz: Vector2) -> void:
	var wide := sz.x >= 470.0
	if wide:
		map.position = Vector2.ZERO
		map.size = Vector2(sz.x - SIDE_W - 12.0, sz.y - 2.0)
		side.position = Vector2(sz.x - SIDE_W, 0)
		side.size = Vector2(SIDE_W, sz.y)
	else:
		var sh := minf(side.get_combined_minimum_size().y, sz.y * 0.48)
		map.position = Vector2.ZERO
		map.size = Vector2(sz.x, sz.y - sh - 10.0)
		side.position = Vector2(0, sz.y - sh)
		side.size = Vector2(sz.x, sh)


## where a squad member shows: live if someone sees them, else their last radio fix
func face_pos(p: Person) -> Vector2:
	var f: Dictionary = main.intel.fixes.get(p.id, {})
	if f.is_empty() or f.get("live", true):
		return SquadIntel.flat(p.world_pos())
	return f["pos"]


func tick(_dt: float) -> void:
	if map.follow:
		map.centre = SquadIntel.flat(main.captain.global_position)
	map.sync_ground()
	map.queue_redraw()
	var sel: Array = main.people.selected()
	var names := []
	for p in sel:
		names.append(p.first)
	var txt := ", ".join(names) if not names.is_empty() else ("Tap a face" if not main.people.squad.is_empty() else "No squad. Ask crew \"With me\".")
	if _want_spot and not names.is_empty():
		txt += "\nTap a spot on the map"
	if _sel_lbl.text != txt:
		_sel_lbl.text = txt
	var any := not sel.is_empty()
	_sel_card.add_theme_stylebox_override("panel", MgStyle.box(MgStyle.CARD, MgStyle.a(MgStyle.AMBER, 0.9) if any else MgStyle.a(MgStyle.CREAM, MgStyle.LINE_A), 1, 6))
	for k in _chips:
		var lit: bool = k == "go" and _want_spot
		if _chips[k].lit != lit:
			_chips[k].lit = lit
			_chips[k].queue_redraw()
	var all_on: bool = not main.people.squad.is_empty() and sel.size() == main.people.squad.size()
	if _all.lit != all_on:
		_all.lit = all_on
		_all.queue_redraw()


# ------------------------------------------------------------------ orders
func tap_face(p: Person) -> void:
	p.set_meta("sel", not p.get_meta("sel", false))
	main.hud.refresh_squad()


func select_all() -> void:
	var sel: Array = main.people.selected()
	var on: bool = sel.size() != main.people.squad.size()
	for p in main.people.squad:
		p.set_meta("sel", on)
	main.hud.refresh_squad()


func tap_spot(w: Vector2) -> void:
	if main.people.selected().is_empty():
		main.ui.toast("Tap a face first, then the spot.")
		return
	_send(w)


func drag_face(p: Person, w: Vector2) -> void:
	for q in main.people.squad:
		q.set_meta("sel", q == p)
	_send(w)


func _send(w: Vector2) -> void:
	_want_spot = false
	if not main.people.send("world", w):
		main.ui.toast("They can't get there.")
	main.hud.refresh_squad()


func order(k: String) -> void:
	var people: People = main.people
	var sel: Array = people.selected()
	if sel.is_empty():
		main.ui.toast("Tap a face first (or ALL SQUAD).")
		return
	match k:
		"go":
			_want_spot = true
			return
		"hold":
			for p in sel:
				people.do(p, "hold")
		"back":
			for p in sel:
				people.do(p, "follow")
		"cover":
			for p in sel:
				p.order = "hold"
				p.path.clear()
				p.act = "covering you"
			people.say(sel[0], "Covering you, Captain.")
		"scan":
			for p in sel:
				p.act = "scanning the ground"
			people.say(sel[0], "Scanning. Give me a moment.")
			var who: Person = sel[0]
			get_tree().create_timer(2.0, false).timeout.connect(func():
				if not is_instance_valid(who):
					return
				var n: int = main.intel.scan_from(SquadIntel.flat(who.world_pos()), 70.0)
				people.say(who, "Picked up %d out there. On your map." % n if n > 0 else "Nothing moving out there."))
		"distract":
			for p in sel:
				p.act = "drawing eyes their way"
			people.say(sel[0], "Making some noise over here.")
		"fix":
			var hurt: bool = main.mobiglas.ship_hull() < 0.999
			if hurt:
				var ramp: Vector3 = main.ship.global_transform * Vector3(Interior.FOOT_X - 3.0, 0, 0)
				for p in sel:
					if p.go_to("world", Vector2(ramp.x, ramp.z), true):
						p.order = "goto"
						p.act = "going to patch up the Brask"
				people.say(sel[0], "On my way to the ship.")
			else:
				people.say(sel[0], "Nothing needs fixing here, Captain.")
	for p in sel:
		p.set_meta("sel", false)
	main.hud.refresh_squad()
