extends Control
class_name FlightRing
## The old game's flight HUD, final v9 (Grigor 2026-11-21 "save the current version as the final hub"), around the
## ship in the live view while he flies from the seat:
##  - one fixed compass ring round the ship (never tilts, N points north); bright only +-15 deg round the nose, with
##    ticks every 5 deg, the rest a very thin line; N E S W letters; the nose heading as a number
##  - an upright pitch ring through the nose, bright +-15 deg round the nose pitch, ticks every 5 deg, nose pitch number
##  - the yellow line of where she is going: from the nose in flight; in hover from a pad on the ground under her,
##    drawn on the ground (the hull covers it)
##  - height lower left of the ring, speed lower right (and throttle in flight)
## No bank marker, no scale numbers. The far half of each ring is fainter, so it reads as round the hull.
## Menu > PLAY > STICK FEEL > Ring turns it off.

const CREAM := Color("efe6d4")
const AMBER := Color("e0a43a")
const PITCH := Color(0.62, 0.8, 0.95)
const YELLOW := Color(1.0, 0.86, 0.3)
const MIN_SHIP_PX := 70.0           # the ship is drawn at least this long on the screen (points), bigger than real when far out
const MAX_STAND_IN := 30.0
const MIN_RING_PX := 84.0          # smallest ring radius on the screen (points): ticks and the numbers stay readable

var main: Node3D
var alpha := 0.0
var _ground: MeshInstance3D
var _im: ImmediateMesh


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_im = ImmediateMesh.new()
	_ground = MeshInstance3D.new()
	_ground.mesh = _im
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = 3
	_ground.material_override = m
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.add_child.call_deferred(_ground)


## what is flying from a seat now: {core, base (Vector3 ship origin), size (ring radius m), name}
func flier() -> Dictionary:
	var t2: Variant = main.get("t20")
	if t2 != null and t2.flying and t2.phase != "parked":
		return {"core": t2.core, "node": t2, "r": 11.0, "pivot": T20Ship.PIVOT}
	var fl: Flight = main.flight
	if main.captain.mode == "seat" and fl.phase == "air" and fl._core_on and fl.dark <= 0.0:
		return {"core": fl.core, "node": main.ship, "r": 34.0, "pivot": Flight.PIVOT}
	return {}


func _process(delta: float) -> void:
	var f := flier()
	_stand_in(f, delta)
	var want := 1.0 if not f.is_empty() and StickFeel.ring and not main.hud.card_open and not main.ui.open else 0.0
	alpha = move_toward(alpha, want, delta * 2.5)
	visible = alpha > 0.01
	_im.clear_surfaces()
	if visible and not f.is_empty():
		_ground_marks(f)
	queue_redraw()


## the ship itself: when the view is so far out she would shrink to a dot, draw her bigger so her shape still reads
## (Grigor 2026-12-16: faking the size is fine). 1 close in; eased so it never pops.
func _stand_in(f: Dictionary, delta: float) -> void:
	var fl: Flight = main.flight
	var t2: Variant = main.get("t20")
	var vs := get_viewport_rect().size
	var ppm: float = vs.y / maxf(main.rig.camera.size, 0.01)
	var goal := 1.0
	if not f.is_empty():
		goal = clampf(MIN_SHIP_PX / maxf(float(f["r"]) * 2.0 * ppm, 0.01), 1.0, MAX_STAND_IN)
	var cur := 1.0
	if not f.is_empty():
		cur = fl.fake_scale if f["node"] == main.ship else float(t2.fake_scale)
	var nxt := move_toward(cur, goal, maxf(absf(goal - cur), 0.5) * minf(1.0, delta * 3.0)) if not f.is_empty() else 1.0
	fl.fake_scale = 1.0 if (f.is_empty() or f["node"] != main.ship) else nxt
	if t2 != null:
		t2.fake_scale = nxt if (not f.is_empty() and f["node"] == t2) else 1.0


