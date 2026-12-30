extends Control
## Version 2's flight ring (scripts/flight_ring.gd, Grigor's "final hub" of 2026-11-21) brought into Version 3 in the
## device style (12-21, Grigor: the V2 flying "was pretty good"). Round the flying Brask:
##  - a fixed compass ring (N points north), bright only +-15 deg round the nose, ticks every 5 deg, N E S W, heading
##  - an upright pitch ring through the nose, bright +-15 deg round the nose pitch, its number
##  - FLIGHT: her path ahead over the land, and whether she meets the ground (Version 1's, 12-29)
##  - HOVER: the spot on the ground under her, as big as she is, teal if she can set down there, red if not; a thread
##    down to it; on the move the line to where she would come to rest (3D, so the hull covers it)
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
var _plates: Array = []             # darker ones under IMPACT, CLEAR TO LAND: words that must be read at a glance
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
	m.no_depth_test = true             # flat on the pad it fought with the paving for the same depth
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


## FLY BY THE MOMENT (Grigor 12-30 "thinner and less visible isn't the only solution. Think ... what I'm trying to
## achieve"): each part shows when it answers a question he has right then, and is gone otherwise.
## - which way she points / her nose: the compass and pitch rings, only while a finger is on a stick (or she is
##   handing over between HOVER and FLIGHT), fading out 1.2 s after he lets go
## - where she comes down: the spot under her and the line to it only when she is low (under ~30 m), a small spot that
##   opens to her own size in the last few metres, where the size matters
## - height and speed: always, small
var steer := 0.0
var low := 0.0
var _steer_hold := 0.0
const SPOT_SMALL := 3.0          # m: the spot under her while she is up (her full size only in the last metres)
const LOW_TOP := 30.0            # m: under this the ground spot and drop line come in


func _moment(delta: float) -> void:
	var core = main.get("core")
	var hud = main.get("hud")
	var busy: bool = hud != null and (hud.stick_on or hud.hstick_on) or core != null and (core.locked() or core.pilot)
	if busy:
		_steer_hold = 1.2
	else:
		_steer_hold = maxf(0.0, _steer_hold - delta)
	steer = move_toward(steer, 1.0 if _steer_hold > 0.0 else 0.0, delta * (4.0 if _steer_hold > 0.0 else 1.6))
	var alt := 999.0
	if core != null:
		alt = core.y - float(core.ground.call(core.pos.x, core.pos.y))
	low = move_toward(low, clampf((LOW_TOP - alt) / 8.0, 0.0, 1.0), delta * 2.0)


