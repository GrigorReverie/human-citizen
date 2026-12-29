extends Control
## Version 2's flight ring (scripts/flight_ring.gd, Grigor's "final hub" of 2026-11-21) brought into Version 3 in the
## device style (12-21, Grigor: the V2 flying "was pretty good"). Round the flying Brask:
##  - a fixed compass ring (N points north), bright only +-15 deg round the nose, ticks every 5 deg, N E S W, heading
##  - an upright pitch ring through the nose, bright +-15 deg round the nose pitch, its number
##  - FLIGHT: the amber line from the nose of where she goes in the next few seconds
##  - HOVER: an amber pad on the ground under her and the line she drifts along (3D, so the hull covers it)
##  - height lower left of the ring (and the climb), speed lower right with HOVER · CPL / DEC, THR % or TO FLIGHT...
## Hidden while a ring or the device is open, while Ines flies her it stays (it shows what she is doing).
## YOU > Flight ring turns it off (link ring=0).

const PIVOT := Vector3(0, 5, 0)     # ring centre on the ship (Version 2's Flight.PIVOT)
const SHIP_R := 34.0                # m, ring radius round the 58 m Brask
const MIN_RING_PT := 84.0          # smallest ring radius on screen (points): ticks and numbers stay readable

var main: Node3D
var alpha := 0.0
# Phone budget (12-21 stability round): every line of the ring goes into ONE triangle array (one draw), the labels
# after it (one font); antialiased draw_line calls were ~35 draws and ~5500 canvas objects a frame
var _tp := PackedVector2Array()
var _tc := PackedColorArray()
var _ti := PackedInt32Array()
var _cards: Array = []              # faint smoke cards behind the height and speed blocks
var _labels: Array = []              # [pos, text, colour, alpha, size] drawn after the lines
var _pad_key := Vector4(INF, 0, 0, 0)  # the ground pad is rebuilt only when it moved
var _ground: MeshInstance3D
var _im: ImmediateMesh


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_im = ImmediateMesh.new()
	_ground = MeshInstance3D.new()
	_ground.name = "FlightRingGround"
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


func _on() -> bool:
	var hud = main.get("hud")
	if main.get("core") == null or main.get("ship") == null or main.flight.phase != "air" or not bool(main.get("flight_ring_on")):
		return false
	if hud == null or not hud.visible or hud.hidden_t > 0.0 or hud.ring_open or hud.device.is_open():
		return false
	return true


func _process(delta: float) -> void:
	alpha = move_toward(alpha, 1.0 if _on() else 0.0, delta * 2.5)
	visible = alpha > 0.01
	if visible and main.get("core") != null and main.get("ship") != null:
		_ground_marks()
	elif _pad_key.x != INF:
		_im.clear_surfaces()
		_pad_key = Vector4(INF, 0, 0, 0)
	if visible:
		queue_redraw()


# ------------------------------------------------------------------ one batch of lines
func _seg(a: Vector2, b: Vector2, col: Color, w := 1.0) -> void:
	var d := b - a
	if d.length_squared() < 0.0001 or col.a <= 0.003:
		return
	var n := Vector2(-d.y, d.x).normalized() * (w * 0.5)
	var i := _tp.size()
	_tp.append_array([a + n, b + n, b - n, a - n])
	_tc.append_array([col, col, col, col])
	_ti.append_array([i, i + 1, i + 2, i, i + 2, i + 3])


func _poly(pts: PackedVector2Array, col: Color, w := 1.0) -> void:
	for k in pts.size() - 1:
		_seg(pts[k], pts[k + 1], col, w)


func _disc(c: Vector2, r: float, col: Color) -> void:
	var i := _tp.size()
	_tp.append(c)
	_tc.append(col)
	for k in 13:
		var a := TAU * k / 12.0
		_tp.append(c + Vector2(cos(a), sin(a)) * r)
		_tc.append(col)
	for k in 12:
		_ti.append_array([i, i + 1 + k, i + 2 + k])


func _cam() -> Camera3D:
	return main.rig.camera


func _vs() -> Vector2:
	return get_viewport_rect().size


