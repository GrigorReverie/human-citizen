class_name TownMapView
extends Control
## The TOWN MAP (towns round 1): a top-down plan of the settlement you stand in, drawn from the same TownPlan the town
## itself was built from, so every building, the plaza, the fence and the landing area are where the map says.
## Labelled buildings, numbered-free landing area, you (amber) and your ship (cream). Tap a building for its name and what it
## is for; GUIDE ME walks you to its door (a path on the chart only, nothing is drawn over the live view).
## It lives inside the MAP app (a TOWN MAP chip in LOCAL, shown only while a settlement is round you).

var main: Node3D
var town: Dictionary = {}          # {plan, q (local metres), name, size}
var sel := -1                      # index into plan["parts"]
var go_cb: Callable                # (Vector2 local point) -> void
var _guide_rect := Rect2()
var _fit := {"s": 1.0, "o": Vector2.ZERO}
var zoom_k := 1.0                  # pinch / wheel zoom on top of the fit
var pan := Vector2.ZERO            # drag, in pixels
var _ptr := {}                     # touch index -> position
var _moved := 0.0


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE


func set_town(t: Dictionary) -> void:
	if t.is_empty() or (not town.is_empty() and t.get("q") == town.get("q")):
		town = t
		queue_redraw()
		return
	town = t
	sel = -1
	zoom_k = 1.0
	pan = Vector2.ZERO
	queue_redraw()


## plan metres (from the site centre) -> screen
func _px(m: Vector2) -> Vector2:
	return (m * float(_fit["s"])) + (_fit["o"] as Vector2)


func _bounds() -> Rect2:
	var plan: Dictionary = town["plan"]
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for p in plan["parts"]:
		var c := TownPlan.centre_m(plan, p)
		var h := Vector2(p["w"], p["h"]) * TownPlan.CELL * 0.5
		lo = lo.min(c - h)
		hi = hi.max(c + h)
	return Rect2(lo, hi - lo)


func _layout() -> void:
	var b := _bounds()
	var avail := Vector2(size.x - 28.0, size.y - 64.0 - 52.0)
	var s := minf(avail.x / maxf(b.size.x, 1.0), avail.y / maxf(b.size.y, 1.0))
	_fit["s"] = s * zoom_k
	_fit["o"] = Vector2(size.x * 0.5, 34.0 + avail.y * 0.5) - (b.position + b.size * 0.5) * s * zoom_k + pan


func _tap(pos: Vector2) -> void:
	if town.is_empty():
		return
	if _guide_rect.has_point(pos) and sel >= 0:
		var plan: Dictionary = town["plan"]
		var p: Dictionary = plan["parts"][sel]
		var door := TownPlan.centre_m(plan, p) + Vector2(0, p["h"] * TownPlan.CELL * 0.5 + 2.0)
		if go_cb.is_valid():
			go_cb.call((town["q"] as Vector2) + door)
		return
	var plan2: Dictionary = town["plan"]
	var best := -1
	var bd := 1e9
	var parts: Array = plan2["parts"]
	for i in parts.size():
		var p: Dictionary = parts[i]
		var c := _px(TownPlan.centre_m(plan2, p))
		var hs := Vector2(p["w"], p["h"]) * TownPlan.CELL * 0.5 * float(_fit["s"])
		var r := Rect2(c - hs - Vector2(4, 4), hs * 2.0 + Vector2(8, 8))
		if r.has_point(pos):
			var d := pos.distance_to(c) / maxf(hs.length(), 1.0)
			if p["k"] == "plaza" or p["k"] == "yard" or p["k"] == "field":
				d += 1.0                          # a building on the plaza beats the plaza
			if d < bd:
				bd = d
				best = i
	sel = best
	queue_redraw()