func _process(delta: float) -> void:
	_moment(delta)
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
	_plates.clear()
	var core: FlightCore = main.core
	var R := ring_r()
	var c := centre()
	var a := alpha * steer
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
			_seg(prev, s, Color(0.05, 0.05, 0.06, (0.1 if fr else 0.04) * a), lw * 2.0)
			_seg(prev, s, V3Style.a(T, (0.26 if fr else 0.1) * a), lw)
		prev = s
	var pts := PackedVector2Array()
	for k in 31:
		var b := deg_to_rad(hdg - 15.0 + k + NO)
		pts.append(_scr(c + Vector3(sin(b), 0, -cos(b)) * R))
	_poly(pts, Color(0.05, 0.05, 0.06, 0.22 * a), lw * 2.6)
	_poly(pts, V3Style.a(T, 0.75 * a), lw * 1.2)
	var tk := ceilf((hdg - 15.0) / 5.0) * 5.0
	while tk <= hdg + 15.0:
		var b := deg_to_rad(tk + NO)
		var d := Vector3(sin(b), 0, -cos(b))
		var big := posmod(tk, 15.0) < 0.5
		_seg(_scr(c + d * R), _scr(c + d * (R * (1.0 - (0.07 if big else 0.04)))), V3Style.a(T, 0.6 * a), lw)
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
			_seg(prev, s, Color(0.05, 0.05, 0.06, (0.08 if _front(p, c) else 0.03) * a), lw * 2.0)
			_seg(prev, s, V3Style.a(P, (0.22 if _front(p, c) else 0.08) * a), lw)
		prev = s
	var pd := rad_to_deg(core.pitch)
	pts = PackedVector2Array()
	for k in 31:
		var t := deg_to_rad(pd - 15.0 + k)
		pts.append(_scr(c + (n3 * cos(t) + Vector3.UP * sin(t)) * pr))
	_poly(pts, Color(0.05, 0.05, 0.06, 0.22 * a), lw * 2.6)
	_poly(pts, V3Style.a(P, 0.75 * a), lw * 1.2)
	tk = ceilf((pd - 15.0) / 5.0) * 5.0
	while tk <= pd + 15.0:
		var t := deg_to_rad(tk)
		var d := n3 * cos(t) + Vector3.UP * sin(t)
		var big := absf(tk) < 0.5
		_seg(_scr(c + d * pr), _scr(c + d * pr * (0.88 if big else 0.94)), V3Style.a(P, 0.65 * a), lw * (1.4 if big else 1.0))
		tk += 5.0
	var tp := deg_to_rad(pd)
	_label(_scr(c + (n3 * cos(tp) + Vector3.UP * sin(tp)) * pr * 0.66), "%+d°" % roundi(pd), P, a, 9.5)
	a = alpha
	# --- where she is going (FLIGHT) or the ground under her (HOVER)
	if core.mode == "flight" or core.ho_dir > 0:
		_draw_path(core, c + n3 * R * 0.45, a, lw)
	else:
		_draw_drop(core, a, lw)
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
	var left := [["%d m" % roundi(maxf(alt, 0.0)), T, a * 0.85, 14.0]]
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
	_stack(sl, [["%d m/s" % roundi(core.ground_speed()), T, a * 0.85, 14.0], [sub, Y if (core.locked() or core.pilot) else T, a * 0.75, 9.5]])
	if not _ti.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _ti, _tp, _tc)
	# Grigor's recording 12-24: the heading number sat on the height, and the speed over the ship's shadow. The height
	# and speed blocks get a faint smoke card and always win; a ring label that would touch one is left out.
	var keep: Array[Rect2] = []
	for lb in _labels:
		if int(lb[5]) == 2:
			keep.append(_label_rect(lb).grow(V3Style.pt(3)))
	for g in _plates:
		draw_style_box(V3Style.box(V3Style.a(V3Style.SMOKE, 0.62 * alpha), Color(0, 0, 0, 0), 5), g)
	for g in _cards:
		var cr: Rect2 = g
		draw_style_box(V3Style.box(V3Style.a(V3Style.SMOKE, 0.32 * alpha), Color(0, 0, 0, 0), 6), cr)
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
	var gap := V3Style.pt(16)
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


# ------------------------------------------------------------------ the path ahead (Version 1's pathl.js; Grigor 12-29: "In
# flight, it was showing me forward and it was showing me if I was going to hit the ground")
## Seconds and metres ahead at her real height, bending with her turn. Cream = clear, amber = close over the ground,
## red = she meets it: a cross on the spot with the seconds left, or, when that spot is off the screen (it mostly is at
## speed), an arrow where the line leaves the screen that says the same.
const HIT_M := 2.0
const CLOSE_M := 14.0
const LAB_M := 60.0                  # under this the closest pass says its clearance
const STEPS_N := 48
var path := {}                      # {pts, clr, kind, t, m, i}: the last look ahead (tests read it)
var _path_t := 0.0


## how high something stands at x, z (buildings, the butte, trees), over the bare ground
func tall_at(x: float, z: float) -> float:
	var h: float = main.core.ground.call(x, z)
	var p := Vector2(x, z)
	if ValleyMap.BUTTE.has_point(p):
		return h + 14.0
	if p.distance_to(ValleyMap.MESA) < 45.0:
		return h + 30.0
	var up := 0.0
	if main.ground.has_method("kinds_at") and main.ground.kinds_at(x, z).r > 0.45:
		up = 9.0
	for r in _big:
		if r.has_point(p):
			up = maxf(up, 7.0)
			break
	return h + up