## round the ship, but never wider than the screen (upright phones are narrow)
func ring_r(f: Dictionary) -> float:
	var vs := get_viewport_rect().size
	var w_m: float = main.rig.camera.size * vs.x / maxf(vs.y, 1.0)
	var r := clampf(w_m * 0.4, minf(10.0, f["r"]), f["r"])
	# zoomed far out (high up) the ring would shrink until the ticks and numbers run together: hold a minimum
	# readable size on the screen (Grigor 2026-12-16); it stays that size until he zooms back in
	var px_per_m: float = vs.y / maxf(main.rig.camera.size, 0.01)
	return maxf(r, minf(MIN_RING_PX / px_per_m, w_m * 0.4))


func _scr(p: Vector3) -> Vector2:
	return main.rig.camera.unproject_position(p)


## nearer the camera than the centre: front half (brighter)
func _front(p: Vector3, c: Vector3) -> bool:
	var cam: Camera3D = main.rig.camera
	var fwd := -cam.global_transform.basis.z
	return (p - c).dot(fwd) < 0.0


func _draw() -> void:
	if not visible:
		return
	var f := flier()
	if f.is_empty():
		return
	var core: FlightCore = f["core"]
	var node: Node3D = f["node"]
	var R := ring_r(f)
	var c: Vector3 = node.global_transform * f["pivot"]
	var a := alpha
	var font := ThemeDB.fallback_font
	var hdg := posmod(90.0 - rad_to_deg(core.h), 360.0)
	# --- compass ring (horizontal, fixed)
	var prev := Vector2.ZERO
	var prev_front := false
	for i in 73:
		var b := deg_to_rad(i * 5.0)
		var p := c + Vector3(sin(b), 0, -cos(b)) * R
		var s := _scr(p)
		var fr := _front(p, c)
		if i > 0:
			draw_line(prev, s, Color(0.05, 0.05, 0.06, (0.2 if fr else 0.09) * a), 2.6, true)       # dark under-line: it reads on snow and sand
			draw_line(prev, s, Color(CREAM.r, CREAM.g, CREAM.b, (0.4 if fr else 0.18) * a), 1.0, true)
		prev = s
		prev_front = fr
	# bright arc round the nose, ticks fixed to the compass
	var pts := PackedVector2Array()
	for k in 31:
		var bd := hdg - 15.0 + k
		var b := deg_to_rad(bd)
		pts.append(_scr(c + Vector3(sin(b), 0, -cos(b)) * R))
	draw_polyline(pts, Color(0.05, 0.05, 0.06, 0.4 * a), 4.2, true)
	draw_polyline(pts, Color(CREAM.r, CREAM.g, CREAM.b, 0.9 * a), 2.0, true)
	var t0 := ceilf((hdg - 15.0) / 5.0) * 5.0
	var tk := t0
	while tk <= hdg + 15.0:
		var b := deg_to_rad(tk)
		var d := Vector3(sin(b), 0, -cos(b))
		var big := posmod(tk, 15.0) < 0.5
		draw_line(_scr(c + d * R), _scr(c + d * (R * (1.0 - (0.07 if big else 0.04)))), Color(CREAM.r, CREAM.g, CREAM.b, 0.8 * a), 1.5, true)
		tk += 5.0
	for l in [["N", 0.0], ["E", 90.0], ["S", 180.0], ["W", 270.0]]:
		var b := deg_to_rad(l[1])
		var p := c + Vector3(sin(b), 0, -cos(b)) * R * 1.09
		var s := _scr(p)
		var al := (0.75 if _front(p, c) else 0.4) * a
		draw_string(font, s + Vector2(-5, 5), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(CREAM.r, CREAM.g, CREAM.b, al))
	# nose heading number, just outside the ring at the nose
	var hb := deg_to_rad(hdg)
	var ns := _scr(c + Vector3(sin(hb), 0, -cos(hb)) * R * 1.16)
	_label(ns, "%03d" % roundi(hdg), CREAM, a, 14)
	# --- pitch ring: upright, through the nose
	var n3 := Vector3(cos(core.h), 0, -sin(core.h))
	var pr := R * 0.82
	prev = Vector2.ZERO
	for i in 73:
		var t := deg_to_rad(i * 5.0)
		var p := c + (n3 * cos(t) + Vector3.UP * sin(t)) * pr
		var s := _scr(p)
		if i > 0:
			draw_line(prev, s, Color(0.05, 0.05, 0.06, (0.18 if _front(p, c) else 0.07) * a), 2.6, true)
			draw_line(prev, s, Color(PITCH.r, PITCH.g, PITCH.b, (0.38 if _front(p, c) else 0.16) * a), 1.0, true)
		prev = s
	var pd := rad_to_deg(core.pitch)
	pts = PackedVector2Array()
	for k in 31:
		var t := deg_to_rad(pd - 15.0 + k)
		pts.append(_scr(c + (n3 * cos(t) + Vector3.UP * sin(t)) * pr))
	draw_polyline(pts, Color(0.05, 0.05, 0.06, 0.4 * a), 4.2, true)
	draw_polyline(pts, Color(PITCH.r, PITCH.g, PITCH.b, 0.9 * a), 2.0, true)
	tk = ceilf((pd - 15.0) / 5.0) * 5.0
	while tk <= pd + 15.0:
		var t := deg_to_rad(tk)
		var d := n3 * cos(t) + Vector3.UP * sin(t)
		var big := absf(tk) < 0.5
		draw_line(_scr(c + d * pr), _scr(c + d * pr * (0.88 if big else 0.94)), Color(PITCH.r, PITCH.g, PITCH.b, 0.85 * a), 2.0 if big else 1.2, true)
		tk += 5.0
	var tp := deg_to_rad(pd)
	var ps := _scr(c + (n3 * cos(tp) + Vector3.UP * sin(tp)) * pr * 0.66)
	_label(ps, "%+d°" % roundi(pd), PITCH, a, 13)
	# --- flight: the yellow line from the nose, where she goes in the next 4 s
	if core.mode == "flight" or core.ho_dir > 0:
		var secs := clampf(R * 2.2 / maxf(core.speed(), 1.0), 0.6, 4.0)
		var path := _path(core, c + n3 * R * 0.55, secs, 16)
		var sp := PackedVector2Array()
		for p in path:
			sp.append(_scr(p))
		draw_polyline(sp, Color(YELLOW.r, YELLOW.g, YELLOW.b, 0.9 * a), 2.0, true)
		draw_circle(sp[sp.size() - 1], 3.5, Color(YELLOW.r, YELLOW.g, YELLOW.b, 0.9 * a))
	# --- height lower left of the ring, speed lower right
	var cs := _scr(c)
	var ex := 0.0
	var ey := 0.0
	for i in 8:
		var b := TAU * i / 8.0
		var s := _scr(c + Vector3(cos(b), 0, sin(b)) * R) - cs
		ex = maxf(ex, absf(s.x))
		ey = maxf(ey, absf(s.y))
	var alt := core.y - float(core.ground.call(core.pos.x, core.pos.y))
	var hl := cs + Vector2(-ex * 0.78, ey * 0.78 + 18.0)
	var sl := cs + Vector2(ex * 0.78, ey * 0.78 + 18.0)
	var left := [["%d m" % roundi(maxf(alt, 0.0)), CREAM, a, 15]]
	var climb := core.vy
	if absf(climb) >= 0.5:
		left.append([("↑ %.1f" if climb > 0.0 else "↓ %.1f") % absf(climb), CREAM, a * 0.8, 12])
	_stack(hl, left)
	var sub := ""
	if core.locked():
		sub = "TO FLIGHT…" if core.ho_dir > 0 else "TO HOVER…"
	elif core.mode == "flight":
		sub = "THR %d%%" % roundi(core.thr * 100.0)
	else:
		sub = "HOVER · " + ("CPL" if core.coupled else "DEC")
	_stack(sl, [["%d m/s" % roundi(core.ground_speed()), CREAM, a, 15], [sub, AMBER if core.locked() else CREAM, a * 0.8, 12]])


