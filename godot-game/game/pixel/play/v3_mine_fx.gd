extends "res://pixel/play/v3_shot_fx.gd"
## What cutting a rock looks like in the land: the rover's arm unfolding out of her turret, the beam and its glow, the seam
## that turns molten, cracks that glow as the rock heats up, sparks, smoke, lumps that fly to the pack or the bed, and the
## blast with burnt ground after it. Also the short glint of ore a scan has found. One mesh, like V3ShotFx, in the game's
## own pixels; drawn a few metres nearer the eye, so neither the rock nor the rover hides it.

const NEAR := 8.0
const WHITE := [Color("f4f1ea"), Color("cfccc4"), Color("83868a")]
const DARK := [Color("4a5057"), Color("2c3136"), Color("1a1d20")]
const ORANGE := [Color("ff9c4e"), Color("e0702a"), Color("9c4a1c")]
const STEEL := [Color("5c636b"), Color("3a4046"), Color("22262a")]
const SCORCH_S := 90.0

var mine                             # V3Mine
var boom := 0.0                      # the blast's light, falling
var boom_at := Vector3.ZERO
var _fly: Array = []                 # lumps: {a, to, t, T, c, w}
var _burnt: Array = []               # {p, r, t, seed}
var _tw := 0.0
var _push := Vector3.ZERO
var _glint_t := 0.0
var _glints: Array = []              # {p, t}


func setup(m: Node3D) -> void:
	super(m)
	name = "MineFx"
	_rng.randomize()


func spark(p: Vector3, n: int, c: Color) -> void:
	for i in n:
		_bit(p, _spread(3.4) + Vector3(0, _rng.randf_range(0.8, 4.6), 0), _rng.randf_range(0.15, 0.45), c, 0.035)


func chips(p: Vector3, n: int, c: Color) -> void:
	for i in n:
		_bit(p, _spread(2.4) + Vector3(0, _rng.randf_range(1.0, 3.6), 0), _rng.randf_range(0.5, 0.9), _day(c.lightened(_rng.randf() * 0.25)), _rng.randf_range(0.05, 0.11))
	for i in mini(n, 5):
		_puff(p, _spread(1.0) + Vector3(0, 0.8, 0), 0.12, 0.55, 0.8, _day(Color(0.72, 0.60, 0.50, 0.7)))


func smoke(p: Vector3) -> void:
	_puff(p + _spread(0.1), Vector3(_rng.randf_range(0.3, 1.0), 2.4, 0), 0.08, _rng.randf_range(0.28, 0.45), _rng.randf_range(0.6, 1.2), _day(Color(0.42, 0.35, 0.35, 0.55)))


## n pieces leave the rock and end up with whoever carries them
func lumps(p: Vector3, n: int, c: Color, to: Node3D) -> void:
	for i in n:
		_fly.append({"a": p + _spread(0.3), "to": to, "t": -0.07 * i, "T": 0.75, "c": c, "side": _rng.randf_range(-0.8, 0.8)})


func blast(c: Vector3, k: float, rock: Color) -> void:
	boom = 1.0
	boom_at = c
	_puffs.clear()
	for i in int(34 * k):
		var v := _spread(3.2 * k) + Vector3(0, _rng.randf_range(1.0, 6.0) * k, 0)
		_puff(c + _spread(0.9) + Vector3(0, _rng.randf_range(0.2, 1.6), 0), v, 0.35, _rng.randf_range(0.9, 1.9) * k, _rng.randf_range(1.0, 2.6),
			_day(Color(0.30, 0.25, 0.26).lerp(Color(0.72, 0.58, 0.46), _rng.randf()) * Color(1, 1, 1, 0.8)))
	for i in int(44 * k):
		_bit(c + _spread(0.6) + Vector3(0, _rng.randf_range(0.3, 1.8), 0), _spread(6.0 * k) + Vector3(0, _rng.randf_range(2.5, 9.0), 0), _rng.randf_range(0.7, 1.7),
			_day(rock.lightened(_rng.randf() * 0.3)), _rng.randf_range(0.04, 0.12))
	spark(c + Vector3(0, 1.0, 0), 30, Color("ffb25a"))
	_burnt.append({"p": c, "r": 2.3 * k, "t": 0.0, "seed": _rng.randi() % 1000})
	if _burnt.size() > 4:
		_burnt.pop_front()