var _big: Array[Rect2] = []
var _big_n := -1
func look_ahead() -> void:
	var core: FlightCore = main.core
	if _big_n != main.scatter.solids.size():        # the houses and sheds; fence posts and crates don't matter to her
		_big_n = main.scatter.solids.size()
		_big.clear()
		for r in main.scatter.solids:
			if r.size.x > 2.0 and r.size.y > 2.0:
				_big.append(r.grow(2.0))
	var sp: float = core.ground_speed()
	path = {}
	if sp < 1.2 and absf(core.vy) < 0.5:
		return
	var secs := clampf(60.0 / maxf(sp, 1.0), 4.0, 8.0) if sp < 25.0 else minf(14.0, 1600.0 / sp)
	var p := Vector3(core.pos.x, core.y, core.pos.y)
	var v := Vector3(core.vel.x * core.speed_k, core.vy, core.vel.y * core.speed_k)
	var yaw := core.yaw_rate
	var dt := secs / STEPS_N
	var pts := [p]
	var clr := [99.0]
	var lowc := INF
	var li := 0
	var hit := -1
	for i in STEPS_N:
		yaw *= exp(-dt / 5.0)                        # nobody holds a turn for ever
		v = v.rotated(Vector3.UP, yaw * dt)
		p += v * dt
		var c := p.y - tall_at(p.x, p.z)
		if c < HIT_M and (v.y < -0.3 or c < clr[-1] - 0.05):
			var was: float = clr[-1]
			var k := clampf((was - HIT_M) / maxf(was - c, 0.01), 0.0, 1.0)
			pts.append((pts[-1] as Vector3).lerp(p, k))
			clr.append(HIT_M)
			hit = i + 1
			break
		pts.append(p)
		clr.append(c)
		if c < lowc and i > 1:
			lowc = c
			li = i + 1
	if hit >= 0:
		path = {"pts": pts, "clr": clr, "kind": "hit", "t": hit * dt, "m": 0.0, "i": hit}
	else:
		path = {"pts": pts, "clr": clr, "kind": "close" if lowc < CLOSE_M else "clear", "t": li * dt, "m": lowc, "i": li}


func _draw_path(core: FlightCore, from: Vector3, a: float, lw: float) -> void:
	var w = main.play.wear if main.get("play") != null else null
	if w != null and w.has_method("sees_ahead") and not w.sees_ahead():
		if w.faults.has("computer"):
			_plate(_scr(from + Vector3(core.nose().x, 0, core.nose().y) * ring_r()), "NO PATH: COMPUTER DOWN", V3Style.DANGER, a)
		return
	if main.get("_landing") == true:
		return
	_path_t -= get_process_delta_time()
	if _path_t <= 0.0 or path.is_empty():
		_path_t = 0.1
		look_ahead()
	if path.is_empty():
		return
	var pts: Array = path["pts"]
	var clr: Array = path["clr"]
	var safe := _safe()
	var here := Vector2(core.pos.x, core.pos.y)
	var nose := core.vel.normalized()
	var prev := _scr(from)
	var out_at := Vector2.INF                 # where the line leaves the screen, and which way
	var out_d := Vector2.ZERO
	var gap: float = _cam().size / 7.0            # m between the drop marks
	var run := 0.0
	var last: Vector3 = from
	var n := pts.size()
	var red: bool = path["kind"] == "hit"
	for i in range(1, n):
		var p: Vector3 = pts[i]
		if (Vector2(p.x, p.z) - here).dot(nose) < Vector2(from.x - here.x, from.z - here.y).length() + 1.0 and i < n - 1:
			continue                              # still under her hull
		var far := float(i) / n
		var col := V3Style.TEXT
		if red and far > 0.35 or clr[i] < HIT_M:
			col = V3Style.DANGER
		elif red or clr[i] < CLOSE_M:
			col = V3Style.AMBER
		# whole metres to the edge can lie in one step: cut it fine so the drop marks sit evenly
		var seg := last.distance_to(p)
		var k0 := 0.0
		while run + seg * (1.0 - k0) >= gap and out_at == Vector2.INF:
			k0 += (gap - run) / maxf(seg, 0.01)
			run = 0.0
			_drop_mark(last.lerp(p, k0), col, a * (0.55 - 0.3 * far), lw)
		run += seg * (1.0 - k0)
		var s := _scr(p)
		if out_at == Vector2.INF:
			if not safe.has_point(s):
				out_d = (s - prev).normalized()
				out_at = _edge(prev, s, safe)
			var to := out_at if out_at != Vector2.INF else s
			var th := lw * lerpf(1.8, 1.1, far)
			_seg(prev, to, Color(0.05, 0.05, 0.06, 0.3 * a), th + lw * 1.4)
			_seg(prev, to, V3Style.a(col, (0.8 - 0.3 * far) * a), th)
		prev = s
		last = p
	var at: Vector3 = pts[int(path["i"])]
	var says := ""
	var tint := V3Style.TEXT
	match String(path["kind"]):
		"hit":
			says = "IMPACT %d s" % maxi(1, roundi(float(path["t"])))
			tint = V3Style.DANGER
		"close":
			says = "%d m CLEAR" % roundi(maxf(float(path["m"]), 0.0))
			tint = V3Style.AMBER
		_:
			if float(path["m"]) < LAB_M:
				says = "%d m CLEAR" % roundi(float(path["m"]))
	var sp := _scr(at)
	var seen := safe.has_point(sp) and out_at == Vector2.INF or safe.has_point(sp) and sp.distance_to(_scr(from)) < out_at.distance_to(_scr(from))
	if red and seen:
		_impact(at, a, lw)
	if out_at != Vector2.INF:
		_arrow(out_at, out_d, tint, a)
	if says != "":
		if seen:
			_plate(sp + Vector2(0, -V3Style.pt(20)), says, tint, a)
		elif out_at != Vector2.INF:
			_plate(out_at - out_d * V3Style.pt(30) + Vector2(0, V3Style.pt(18)), says, tint, a)