## round the ship, never wider than the screen, never so small the ticks run together
func ring_r() -> float:
	var vs := _vs()
	var w_m: float = _cam().size * vs.x / maxf(vs.y, 1.0)
	var r := clampf(w_m * 0.4, 8.0, SHIP_R if main.sk.id == "brask" else 15.0)
	var px_per_m: float = vs.y / maxf(_cam().size, 0.01)
	return maxf(r, minf(V3Style.pt(MIN_RING_PT) / px_per_m, w_m * 0.4))


func _scr(p: Vector3) -> Vector2:
	return _cam().unproject_position(p)


func _front(p: Vector3, c: Vector3) -> bool:
	var fwd := -_cam().global_transform.basis.z
	return (p - c).dot(fwd) < 0.0


func centre() -> Vector3:
	var core: FlightCore = main.core
	return Vector3(core.pos.x, core.y - 1.0, core.pos.y) + (PIVOT if main.sk.id == "brask" else Vector3(0, 3.6, 0))


func _draw() -> void:
	if not visible or main.get("core") == null:
		return
	_tp.clear()
	_tc.clear()
	_ti.clear()
	_labels.clear()
	_cards.clear()
	var core: FlightCore = main.core
	var R := ring_r()
	var c := centre()
	var a := alpha
	var T := V3Style.TEXT
	var P := V3Style.TEAL.lightened(0.45)
	var Y := V3Style.AMBER
	var lw := maxf(1.0, V3Style.pt(0.9))
	var hdg := posmod(90.0 - rad_to_deg(core.h) - ValleyMap.NORTH_DEG, 360.0)     # 0 = the game's north (screen up)
	var NO := ValleyMap.NORTH_DEG
	# --- compass ring (horizontal, fixed)
	var prev := Vector2.ZERO
	for i in 73:
		var b := deg_to_rad(i * 5.0)
		var p := c + Vector3(sin(b), 0, -cos(b)) * R
		var s := _scr(p)
		var fr := _front(p, c)
		if i > 0:
			_seg(prev, s, Color(0.05, 0.05, 0.06, (0.2 if fr else 0.09) * a), lw * 2.6)
			_seg(prev, s, V3Style.a(T, (0.4 if fr else 0.18) * a), lw)
		prev = s
	var pts := PackedVector2Array()
	for k in 31:
		var b := deg_to_rad(hdg - 15.0 + k + NO)
		pts.append(_scr(c + Vector3(sin(b), 0, -cos(b)) * R))
	_poly(pts, Color(0.05, 0.05, 0.06, 0.4 * a), lw * 4.2)
	_poly(pts, V3Style.a(T, 0.9 * a), lw * 2.0)
	var tk := ceilf((hdg - 15.0) / 5.0) * 5.0
	while tk <= hdg + 15.0:
		var b := deg_to_rad(tk + NO)
		var d := Vector3(sin(b), 0, -cos(b))
		var big := posmod(tk, 15.0) < 0.5
		_seg(_scr(c + d * R), _scr(c + d * (R * (1.0 - (0.07 if big else 0.04)))), V3Style.a(T, 0.8 * a), lw * 1.5)
		tk += 5.0
	for l in [["N", 0.0], ["E", 90.0], ["S", 180.0], ["W", 270.0]]:
		var b := deg_to_rad(l[1] + NO)
		var p := c + Vector3(sin(b), 0, -cos(b)) * R * 1.09
		_label(_scr(p), l[0], T, (0.75 if _front(p, c) else 0.4) * a, 8.5)
	var hb := deg_to_rad(hdg + NO)
	_label(_scr(c + Vector3(sin(hb), 0, -cos(hb)) * R * 1.16), "%03d" % roundi(hdg), T, a, 10, 1)
	# --- pitch ring: upright, through the nose
	var n3 := Vector3(cos(core.h), 0, -sin(core.h))
	var pr := R * 0.82
	prev = Vector2.ZERO
	for i in 73:
		var t := deg_to_rad(i * 5.0)
		var p := c + (n3 * cos(t) + Vector3.UP * sin(t)) * pr
		var s := _scr(p)
		if i > 0:
			_seg(prev, s, Color(0.05, 0.05, 0.06, (0.18 if _front(p, c) else 0.07) * a), lw * 2.6)
			_seg(prev, s, V3Style.a(P, (0.38 if _front(p, c) else 0.16) * a), lw)
		prev = s
	var pd := rad_to_deg(core.pitch)
	pts = PackedVector2Array()
	for k in 31:
		var t := deg_to_rad(pd - 15.0 + k)
		pts.append(_scr(c + (n3 * cos(t) + Vector3.UP * sin(t)) * pr))
	_poly(pts, Color(0.05, 0.05, 0.06, 0.4 * a), lw * 4.2)
	_poly(pts, V3Style.a(P, 0.9 * a), lw * 2.0)
	tk = ceilf((pd - 15.0) / 5.0) * 5.0
	while tk <= pd + 15.0:
		var t := deg_to_rad(tk)
		var d := n3 * cos(t) + Vector3.UP * sin(t)
		var big := absf(tk) < 0.5
		_seg(_scr(c + d * pr), _scr(c + d * pr * (0.88 if big else 0.94)), V3Style.a(P, 0.85 * a), lw * (2.0 if big else 1.2))
		tk += 5.0
	var tp := deg_to_rad(pd)
	_label(_scr(c + (n3 * cos(tp) + Vector3.UP * sin(tp)) * pr * 0.66), "%+d°" % roundi(pd), P, a, 9.5)
	# --- FLIGHT: the amber line from the nose, where she goes in the next seconds
	if core.mode == "flight" or core.ho_dir > 0:
		var secs := clampf(R * 2.2 / maxf(core.speed(), 1.0), 0.6, 4.0)
		var path := _path(core, c + n3 * R * 0.55, secs, 16)
		var sp := PackedVector2Array()
		for p in path:
			sp.append(_scr(p))
		_poly(sp, V3Style.a(Y, 0.9 * a), lw * 2.0)
		_disc(sp[sp.size() - 1], V3Style.pt(2.6), V3Style.a(Y, 0.9 * a))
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
	var hl := cs + Vector2(-ex * 0.78, ey * 0.78 + V3Style.pt(14))
	var sl := cs + Vector2(ex * 0.78, ey * 0.78 + V3Style.pt(14))
	var left := [["%d m" % roundi(maxf(alt, 0.0)), T, a, 20.0]]
	if absf(core.vy) >= 0.5:
		left.append([("↑ %.1f" if core.vy > 0.0 else "↓ %.1f") % absf(core.vy), T, a * 0.8, 9.5])
	_stack(hl, left)
	var sub := ""
	if core.pilot:
		sub = "INES FLYING"
	elif core.locked():
		sub = "TO FLIGHT…" if core.ho_dir > 0 else "TO HOVER…"
	elif core.mode == "flight":
		sub = "THR %d%%" % roundi(core.thr * 100.0)
	else:
		sub = "HOVER · " + ("CPL" if core.coupled else "DEC")
	_stack(sl, [["%d m/s" % roundi(core.ground_speed()), T, a, 20.0], [sub, Y if (core.locked() or core.pilot) else T, a * 0.85, 9.5]])
	if not _ti.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _ti, _tp, _tc)
	# Grigor's recording 12-24: the heading number sat on the height, and the speed over the ship's shadow. The height
	# and speed blocks get a faint smoke card and always win; a ring label that would touch one is left out.
	var keep: Array[Rect2] = []
	for lb in _labels:
		if int(lb[5]) == 2:
			keep.append(_label_rect(lb).grow(V3Style.pt(3)))
	for g in _cards:
		var cr: Rect2 = g
		draw_style_box(V3Style.box(V3Style.a(V3Style.SMOKE, 0.55 * alpha), Color(0, 0, 0, 0), 6), cr)
	for lb in _labels:
		if int(lb[5]) < 2:
			var r := _label_rect(lb)
			var hit := false
			for k in keep:
				if k.intersects(r):
					hit = true
					break
			if hit:
				continue
		_label_now(lb[0], lb[1], lb[2], lb[3], lb[4])