## the planet's numbers moved
func shift(d: Vector3) -> void:
	for q in _puffs + _bits + _burnt:
		q["p"] += d
	for q in _fly:
		q["a"] += d
	boom_at += d


func draw(delta: float) -> void:
	_tw += delta
	boom = maxf(0.0, boom - delta * 2.2)
	for l in [_puffs, _bits, _burnt]:
		for i in range(l.size() - 1, -1, -1):
			l[i]["t"] += delta
			if float(l[i]["t"]) >= float(l[i].get("T", SCORCH_S)):
				l.remove_at(i)
	for q in _puffs:
		q["v"] = (q["v"] as Vector3) * maxf(0.0, 1.0 - 1.9 * delta)
		q["p"] += (q["v"] as Vector3) * delta
	for q in _bits:
		q["v"] += Vector3(0, -9.0, 0) * delta
		q["p"] += (q["v"] as Vector3) * delta
	for i in range(_fly.size() - 1, -1, -1):
		_fly[i]["t"] += delta
		if float(_fly[i]["t"]) >= float(_fly[i]["T"]):
			_fly.remove_at(i)
	_find_glints(delta)
	# a hurt rover smokes
	var rv = main.get("rover")
	if rv != null and rv.visible and mine.play.ore.rover_hp < 0.75 and _rng.randf() < delta * (9.0 - mine.play.ore.rover_hp * 9.0):
		_puff(rv.position + Vector3(0, 2.4, 0) + _spread(0.5), Vector3(0.6, 1.8, 0), 0.15, 0.6, 1.3, _day(Color(0.25, 0.22, 0.23, 0.6)))
	var hot: Array = mine.play.ore._up.values().filter(func(q): return not (q["cr"] as Array).is_empty() and int(q["left"]) > 0)
	var any: bool = mine.on or not (_puffs.is_empty() and _bits.is_empty() and _fly.is_empty() and _burnt.is_empty() and _glints.is_empty() and hot.is_empty())
	if not any and not _drawn:
		return
	_im.clear_surfaces()
	_drawn = any
	if not any:
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var cb: Basis = main.rig.camera.global_basis
	_v(boom_at, Color(0, 0, 0, 0)); _v(boom_at, Color(0, 0, 0, 0)); _v(boom_at, Color(0, 0, 0, 0))      # (never an empty surface)
	_push = Vector3(0, 0.05, 0)
	for q in _burnt:
		_scorch(q)
	_push = cb.z * NEAR
	for q in hot:
		_cracks(q, cb)
	if mine.on:
		_work(cb)
	for q in _puffs:
		var k := float(q["t"]) / float(q["T"])
		var c: Color = q["c"]
		_blob((q["p"] as Vector3) + _push, lerpf(q["r0"], q["r1"], 1.0 - (1.0 - k) * (1.0 - k)), Color(c.r, c.g, c.b, c.a * (1.0 - k) * minf(1.0, 3.0 * (1.0 - k))), cb)
	for q in _bits:
		_square(q["p"], q["w"], q["c"], cb)
	for q in _fly:
		if float(q["t"]) < 0.0 or not is_instance_valid(q["to"]):
			continue
		var k := float(q["t"]) / float(q["T"])
		var e: Vector3 = q["to"].global_position + Vector3(0, 1.0, 0)
		var p: Vector3 = (q["a"] as Vector3).lerp(e, k * k) + Vector3(0, sin(k * PI) * 1.5, 0) + cb.x * float(q["side"]) * sin(k * PI)
		_square(p, 0.13, _day(Color("1c2024")), cb)
		_square(p, 0.10, _day(q["c"]), cb)
		_square(p + cb.y * 0.04 - cb.x * 0.03, 0.04, _day((q["c"] as Color).lightened(0.5)), cb)
	for q in _glints:
		var l := sin(clampf(float(q["t"]) / 0.45, 0.0, 1.0) * PI)
		_streak((q["p"] as Vector3) + _push - cb.x * 0.34 * l, (q["p"] as Vector3) + _push + cb.x * 0.34 * l, cb.z, 0.035, Color("fffdf4"), Color("fffdf4"))
		_streak((q["p"] as Vector3) + _push - cb.y * 0.34 * l, (q["p"] as Vector3) + _push + cb.y * 0.34 * l, cb.z, 0.035, Color("fffdf4"), Color("fffdf4"))
	if boom > 0.0:
		_glow(boom_at + Vector3(0, 1.0, 0), 5.0 * (1.4 - boom), Color(1.0, 0.78, 0.45), boom * boom * 0.9, cb)
	_im.surface_end()