## the part of the screen that is his to look at: under the top bar, over the sticks
func _safe() -> Rect2:
	var vs := _vs()
	return Rect2(V3Style.pt(16), V3Style.pt(112), vs.x - V3Style.pt(32), vs.y - V3Style.pt(112 + 190))


func _edge(a: Vector2, b: Vector2, r: Rect2) -> Vector2:
	var k := 1.0
	var d := b - a
	if d.x > 0.01: k = minf(k, (r.end.x - a.x) / d.x)
	if d.x < -0.01: k = minf(k, (r.position.x - a.x) / d.x)
	if d.y > 0.01: k = minf(k, (r.end.y - a.y) / d.y)
	if d.y < -0.01: k = minf(k, (r.position.y - a.y) / d.y)
	return a + d * clampf(k, 0.0, 1.0)


## a faint thread from the line down to the ground with a small flat ring on it: how high she passes there
func _drop_mark(p: Vector3, col: Color, a: float, lw: float) -> void:
	var g := Vector3(p.x, main.core.ground.call(p.x, p.z), p.z)
	var s0 := _scr(p)
	var s1 := _scr(g)
	if not Rect2(Vector2.ZERO, _vs()).has_point(s0):
		return
	var ln := s0.distance_to(s1)
	var d := V3Style.pt(5)
	var k := 0.0
	while k < ln:
		_seg(s0.lerp(s1, k / maxf(ln, 0.01)), s0.lerp(s1, minf(k + d * 0.55, ln) / maxf(ln, 0.01)), V3Style.a(col, a), lw)
		k += d
	_flat_ring(g, V3Style.pt(4) * _cam().size / maxf(_vs().y, 1.0), V3Style.a(col, a * 1.4), lw * 1.3, 10)


func _flat_ring(g: Vector3, r: float, col: Color, w: float, n := 28) -> void:
	var prev := _scr(g + Vector3(r, 0, 0))
	for i in range(1, n + 1):
		var b := TAU * i / n
		var s := _scr(g + Vector3(cos(b) * r, 0, sin(b) * r))
		_seg(prev, s, col, w)
		prev = s