func _zoom_at(k: float, at: Vector2) -> void:
	var nk := clampf(zoom_k * k, 1.0, 6.0)
	k = nk / zoom_k
	# keep the point under the fingers where it is: the fit's origin moves with the zoom
	var o: Vector2 = _fit["o"]
	pan += (at - o) * (1.0 - k)
	zoom_k = nk
	if zoom_k <= 1.001:
		pan = Vector2.ZERO
	queue_redraw()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		accept_event()
		if ev.pressed:
			_ptr[ev.index] = ev.position
			if _ptr.size() == 1:
				_moved = 0.0
		else:
			var was_tap: bool = _ptr.size() == 1 and _moved < 12.0
			_ptr.erase(ev.index)
			if was_tap:
				_tap(ev.position)
	elif ev is InputEventScreenDrag:
		accept_event()
		var old: Vector2 = _ptr.get(ev.index, ev.position)
		_ptr[ev.index] = ev.position
		if _ptr.size() == 1:
			_moved += ev.relative.length()
			if zoom_k > 1.0:
				pan += ev.relative
				queue_redraw()
		elif _ptr.size() == 2:
			_moved += 99.0
			var ks := _ptr.keys()
			var other: Vector2 = _ptr[ks[0] if ks[1] == ev.index else ks[1]]
			var d0 := old.distance_to(other)
			var d1 := (ev.position as Vector2).distance_to(other)
			if d0 > 8.0:
				_zoom_at(d1 / d0, (ev.position + other) * 0.5)
	elif ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if ev.pressed:
				_moved = 0.0
			elif _moved < 12.0:
				_tap(ev.position)
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			accept_event()
			_zoom_at(1.2, ev.position)
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			accept_event()
			_zoom_at(1.0 / 1.2, ev.position)
	elif ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 and ev.device != InputEvent.DEVICE_ID_EMULATION:
		accept_event()
		_moved += ev.relative.length()
		if zoom_k > 1.0:
			pan += ev.relative
			queue_redraw()