## ore he knows of catches the light now and then, and for some seconds after a scan found it
func _find_glints(delta: float) -> void:
	for i in range(_glints.size() - 1, -1, -1):
		_glints[i]["t"] += delta
		if float(_glints[i]["t"]) > 0.45:
			_glints.remove_at(i)
	_glint_t -= delta
	if _glint_t > 0.0 or mine.on:
		return
	_glint_t = 0.25
	var now := Time.get_ticks_msec() / 1000.0
	var cb: Basis = main.rig.camera.global_basis
	for q in mine.play.ore._up.values():
		if not q["known"] or int(q["left"]) <= 0:
			continue
		var fresh: bool = now - float(q["lab"]) < 9.0
		if _rng.randf() < (0.4 if fresh else 0.06):
			var w: float = mine.play.ore.width(q)
			_glints.append({"p": mine.play.ore.pos3(q) + cb.x * _rng.randf_range(-0.28, 0.28) * w + cb.y * _rng.randf_range(0.2, 0.55) * w, "t": 0.0})


# ------------------------------------------------------------------ shapes
func _square(p: Vector3, w: float, c: Color, cb: Basis) -> void:
	var o := p + _push
	var x := cb.x * w
	var y := cb.y * w
	_quad(o - x - y, o + x - y, o + x + y, o - x + y, c, c)


func _glow(p: Vector3, r: float, c: Color, a: float, cb: Basis) -> void:
	var o := p + _push
	var mid := Color(c.r, c.g, c.b, a)
	var rim := Color(c.r, c.g, c.b, 0.0)
	for i in 10:
		_v(o, mid)
		_v(o + (cb.x * cos(TAU * i / 10.0) + cb.y * sin(TAU * i / 10.0)) * r, rim)
		_v(o + (cb.x * cos(TAU * (i + 1) / 10.0) + cb.y * sin(TAU * (i + 1) / 10.0)) * r, rim)


## a round bar, lit from the top left: c = light, middle, dark
func _bar(a: Vector3, b: Vector3, w: float, c: Array, cb: Basis) -> void:
	var side := (b - a).cross(cb.z)
	if side.length_squared() < 0.00001:
		return
	side = side.normalized() * w * 0.5
	if side.dot(cb.y * 0.9 - cb.x * 0.5) < 0.0:
		side = -side
	var o := a + _push
	var e := b + _push
	for s in [[-1.0, -0.35, c[2]], [-0.35, 0.3, c[1]], [0.3, 1.0, c[0]]]:
		var col := _day(s[2])
		_quad(o + side * s[0], o + side * s[1], e + side * s[1], e + side * s[0], col, col)


func _joint(p: Vector3, cb: Basis) -> void:
	_square(p, 0.17, _day(ORANGE[2]), cb)
	_square(p + cb.y * 0.02, 0.12, _day(ORANGE[1]), cb)
	_square(p + cb.y * 0.07 - cb.x * 0.05, 0.05, _day(ORANGE[0]), cb)


## burnt ground: a ragged dark patch lying on the land
func _scorch(q: Dictionary) -> void:
	var a := clampf((SCORCH_S - float(q["t"])) / 25.0, 0.0, 1.0) * clampf(float(q["t"]) * 4.0, 0.0, 1.0)
	var r := RandomNumberGenerator.new()
	r.seed = int(q["seed"])
	var c: Vector3 = q["p"]
	var rim := []
	var a0 := r.randf() * TAU
	for i in 26:
		var w := TAU * i / 26.0
		var l := float(q["r"]) * (1.0 + 0.16 * sin(w * 2.0 + a0) + 0.1 * sin(w * 5.0 - a0) + r.randf_range(-0.1, 0.14))
		var p := c + Vector3(cos(TAU * i / 26.0), 0, sin(TAU * i / 26.0)) * l
		p.y = main.ground.height_at(p.x, p.z)
		rim.append(p)
	for i in 26:
		var p0: Vector3 = rim[i]
		var p1: Vector3 = rim[(i + 1) % 26]
		var m0 := c.lerp(p0, 0.55) + _push
		var m1 := c.lerp(p1, 0.55) + _push
		var mid := Color(0.16, 0.10, 0.09, 0.62 * a)
		_v(c + _push, Color(0.10, 0.07, 0.07, 0.78 * a))
		_v(m0, mid)
		_v(m1, mid)
		_quad(m0, m1, p1 + _push, p0 + _push, mid, Color(0.25, 0.15, 0.11, 0.0))