## lines one under another, kept on screen as one block, clear of the top bar and the sticks
func _stack(p: Vector2, lines: Array) -> void:
	var vs := _vs()
	var gap := V3Style.pt(20)
	var total := gap * (lines.size() - 1)
	var y := clampf(p.y, V3Style.pt(110), vs.y - V3Style.pt(190) - total)
	var card := Rect2()
	for ln in lines:
		if String(ln[0]) == "":
			continue
		_label_at(Vector2(p.x, y), String(ln[0]), ln[1], float(ln[2]), float(ln[3]), 2)
		var r := _label_rect(_labels[-1]).grow_individual(V3Style.pt(6), V3Style.pt(2), V3Style.pt(6), V3Style.pt(2))
		card = r if card.size == Vector2.ZERO else card.merge(r)
		y += gap
	if card.size != Vector2.ZERO:
		_cards.append(card)


func _label(p: Vector2, t: String, col: Color, a: float, sz: float, prio := 0) -> void:
	var vs := _vs()
	_label_at(Vector2(p.x, clampf(p.y, V3Style.pt(110), vs.y - V3Style.pt(190))), t, col, a, sz, prio)


## a label with its centre at p (x kept on screen): drawn after the line batch
func _label_at(p: Vector2, t: String, col: Color, a: float, sz: float, prio := 0) -> void:
	_labels.append([p, t, col, a, sz, prio])