func _impact(at: Vector3, a: float, lw: float) -> void:
	var g := Vector3(at.x, main.core.ground.call(at.x, at.z), at.z)
	var mpp: float = _cam().size / maxf(_vs().y, 1.0)
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
	_flat_ring(g, V3Style.pt(15) * mpp, Color(0.05, 0.05, 0.06, 0.6 * a), lw * 5.0)
	_flat_ring(g, V3Style.pt(15) * mpp, V3Style.a(V3Style.DANGER, a), lw * 2.6)
	_flat_ring(g, V3Style.pt(15 + 7 * beat) * mpp, V3Style.a(V3Style.DANGER, a * (1.0 - beat)), lw * 1.6)
	var s := _scr(g)
	var x := V3Style.pt(6)
	for d in [Vector2(x, x), Vector2(x, -x)]:
		_seg(s - d, s + d, Color(0.05, 0.05, 0.06, 0.7 * a), lw * 5.0)
		_seg(s - d, s + d, V3Style.a(V3Style.DANGER, a), lw * 2.8)


func _arrow(at: Vector2, d: Vector2, col: Color, a: float) -> void:
	var n := Vector2(-d.y, d.x)
	var l := V3Style.pt(13)
	var i := _tp.size()
	for e in [[1.35, Color(0.05, 0.05, 0.06, 0.7 * a)], [1.0, V3Style.a(col, a)]]:
		var k: float = e[0]
		i = _tp.size()
		_tp.append_array([at + d * l * 0.3 * k, at - d * l * 0.75 * k + n * l * 0.6 * k, at - d * l * 0.75 * k - n * l * 0.6 * k])
		_tc.append_array([e[1], e[1], e[1]])
		_ti.append_array([i, i + 1, i + 2])


## words on a dark card, always whole and on screen
func _plate(p: Vector2, t: String, col: Color, a: float) -> void:
	var safe := _safe().grow_individual(0, -V3Style.pt(4), 0, -V3Style.pt(4))
	_label_at(Vector2(p.x, clampf(p.y, safe.position.y, safe.end.y)), t, col.lightened(0.35), a * 0.9, 10.0, 2)
	if p.y > _vs().y * 0.62:                      # beside the height buttons / the right thumb, not under them
		_labels[-1][0].x = minf(p.x, _vs().x - V3Style.pt(132) - _label_rect(_labels[-1]).size.x * 0.5)
	_plates.append(_label_rect(_labels[-1]).grow_individual(V3Style.pt(6), V3Style.pt(4), V3Style.pt(6), V3Style.pt(4)))


# ------------------------------------------------------------------ hover: the ground below ("when I'm hovering, it was
# showing me where the ground is below")
var spot_why := ""                   # what is in the way of setting down there ("" = clear)
var _spot_t := 0.0
var _spot_on := false


func _spot_col() -> Color:
	return V3Style.TEAL.lightened(0.25) if spot_why == "" else V3Style.DANGER


## a thread from her belly to the ground with a rung every 10 m, and what the spot below is like
func _draw_drop(core: FlightCore, a: float, lw: float) -> void:
	_spot_t -= get_process_delta_time()
	var g: float = core.ground.call(core.pos.x, core.pos.y)
	var alt := core.y - g
	if _spot_t <= 0.0 and main.get("play") != null and main.play.has_method("land_check"):
		_spot_t = 0.25
		var chk: Dictionary = main.play.land_check(core.pos)
		spot_why = "" if chk["ok"] else String(chk.get("why", "not here"))
	if alt < 3.0 or low <= 0.01:
		return
	a *= low
	var col := _spot_col()
	var gp := Vector3(core.pos.x, g, core.pos.y)
	var s1 := _scr(gp)
	var y := core.y - 0.5
	var step := 2.5 if alt < 40.0 else 5.0
	while y > g:
		var s := _scr(Vector3(gp.x, y, gp.z))
		var e := _scr(Vector3(gp.x, maxf(y - step * 0.6, g), gp.z))
		_seg(s, e, Color(0.05, 0.05, 0.06, 0.2 * a), lw * 2.4)
		_seg(s, e, V3Style.a(col, 0.65 * a), lw)
		y -= step
	y = g + 10.0
	while y < core.y - 2.0:
		var m := _scr(Vector3(gp.x, y, gp.z))
		_seg(m - Vector2(V3Style.pt(4), 0), m + Vector2(V3Style.pt(4), 0), V3Style.a(col, 0.65 * a), lw)
		y += 10.0
	var x := V3Style.pt(5)
	_seg(s1 - Vector2(x, 0), s1 + Vector2(x, 0), V3Style.a(col, 0.8 * a), lw * 1.2)
	_seg(s1 - Vector2(0, x * 0.6), s1 + Vector2(0, x * 0.6), V3Style.a(col, 0.8 * a), lw * 1.2)
	if _safe().has_point(s1) and alt < 20.0:
		var lowp := s1 + Vector2(0, _spot_r() * 0.574 * _vs().y / maxf(_cam().size, 1.0))      # the ring's near edge (the camera looks down 35 deg)
		_plate(lowp + Vector2(0, V3Style.pt(15)), "CLEAR TO LAND" if spot_why == "" else spot_why.to_upper(), col, a)