func _draw() -> void:
	var f := MgStyle.font(1, true)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.05, 0.06, 0.62)
	bg.set_corner_radius_all(8)
	bg.set_border_width_all(1)
	bg.border_color = MgStyle.a(MgStyle.CREAM, 0.3)
	draw_style_box(bg, Rect2(Vector2.ZERO, size))
	if town.is_empty():
		draw_string(f, Vector2(14, 28), "NO TOWN MAP HERE", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MgStyle.a(MgStyle.CREAM, 0.6))
		return
	_layout()
	var plan: Dictionary = town["plan"]
	var cell := TownPlan.CELL
	var s: float = _fit["s"]
	# the fence
	if plan["fence"]:
		var w: float = plan["W"] * cell - 6.0
		var d: float = plan["H"] * cell - 6.0
		var r := Rect2(_px(Vector2(-w * 0.5, -d * 0.5)), Vector2(w, d) * s)
		draw_rect(r, MgStyle.a(MgStyle.CREAM, 0.35), false, 1.5)
	var parts: Array = plan["parts"]
	for i in parts.size():
		var p: Dictionary = parts[i]
		var k: String = p["k"]
		var c := TownPlan.centre_m(plan, p)
		var hs := Vector2(p["w"], p["h"]) * cell * 0.5 * s
		var r := Rect2(_px(c) - hs, hs * 2.0)
		var col := Color("c9b45a")
		if k != "pad":
			col = Color(TownPlan.KIT[k][4])
		var flat: bool = k == "pad" or TownPlan.FLAT.has(k)
		draw_rect(r, MgStyle.a(col, 0.18 if flat else 0.78), true)
		draw_rect(r, MgStyle.a(MgStyle.CREAM, 0.5 if i == sel else 0.22), false, 2.0 if i == sel else 1.0)
		if k == "pad":
			var rad := minf(hs.x, hs.y) * 0.4
			draw_arc(r.get_center(), rad, 0, TAU, 40, MgStyle.a(MgStyle.CREAM, 0.45), 1.5)
			draw_string(f, r.get_center() + Vector2(-34, 4), "LANDING AREA", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MgStyle.a(MgStyle.CREAM, 0.7))
		elif (TownPlan.enterable(k) or k == "plaza") and r.size.x > 24.0:
			if r.size.x > 30.0:
				var lb := TownPlan.label(k).to_upper()
				var ts := f.get_string_size(lb, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
				draw_string(f, r.get_center() + Vector2(-ts.x * 0.5, 4), lb, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.06, 0.06, 0.07, 0.9) if not flat else MgStyle.a(MgStyle.CREAM, 0.75))
		if i == sel:
			draw_rect(r.grow(3.0), MgStyle.AMBER, false, 2.0)
		if TownPlan.enterable(k):
			var dp := _px(c + Vector2(0, p["h"] * cell * 0.5))
			draw_rect(Rect2(dp - Vector2(3.0, 1.5), Vector2(6.0, 3.0)), MgStyle.AMBER, true)     # the door, always on the south wall
	for l in plan["lamps"]:
		var lp := _px(Vector2((l.x + 0.5 - plan["cx"]) * cell, (l.y + 0.5 - plan["cy"]) * cell))
		draw_circle(lp, 2.0, MgStyle.a(Color("e6d98a"), 0.8))
	# your ship and you
	var t20 = main.get("t20") if main != null else null
	var q: Vector2 = town["q"]
	if t20 != null:
		var sp: Vector2 = (t20.pos as Vector2) - q
		var sc := _px(sp)
		draw_rect(Rect2(sc - Vector2(7, 4), Vector2(14, 8)), MgStyle.CREAM, false, 1.5)
		draw_string(f, sc + Vector2(10, 4), "SHIP", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MgStyle.CREAM)
	if main != null and main.get("captain") != null:
		var cp3: Vector3 = main.captain.global_position
		var me := _px(Vector2(cp3.x, cp3.z) - q)
		draw_circle(me, 5.0, MgStyle.AMBER)
		draw_arc(me, 9.0, 0, TAU, 20, MgStyle.a(MgStyle.AMBER, 0.5), 1.5)
	# the card for the building you tapped
	var cy := size.y - 70.0
	draw_style_box(MgStyle.box(MgStyle.CARD, MgStyle.a(MgStyle.CREAM, 0.26), 1, 8), Rect2(10, cy, size.x - 20, 62))
	_guide_rect = Rect2()
	if sel >= 0:
		var p: Dictionary = parts[sel]
		var k: String = p["k"]
		draw_string(f, Vector2(24, cy + 24), TownPlan.nice(k).to_upper() if k != "pad" else "LANDING AREA", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MgStyle.AMBER)
		draw_string(f, Vector2(24, cy + 46), String(TownPlan.LINE.get(k, "")), HORIZONTAL_ALIGNMENT_LEFT, int(size.x - 150), 13, MgStyle.a(MgStyle.CREAM, 0.85))
		_guide_rect = Rect2(size.x - 128, cy + 12, 106, 38)
		draw_style_box(MgStyle.box(MgStyle.a(MgStyle.AMBER, 0.16), MgStyle.AMBER, 1, 17), _guide_rect)
		var gs := f.get_string_size("GUIDE ME", HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		draw_string(f, _guide_rect.get_center() + Vector2(-gs.x * 0.5, 5), "GUIDE ME", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MgStyle.AMBER)
	else:
		draw_string(f, Vector2(24, cy + 26), "%s · %d BUILDINGS" % [String(plan["size"]).to_upper(), (TownPlan.buildings(plan) as Array).size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MgStyle.AMBER)
		draw_string(f, Vector2(24, cy + 48), "Tap a building. Pinch to zoom, drag to move.", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MgStyle.a(MgStyle.CREAM, 0.7))
	# the title on a strip, over whatever the zoom pushed up under it
	draw_rect(Rect2(1, 1, size.x - 2, 30), Color(0.05, 0.05, 0.06, 0.92), true)
	draw_string(f, Vector2(14, 22), String(town.get("name", "")).to_upper() + "  ·  " + String(plan["fac_name"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MgStyle.AMBER)
