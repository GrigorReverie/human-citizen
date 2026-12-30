extends MeshInstance3D
## What a shot looks like (Grigor 2026-12-24: "it was hard to tell when they were shooting. There wasn't much of an
## animation or the rounds or anything of that sort"): the flash and a wisp of smoke at the barrel, a round slow enough
## for the eye to follow with a fading line behind it, and what it does where it lands: dust off the ground, chips and
## sparks off cover, a short burst off a person's clothes. One mesh, redrawn each frame while anything is going on.

const SPEED := 40.0              ## m/s: 12 m takes 0.3 s, long enough to see it go
const TAIL := 2.6                ## m of bright streak
const HALF := 0.075              ## m, half its width
const TRAIL_S := 0.28            ## s the line behind it takes to fade
const FLASH_S := 0.1
const PUFF_MAX := 90             ## a hard cap for the phone

var main: Node3D
var _im := ImmediateMesh.new()
var _puffs: Array = []           ## {p, v, r0, r1, t, T, c, g}
var _bits: Array = []            ## {p, v, t, T, c, w}: chips; hot ones are sparks
var _rng := RandomNumberGenerator.new()
var _drawn := false


func setup(m: Node3D) -> void:
	main = m
	name = "ShotFx"
	mesh = _im
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 200.0
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.render_priority = 100
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = mt
	_rng.seed = 4177


static func fly_time(a: Vector3, b: Vector3) -> float:
	return clampf(a.distance_to(b) / SPEED, 0.08, 0.5)


## anything still going on or left on screen
func busy() -> bool:
	return _drawn or not (_puffs.is_empty() and _bits.is_empty())


func clear() -> void:
	_puffs.clear()
	_bits.clear()


## how light it is on something without a lamp of its own
func _day(c: Color) -> Color:
	var n := clampf(float(main.night), 0.0, 1.0)
	var k := lerpf(1.0, 0.44, n)
	return Color(c.r * k, c.g * k, c.b * lerpf(1.0, 0.52, n), c.a * lerpf(1.0, 0.6, n))


func _ground_colour(p: Vector3) -> Color:
	var k: Color = main.ground.kinds_at(p.x, p.z)
	if k.g > 0.06:
		return Color(0.80, 0.88, 0.92)
	return Color(0.97, 0.70, 0.40).lerp(Color(0.40, 0.33, 0.20), clampf(k.r, 0.0, 1.0)).lerp(Color(0.72, 0.58, 0.44), clampf(k.b, 0.0, 1.0) * 0.6)


func _puff(p: Vector3, v: Vector3, r0: float, r1: float, life: float, c: Color) -> void:
	if _puffs.size() < PUFF_MAX:
		_puffs.append({"p": p, "v": v, "r0": r0, "r1": r1, "t": 0.0, "T": life, "c": c})


func _bit(p: Vector3, v: Vector3, life: float, c: Color, w: float) -> void:
	if _bits.size() < PUFF_MAX:
		_bits.append({"p": p, "v": v, "t": 0.0, "T": life, "c": c, "w": w})


func fired(a: Vector3, dir: Vector3) -> void:
	var c := _day(Color(0.80, 0.70, 0.60, 0.5))
	for i in 2:
		_puff(a + dir * (0.15 + 0.25 * i), dir * (1.1 - 0.4 * i) + Vector3(0, 0.35, 0), 0.07, 0.3 + 0.08 * i, 0.5 + 0.15 * i, c)