## lines of text one under another, spaced the same wherever the stack sits: it is kept on screen as one block
## (clamping each line alone squashed them together at the bottom of the screen: Grigor 2026-12-17)
func _stack(p: Vector2, lines: Array) -> void:
	var vs := get_viewport_rect().size
	var y := p.y
	var total := 0.0
	for i in lines.size():
		total += 0.0 if i == 0 else 21.0
	y = clampf(y, 15.0 + 70.0, vs.y - 150.0 - total)
	for ln in lines:
		_label_at(Vector2(p.x, y), String(ln[0]), ln[1], float(ln[2]), int(ln[3]))
		y += 21.0


func _label(p: Vector2, t: String, col: Color, a: float, sz: int) -> void:
	var vs := get_viewport_rect().size
	_label_at(Vector2(p.x, clampf(p.y, sz + 70.0, vs.y - 150.0)), t, col, a, sz)


## a label with its centre at p (x kept on screen), y as given
func _label_at(p: Vector2, t: String, col: Color, a: float, sz: int) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var vs := get_viewport_rect().size
	var q := p + Vector2(-w * 0.5, sz * 0.35)
	q.x = clampf(q.x, 10.0, vs.x - w - 10.0)
	draw_string_outline(font, q, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 3, Color(0.05, 0.05, 0.06, 0.55 * a))
	draw_string(font, q, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(col.r, col.g, col.b, a))