## the cracks a bad cut left: dark lines that glow as the rock nears the end
func _cracks(q: Dictionary, cb: Basis) -> void:
	var st: float = q["st"]
	var beat := 0.6 + 0.4 * sin(_tw * (4.0 + st * 16.0))
	var was: Dictionary = mine.d
	mine.d = q
	if st > 0.3:
		_glow(mine.P(Vector2(0.5, 0.55)), mine.wh().x * 0.6, Color(1.0, 0.35, 0.12), (st - 0.25) * 0.6 * beat, cb)
	for l in q["cr"]:
		for i in range(1, l.size()):
			var a: Vector3 = mine.P(l[i - 1]) + _push
			var b: Vector3 = mine.P(l[i]) + _push
			_streak(a, b, cb.z, 0.06, Color("17110f"), Color("17110f"))
			if st > 0.12:
				var c := Color("ffb25a") if st > 0.6 else Color("e2572c")
				c.a = clampf(st * 1.15 + 0.1, 0.0, 1.0) * beat
				_streak(a, b, cb.z, 0.03, c, c)
	mine.d = was


# ------------------------------------------------------------------ the cut itself
func _work(cb: Basis) -> void:
	var m = mine
	if m.d.has("wreck"):
		for j in m.joints:
			if int(j["ok"]) == 0 and m.live(j) and _rng.randf() < 0.2:
				spark(m.P(j["uv"]), 1, Color("9fdcff"))
		return
	var start := Vector3.ZERO
	if m.by_rover:
		_arm(cb)
		start = m.muzzle
	elif m.phase == "cut":
		start = m._hands()
	if m.phase != "cut":
		return
	if m.wait <= 0.0 and m.over <= 0.0:
		var ore: Color = V3Ore.COL[m.d["ore"]].lightened(0.15)
		var pts := []
		for i in range(0, m.N + 1, 2):
			pts.append(m.P(m.seam[i]))
		for i in pts.size() - 1:
			_streak(pts[i] + _push, pts[i + 1] + _push, cb.z, 0.10, Color(0.11, 0.125, 0.14, 0.75), Color(0.11, 0.125, 0.14, 0.75))
		for i in pts.size() - 1:
			var k: int = m.at_i - i * 2
			var c := ore if k <= 0 else Color("fff3cf") if k < 8 else Color("ffb25a") if k < 20 else Color("d8502a")
			_streak(pts[i] + _push, pts[i + 1] + _push, cb.z, 0.055, c, c)
			if k > 0 and k < 20 and i % 2 == 0:
				_glow(pts[i], 0.5, Color(1.0, 0.47, 0.16), 0.35 * (1.0 - k / 20.0), cb)
	if m.burning and start != Vector3.ZERO:
		var p: Vector3 = m.P(m.cur)
		var f: float = m.heat
		var bad: bool = m.off_line or m.power > m.spot + m.half()
		var red := Color(1.0, 0.36, 0.12)
		_streak(start + _push, p + _push, cb.z, 0.20 + f * 0.16, Color(red.r, red.g, red.b, 0.14), Color(red.r, red.g, red.b, 0.18))
		_streak(start + _push, p + _push, cb.z, 0.10 + f * 0.09, Color(1.0, 0.52, 0.2, 0.4), Color(1.0, 0.52, 0.2, 0.45))
		var core := Color("ff9a6a") if bad else Color("ffe2a0")
		_streak(start + _push, p + _push, cb.z, 0.035 + f * 0.03, core, core)
		# bright beads run down it
		var l := start.distance_to(p)
		var x := fposmod(_tw * 9.0, 0.9)
		while x < l:
			var a := start.lerp(p, x / l)
			_streak(a + _push, start.lerp(p, minf(1.0, (x + 0.28) / l)) + _push, cb.z, 0.045 + f * 0.03, Color(1, 1, 1, 1), Color(1, 1, 1, 1))
			x += 0.9
		_glow(p, 1.4 + f * 1.6, Color(1.0, 0.5, 0.2), 0.35, cb)
		_glow(p, 0.55 + f * 0.6 + _rng.randf() * 0.12, Color(1.0, 0.72, 0.36), 0.85, cb)
		_square(p, 0.09, Color(1, 1, 1, 1), cb)
		_glow(start, 0.35 + f * 0.2, Color(1.0, 0.75, 0.43), 0.7, cb)
	if m.t - m.flash < 0.35:
		_glow(m.P(Vector2(0.5, 0.5)), 4.0, Color(1.0, 0.8, 0.5), 0.8 * (1.0 - (m.t - m.flash) / 0.35), cb)