## where a round lands. what: "ground" | "wood" | "rock" | "metal" | "body"
func landed(p: Vector3, dir: Vector3, what: String) -> void:
	var back := Vector3(-dir.x, 0.0, -dir.z)
	if what == "body":
		for i in 3:
			_puff(p + dir * 0.1, dir * _rng.randf_range(0.6, 1.6) + _spread(0.7), 0.08, 0.3, 0.38, _day(Color(0.80, 0.70, 0.58, 0.7)))
		for i in 5:
			_bit(p, dir * _rng.randf_range(1.0, 3.0) + _spread(1.4) + Vector3(0, 1.2, 0), 0.4, _day(Color(0.42, 0.30, 0.22, 1.0)), 0.05)
		return
	var g := what == "ground"
	var c: Color = _day(_ground_colour(p) if g else {"wood": Color(0.70, 0.56, 0.40), "metal": Color(0.60, 0.58, 0.56)}.get(what, Color(0.74, 0.66, 0.56)))
	for i in (6 if g else 4):
		var up := _rng.randf_range(0.8, 2.6) if g else _rng.randf_range(0.2, 1.0)
		var v := _spread(0.6) + Vector3(0, up, 0) + (dir * 0.8 if g else back * _rng.randf_range(0.5, 1.4))
		_puff(p + Vector3(0, 0.05, 0), v, 0.10, _rng.randf_range(0.45, 0.8) if g else _rng.randf_range(0.3, 0.55), _rng.randf_range(0.55, 0.95),
			Color(c.r, c.g, c.b, 0.9))
	var dark := Color(c.r * 0.55, c.g * 0.52, c.b * 0.5, 1.0)
	for i in (5 if g else 7):
		_bit(p, _spread(1.6) + back * _rng.randf_range(0.4, 2.4) + Vector3(0, _rng.randf_range(1.4, 3.6), 0), _rng.randf_range(0.35, 0.6), dark, 0.055)
	if not g and what != "wood":
		for i in 4:
			_bit(p, _spread(3.0) + back * _rng.randf_range(2.0, 5.0) + Vector3(0, _rng.randf_range(0.5, 3.0), 0), 0.16, Color(1.0, 0.86, 0.5, 1.0), 0.045)


func _spread(k: float) -> Vector3:
	return Vector3(_rng.randf_range(-k, k), 0.0, _rng.randf_range(-k, k))


func frame(delta: float, shots: Array, trails: Array, flash_len: float) -> void:
	for l in [_puffs, _bits]:
		for i in range(l.size() - 1, -1, -1):
			l[i]["t"] += delta
			if float(l[i]["t"]) >= float(l[i]["T"]):
				l.remove_at(i)
	for q in _puffs:
		q["v"] = (q["v"] as Vector3) * maxf(0.0, 1.0 - 3.2 * delta)
		q["p"] += (q["v"] as Vector3) * delta
	for q in _bits:
		q["v"] += Vector3(0, -9.0, 0) * delta
		q["p"] += (q["v"] as Vector3) * delta
	var any := not (shots.is_empty() and trails.is_empty() and _puffs.is_empty() and _bits.is_empty())
	if not any and not _drawn:
		return
	_im.clear_surfaces()
	_drawn = any
	if not any:
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var cb: Basis = main.rig.camera.global_basis
	var cam := cb.z
	# the smoke and dust first, the hot things over them
	for q in _puffs:
		var k := float(q["t"]) / float(q["T"])
		var c: Color = q["c"]
		_blob(q["p"], lerpf(q["r0"], q["r1"], 1.0 - (1.0 - k) * (1.0 - k)), Color(c.r, c.g, c.b, c.a * (1.0 - k) * minf(1.0, 3.0 * (1.0 - k))), cb)
	for q in _bits:
		var c: Color = q["c"]
		var w: float = q["w"]
		var o: Vector3 = q["p"]
		var x := cb.x * w
		var y := cb.y * w
		_quad(o - x - y, o + x - y, o + x + y, o - x + y, c, c)
	# by day everything pale or amber drowns in the sand: rounds get a dark casing and leave a dark line; at night a pale one
	var day := 1.0 - clampf(float(main.night), 0.0, 1.0)
	var line := Color(0.98, 0.94, 0.88).lerp(Color(0.34, 0.22, 0.14), day)
	for s in trails:
		var k := clampf(float(s["fade"]) / TRAIL_S, 0.0, 1.0)
		_streak(s["a"], s["b"], cam, HALF * 0.55, Color(line.r, line.g, line.b, 0.08 * k), Color(line.r, line.g, line.b, 0.45 * k))
	for s in shots:
		var a: Vector3 = s["a"]
		var b: Vector3 = s["b"]
		var L := maxf(a.distance_to(b), 0.1)
		var done := 1.0 - clampf(float(s["t"]) / maxf(float(s["fly"]), 0.01), 0.0, 1.0)
		var dir := (b - a) / L
		var p1 := a + dir * L * done
		var p0 := a + dir * maxf(0.0, L * done - TAIL)
		# on pale sand at noon a pale streak is lost: a white-hot core in a deep amber (his side) or red (theirs) glow
		var col := Color(1.0, lerpf(0.58, 0.46, day), lerpf(0.08, 0.02, day), 1.0) if not s["hostile"] else Color(0.98, 0.20, 0.10, 1.0)
		if done > 0.02:
			_streak(a, p0, cam, HALF * 0.55, Color(col.r, col.g, col.b, 0.0), Color(col.r, col.g, col.b, 0.32))
			if day > 0.05:
				var cs := Color(0.36, 0.12, 0.03, 0.7 * day)
				_streak(p0.lerp(p1, 0.15), p1, cam, HALF * 2.6, Color(cs.r, cs.g, cs.b, 0.0), cs)
				_tip(p1, dir, cam, HALF * 2.6, 0.42, cs)
			_streak(p0, p1, cam, HALF * 1.9, Color(col.r, col.g, col.b, 0.0), Color(col.r, col.g, col.b, 0.85))
			_tip(p1, dir, cam, HALF * 1.9, 0.28, col)
			_streak(p0.lerp(p1, 0.35), p1, cam, HALF, Color(col.r, col.g, col.b, 0.3), Color(1.0, 0.99, 0.90, 1.0))
		if float(s["fly"]) - float(s["t"]) < FLASH_S:
			var ga: Vector3 = a + (s.get("car", Vector3.ZERO) as Vector3) * (float(s["fly"]) - float(s["t"]))      # (a gun on the move takes its flash along)
			_flash(ga, dir, cam, float(s["seed"]), col, flash_len)
	_im.surface_end()