## where she will be: velocity swinging with the turn, climb kept
func _path(core: FlightCore, start: Vector3, secs: float, n: int) -> Array:
	var out := []
	var p := start
	var v := Vector3(core.vel.x, core.vy, core.vel.y)
	var dt := secs / n
	out.append(p)
	for i in n:
		v = v.rotated(Vector3.UP, core.yaw_rate * dt)
		p += v * dt
		out.append(p)
	return out


## hover: the yellow pad on the ground under her and the line along the ground where she drifts (3D, under the hull)
func _ground_marks(f: Dictionary) -> void:
	var core: FlightCore = f["core"]
	if core.mode != "hover" or core.ho_dir > 0:
		return
	var R := ring_r(f)
	var a := alpha
	var col := Color(YELLOW.r, YELLOW.g, YELLOW.b, 0.55 * a)
	var hw: float = main.rig.camera.size / maxf(get_viewport_rect().size.y, 1.0) * 1.6     # about 3 points wide
	var g: Callable = core.ground
	var spd := core.speed()
	# the pad moves off centre with her own motion (ahead -> nose, back -> tail, slide -> side), full at 20 m/s
	var off := core.vel / maxf(spd, 0.001) * (R * 0.25) * clampf(spd / 20.0, 0.0, 1.0) if spd > 0.05 else Vector2.ZERO
	var c := core.pos + off
	var pr := maxf(R * 0.18, hw * 4.0)
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 41:
		var b := TAU * i / 40.0
		for rr in [pr - hw, pr + hw]:
			var x: float = c.x + cos(b) * rr
			var z: float = c.y + sin(b) * rr
			_im.surface_set_color(col)
			_im.surface_add_vertex(Vector3(x, float(g.call(x, z)) + 0.15, z))
	_im.surface_end()
	if spd < 0.8:
		return
	# the drift line: 3 s ahead along the ground
	var pts := []
	var p := c
	var v := core.vel
	for i in 13:
		pts.append(p)
		v = v.rotated(-core.yaw_rate * 0.25)
		p += v * 0.25
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in pts.size():
		var q: Vector2 = pts[i]
		var d: Vector2 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var nrm := Vector2(-d.y, d.x) * hw
		for s in [-1.0, 1.0]:
			var x: float = q.x + nrm.x * s
			var z: float = q.y + nrm.y * s
			_im.surface_set_color(Color(col.r, col.g, col.b, col.a * (1.0 - float(i) / pts.size() * 0.6)))
			_im.surface_add_vertex(Vector3(x, float(g.call(x, z)) + 0.15, z))
	_im.surface_end()