## out of the turret: a neck rises, an upper arm swings up, a forearm folds out, the claws round the lens open
func _arm(cb: Basis) -> void:
	var m = mine
	var k: float = m.arm
	var rv = main.rover
	var sp = rv.sprite
	if sp == null or k <= 0.001:
		m.muzzle = Vector3.ZERO
		return
	var o: Vector3 = sp.body_xf * OutriderSprite.TURRET - Vector3(0, OutriderSprite.TURRET.y, 0)
	var ta: float = rv.aim
	var f := Vector3(cos(ta), 0, -sin(ta))
	var neck := smoothstep(0.05, 0.3, k) * 0.5
	var z0 := 3.05 + neck
	if neck > 0.02:
		# (behind the turret's own picture, which rides up on it)
		_bar(o + Vector3(0, 2.75, 0), o + Vector3(0, 2.75 + neck, 0), 0.5, STEEL, cb)
		_bar(o + Vector3(0, 2.72 + neck * 0.45, 0), o + Vector3(0, 2.8 + neck * 0.45, 0), 0.58, ORANGE, cb)
	var up := smoothstep(0.25, 0.6, k)
	if up <= 0.02:
		return
	var out := smoothstep(0.5, 0.85, k)
	var lens := smoothstep(0.8, 1.0, k)
	var sh := o + f * -0.15 + Vector3(0, z0 + 0.25, 0)
	var el := sh + f * (-0.55 + 0.25 * up) * 1.25 * up + Vector3(0, 1.25 * up, 0)
	var ang := lerpf(-1.35, -0.16, out)
	var fa := lerpf(0.15, 1.1 + 0.75 * out, up)
	var shiver: float = sin(_tw * 50.0) * 0.02 if m.burning else 0.0
	var hd := el + f * cos(ang) * fa + Vector3(0, sin(ang) * fa * up + shiver, 0)
	_bar(sh, el, 0.32, WHITE, cb)
	_bar(o + f * 0.28 + Vector3(0, z0 + 0.2, 0), sh.lerp(el, 0.62), 0.13, DARK, cb)
	var mid := el.lerp(hd, 0.52)
	_bar(mid, hd, 0.2, DARK, cb)
	_bar(el, mid, 0.32, WHITE, cb)
	_joint(sh, cb)
	_joint(el, cb)
	# the head looks where the beam goes
	var to: Vector3 = m.P(m.cur) - hd
	to -= cb.z * to.dot(cb.z)
	var n := to.normalized() if to.length() > 0.05 else f
	var u := n.cross(cb.z).normalized()
	var hl := 0.45 * up
	_bar(hd - n * 0.25 * up, hd + n * hl, 0.5 * up + 0.06, WHITE, cb)
	_bar(hd + n * hl * 0.35, hd + n * hl * 0.6, 0.56 * up + 0.06, ORANGE, cb)
	if lens > 0.0:
		var w := 0.13 + lens * 0.22
		for s in [-1.0, 1.0]:
			_bar(hd + n * hl + u * 0.19 * s, hd + n * (hl + 0.38 * lens) + u * w * s, 0.13, DARK, cb)
		_bar(hd + n * hl, hd + n * (hl + 0.13 * lens), 0.3, [Color.WHITE, Color("fff3cf"), Color("ffb25a")] if m.burning else [Color("ffb25a"), Color("c8582a"), Color("5a2a1c")], cb)
	m.muzzle = hd + n * (hl + 0.25 * lens)