## where _label_now will draw a label (same sums)
func _label_rect(lb: Array) -> Rect2:
	var f := V3Style.font(500, 100.0, 0.0)
	var fs := int(round(V3Style.pt(V3Style.size_of(float(lb[4])))))
	var w := f.get_string_size(String(lb[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var vs := _vs()
	var p: Vector2 = lb[0]
	var x := clampf(p.x - w * 0.5, V3Style.pt(8), vs.x - w - V3Style.pt(8))
	return Rect2(Vector2(x, p.y + fs * 0.35 - fs * 0.8), Vector2(w, fs))


func _label_now(p: Vector2, t: String, col: Color, a: float, sz: float) -> void:
	var f := V3Style.font(500, 100.0, 0.0)
	var fs := int(round(V3Style.pt(V3Style.size_of(sz))))
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var vs := _vs()
	var q := p + Vector2(-w * 0.5, fs * 0.35)
	q.x = clampf(q.x, V3Style.pt(8), vs.x - w - V3Style.pt(8))
	# design system: a smoke edge all round so the numbers read on bright sand too
	var e := maxf(1.0, V3Style.pt(1))
	for o in [Vector2(e, 0), Vector2(-e, 0), Vector2(0, e), Vector2(0, -e)]:
		draw_string(f, q + o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, V3Style.a(V3Style.SMOKE, 0.8 * a))
	draw_string(f, q, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, V3Style.a(col, a))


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


## hover: the pad on the ground under her and the line along the ground where she drifts (3D, under the hull)
func _ground_marks() -> void:
	var core: FlightCore = main.core
	if core.mode != "hover" or core.ho_dir > 0:
		if _pad_key.x != INF:
			_im.clear_surfaces()
			_pad_key = Vector4(INF, 0, 0, 0)
		return
	var R := ring_r()
	var col := V3Style.a(V3Style.AMBER, 0.55 * alpha)
	var hw: float = _cam().size / maxf(_vs().y, 1.0) * V3Style.pt(1.2)
	var g: Callable = core.ground
	var spd := core.speed()
	var off := core.vel / maxf(spd, 0.001) * (R * 0.25) * clampf(spd / 20.0, 0.0, 1.0) if spd > 0.05 else Vector2.ZERO
	var c := core.pos + off
	var pr := maxf(R * 0.18, hw * 4.0)
	var key := Vector4(c.x, c.y, snappedf(alpha, 0.1), spd)
	if _pad_key.x != INF and Vector2(key.x, key.y).distance_to(Vector2(_pad_key.x, _pad_key.y)) < 0.3 and key.z == _pad_key.z \
			and (spd < 0.8) == (_pad_key.w < 0.8) and absf(spd - _pad_key.w) < 1.5:
		return
	_pad_key = key
	_im.clear_surfaces()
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
		for sgn in [-1.0, 1.0]:
			var x: float = q.x + nrm.x * sgn
			var z: float = q.y + nrm.y * sgn
			_im.surface_set_color(V3Style.a(col, col.a * (1.0 - float(i) / pts.size() * 0.6)))
			_im.surface_add_vertex(Vector3(x, float(g.call(x, z)) + 0.15, z))
	_im.surface_end()