## the ring on the ground is as big as she is
func _spot_r() -> float:
	return maxf(main.sk.plan.x, main.sk.plan.y)


## hover: the pad on the ground under her and the line along the ground where she drifts (3D, under the hull)
func _ground_marks() -> void:
	var core: FlightCore = main.core
	if core.mode != "hover" or core.ho_dir > 0:
		if _pad_key.x != INF:
			_im.clear_surfaces()
			_pad_key = Vector4(INF, 0, 0, 0)
		return
	var hw: float = _cam().size / maxf(_vs().y, 1.0) * V3Style.pt(0.7)      # (12-30 NOTE "too thick": was 1.5)
	var g: Callable = core.ground
	var spd := core.speed()
	var c := core.pos
	var alt := core.y - float(g.call(c.x, c.y))
	var pr := lerpf(_spot_r(), SPOT_SMALL, clampf((alt - 3.0) / 6.0, 0.0, 1.0))   # her size only in the last metres
	var col := V3Style.a(_spot_col(), 0.55 * alpha * low * clampf(alt / 4.0, 0.0, 1.0))
	var key := Vector4(c.x, c.y, snappedf(col.a, 0.1) + (10.0 if spot_why == "" else 0.0) + snappedf(pr, 0.5) * 100.0, spd)
	if _pad_key.x != INF and Vector2(key.x, key.y).distance_to(Vector2(_pad_key.x, _pad_key.y)) < 0.1 and key.z == _pad_key.z \
			and (spd < 1.5) == (_pad_key.w < 1.5) and absf(spd - _pad_key.w) < 1.0:
		return
	_pad_key = key
	_im.clear_surfaces()
	var edge := V3Style.a(V3Style.SMOKE, 0.55 * col.a)
	for band in [[-1.8, -1.0, edge], [-1.0, 1.0, col], [1.0, 1.8, edge]]:      # side by side, not on top of each other: nothing decides their order
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in 41:
			var b := TAU * i / 40.0
			for rr in [pr + hw * float(band[0]), pr + hw * float(band[1])]:
				var x: float = c.x + cos(b) * rr
				var z: float = c.y + sin(b) * rr
				_im.surface_set_color(band[2])
				_im.surface_add_vertex(Vector3(x, float(g.call(x, z)) + 0.15, z))
		_im.surface_end()
	if spd < 1.5:
		return
	# on the move: along the ground to where she would come to rest if he let go now, a small ring there
	var pts := []
	var stop: Vector2 = core.vel * maxf(1.0 / 0.65, spd / (1.7 * core.P.hover_acc))
	for i in 13:
		pts.append(c + stop * i / 12.0)
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 25:
		var b := TAU * i / 24.0
		for rr in [2.6 - hw, 2.6 + hw]:
			var e: Vector2 = c + stop + Vector2(cos(b), sin(b)) * rr
			_im.surface_set_color(col)
			_im.surface_add_vertex(Vector3(e.x, float(g.call(e.x, e.y)) + 0.15, e.y))
	_im.surface_end()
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