func _v(p: Vector3, c: Color) -> void:
	_im.surface_set_color(c)
	_im.surface_add_vertex(p)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, c0: Color, c1: Color) -> void:
	_v(a, c0)
	_v(b, c0)
	_v(c, c1)
	_v(a, c0)
	_v(c, c1)
	_v(d, c1)


func _streak(p0: Vector3, p1: Vector3, cam: Vector3, w: float, c0: Color, c1: Color) -> void:
	var side := (p1 - p0).cross(cam)
	if side.length_squared() < 0.00001:
		return
	side = side.normalized() * w
	_quad(p0 - side, p0 + side, p1 + side, p1 - side, c0, c1)


## the round's pointed end
func _tip(p: Vector3, dir: Vector3, cam: Vector3, w: float, len: float, c: Color) -> void:
	var side := dir.cross(cam)
	if side.length_squared() < 0.00001:
		return
	side = side.normalized() * w
	_v(p - side, c)
	_v(p + side, c)
	_v(p + dir * len, c)


## a soft round puff: solid in the middle, gone at the rim
func _blob(p: Vector3, r: float, c: Color, cb: Basis) -> void:
	var rim := Color(c.r, c.g, c.b, 0.0)
	var mid := Color(c.r, c.g, c.b, c.a * 0.8)
	for i in 6:
		var u := (cb.x * cos(TAU * i / 6.0) + cb.y * sin(TAU * i / 6.0)) * r
		var w := (cb.x * cos(TAU * (i + 1) / 6.0) + cb.y * sin(TAU * (i + 1) / 6.0)) * r
		_v(p, c)
		_v(p + u * 0.6, mid)
		_v(p + w * 0.6, mid)
		_quad(p + u * 0.6, p + w * 0.6, p + w, p + u, mid, rim)


## the muzzle flash: a hot tongue out of the barrel, two side jets and a round glow, a different length every shot
func _flash(a: Vector3, dir: Vector3, cam: Vector3, sd: float, col: Color, size: float) -> void:
	var len := size * (0.8 + 0.4 * sd)
	var o := a + cam * (0.75 if dir.dot(cam) > -0.35 else 0.0)          # in front of the picture, unless he shoots away from us
	var up := dir.cross(cam).normalized()
	var flat := up.cross(cam).normalized()                              # the barrel's line as the camera sees it
	if flat.dot(dir) < 0.0:
		flat = -flat
	var fore := clampf(1.0 - absf(dir.dot(cam)), 0.45, 1.0)
	var hot := Color(1.0, 0.98, 0.86, 1.0)
	var edge := Color(1.0, 0.50, 0.08, 0.95)
	_blob(o + flat * len * 0.18 * fore, len * 0.5, Color(1.0, 0.62, 0.16, 0.6), Basis(flat, up, cam))
	for t in [[flat * len * fore, up * 0.15, edge], [(flat * 0.5 + up).normalized() * len * 0.45, flat * 0.09, edge],
			[(flat * 0.5 - up).normalized() * len * 0.45, flat * 0.09, edge], [flat * len * 0.62 * fore, up * 0.10, hot]]:
		_v(o - t[1], t[2])
		_v(o + t[1], t[2])
		_v(o + t[0], t[2])
