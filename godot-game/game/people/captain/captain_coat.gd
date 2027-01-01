class_name CaptainCoat
extends RefCounted
## What the captain's clothes have been through: wet, mud, dust and snow caked on, stored on the BODY, not
## on the screen, so a wet line or a muddy knee stays on the trousers as he moves and turns.
## The body coordinate comes from the sprite's part atlas (<move>_8_p.png): the angle round his body
## (0 = his front, 0.25 = his right side, 0.5 = his back) and the height of that spot on him standing
## (rest pose, 0..1.95 m), measured round the trunk or round each limb's own bone. The coat map has five lanes
## of 64 angles x 96 heights: trunk (head, torso, hips), left leg, right leg, left arm, right arm.
## R = wet, G = mud, B = dust, A = snow caked on.
## Injuries are per body part: bandage, splint, torn cloth and blood (see PARTS).
##
## Every frame the owner calls update(delta, ctx) with what he is in and doing:
##   ctx = {water (m deep), ground (&"snow", &"mud", &"sand", &"dust", &"salt", &"paving", ...), sink (m),
##          speed (m/s), stance (0 stand, 1 kneel, 2 crawl), rain, snow (0..1), wind (m/s), temp (C), indoor, age}

const W := 64
const ROWS := 96
const LANES := 5
const H := ROWS * LANES
const ALL := [0, 1, 2, 3, 4]
const LEGS := [1, 2]
const ARMS := [3, 4]
const ZMAX := 1.95
const PARTS := ["", "head", "torso", "hips", "uarm.L", "uarm.R", "farm.L", "farm.R", "hand.L", "hand.R",
		"thigh.L", "thigh.R", "shin.L", "shin.R", "foot.L", "foot.R"]
const LANE_OF := [0, 0, 0, 0, 3, 4, 3, 4, 3, 4, 1, 2, 1, 2, 1, 2]
## ground colours for what cakes on the clothes
const MUD := Color(0.30, 0.20, 0.13)
const SOIL := {&"mud": Color(0.30, 0.20, 0.13), &"sand": Color(0.78, 0.64, 0.45), &"dust": Color(0.66, 0.52, 0.40),
		&"salt": Color(0.86, 0.84, 0.80),
		&"ash": Color(0.47, 0.45, 0.46), &"red": Color(0.57, 0.36, 0.27), &"snow": Color(0.92, 0.95, 1.0), &"paving": Color(0.5, 0.48, 0.45)}

var wet := PackedFloat32Array()
var mud := PackedFloat32Array()
var dust := PackedFloat32Array()
var snow := PackedFloat32Array()
var img: Image
var tex: ImageTexture
var inj: Array[Vector4] = []       # per part: bandage, splint, torn, blood (0..1)
var bleeding := PackedFloat32Array()   # per part: blood still coming (no bandage yet)
var centre: Array[Vector3] = []    # per part: angle (0..1), height (m), size (m): where a wound sits
var snow_top := 0.0                # fresh snow settled on his shoulders, head and arms (from above)
var grime := 0.0                   # all-over dirt from days out
var mud_col := MUD
var dust_col := Color(0.66, 0.52, 0.40)
var _acc := 0.0
var _cursor := 0
const CHUNK := 48
var _snowy := false              # any snow caked on (skips the melt pass when none)
var _rows_dirty := Vector2i(H, -1)
var _rng := RandomNumberGenerator.new()
var _goal: Array = []             # [array, goal copy] pairs the panel's CLEAN / DIRTY / SOAK ease towards
var _goal_t := 0.0                # seconds left of that easing
var _goal_top := Vector2.ZERO     # goal snow_top, grime


func _init() -> void:
	for a in [wet, mud, dust, snow]:
		a.resize(W * H)
	img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	tex = ImageTexture.create_from_image(img)
	var z0 := [1.0, 1.68, 1.30, 1.00, 1.35, 1.35, 1.05, 1.05, 0.82, 0.82, 0.70, 0.70, 0.35, 0.35, 0.06, 0.06]
	for i in PARTS.size():
		inj.append(Vector4.ZERO)
		centre.append(Vector3(0.0, z0[i], 0.07 if i in [8, 9, 14, 15] else 0.11))   # front middle of each part until learnt
	bleeding.resize(PARTS.size())
	_rng.seed = 7


## wound centres from the part atlas of a front-facing frame (angle and height of each part's visible pixels)
func learn_parts(prt: Image, cell: Rect2i) -> void:
	# the part picture is half size
	cell = Rect2i(cell.position / 2, (cell.size + Vector2i.ONE) / 2)
	var sums := {}
	for y in range(cell.position.y, cell.end.y):
		for x in range(cell.position.x, cell.end.x):
			var c := prt.get_pixel(x, y)
			var b := roundi(c.b * 255.0)
			var pid := b >> 4
			if pid <= 0 or pid >= PARTS.size():
				continue
			var a := (c.r * 255.0 / 256.0 + 0.5) * TAU     # stored with the seam at his back
			var s: Vector4 = sums.get(pid, Vector4.ZERO)
			sums[pid] = s + Vector4(cos(a), sin(a), c.g * ZMAX, 1.0)
	for pid in sums:
		var s: Vector4 = sums[pid]
		var ang := fposmod(atan2(s.y, s.x) / TAU, 1.0)
		centre[pid] = Vector3(ang, s.z / s.w, 0.07 if pid in [8, 9, 14, 15] else 0.11)


## The panel's CLEAN / DIRTY / SOAK: they change the clothes over a few seconds, not at once (Grigor 2026-12-13:
## getting dirty and clean, wet and dry is always progressive). now = true jumps straight there (tests, link options).
func clean(now := false) -> void:
	_goal_to([wet, mud, dust, snow], func(a: PackedFloat32Array, _i: int) -> void: a.fill(0.0), 0.0, 0.0, 5.0, now)


func dirty(now := false) -> void:
	_goal_to([dust, mud], func(a: PackedFloat32Array, i: int) -> void:
		if i == 0:
			_add_band(0.0, 0.45, a, 0.6, LEGS)
			_add_band(0.0, 1.95, a, 0.25, ALL)
		else:
			_add_band(0.0, 0.22, a, 0.5, LEGS)
			_add_box(-0.2, 0.2, 0.25, 0.56, a, 0.35, [2]), snow_top, 1.0, 4.0, now)


func soak(now := false) -> void:
	_goal_to([wet], func(a: PackedFloat32Array, _i: int) -> void: a.fill(1.0), snow_top, grime, 3.0, now)


## build the goal for each array (shape(goal) works on a copy), then ease towards it over secs
func _goal_to(arrs: Array, shape: Callable, top: float, grm: float, secs: float, now: bool) -> void:
	_goal.clear()
	for i in arrs.size():
		var g: PackedFloat32Array = arrs[i].duplicate()
		shape.call(g, i)
		_goal.append([arrs[i], g])
	_goal_top = Vector2(top, grm)
	_goal_t = 0.0001 if now else secs
	if now:
		_ease_goal(1.0)


func _ease_goal(dt: float) -> void:
	var f := clampf(dt / _goal_t, 0.0, 1.0)
	for pair in _goal:
		var a: PackedFloat32Array = pair[0]
		var g: PackedFloat32Array = pair[1]
		for i in a.size():
			a[i] += (g[i] - a[i]) * f
	snow_top = lerpf(snow_top, _goal_top.x, f)
	grime = lerpf(grime, _goal_top.y, f)
	_goal_t -= dt
	if _goal_t <= 0.0:
		_goal.clear()
	_rows_dirty = Vector2i(0, H - 1)
	_flush()


func injure(part: int, torn: float, blood: float) -> void:
	var v := inj[part]
	inj[part] = Vector4(v.x, v.y, maxf(v.z, torn), maxf(v.w, blood))
	if blood > 0.0 and v.x < 0.5:
		bleeding[part] = 1.0


func bandage(part: int, splint := false) -> void:
	var v := inj[part]
	inj[part] = Vector4(1.0, 1.0 if splint else v.y, v.z, v.w)
	bleeding[part] = 0.0


func heal(part: int) -> void:
	inj[part] = Vector4.ZERO
	bleeding[part] = 0.0


func heal_all() -> void:
	for i in PARTS.size():
		heal(i)


## ------------------------------------------------------------------ live wear
func update(delta: float, ctx: Dictionary) -> void:
	_acc += delta
	if _acc < 0.1:
		return
	var dt: float = _acc * float(ctx.get("age", 1.0))
	_acc = 0.0
	if _goal_t > 0.0:
		_ease_goal(dt)
	var water: float = ctx.get("water", 0.0)
	var ground: StringName = ctx.get("ground", &"")
	var sink: float = ctx.get("sink", 0.0)
	var speed: float = ctx.get("speed", 0.0)
	var stance: int = ctx.get("stance", 0)
	var rain: float = ctx.get("rain", 0.0)
	var fall: float = ctx.get("snow", 0.0)
	var wind: float = ctx.get("wind", 0.0)
	var temp: float = ctx.get("temp", 20.0)
	var indoor: bool = ctx.get("indoor", false)
	var moving := speed > 0.15
	if indoor:
		rain = 0.0
		fall = 0.0
	var soil: Color = SOIL.get(ground, mud_col)
	# lying or crawling in water soaks the whole front however shallow it is
	var lie := 0.0
	if stance == 2:
		lie = 0.35
	elif stance == 1 and not moving:
		lie = 0.5      # the knee is in it up to here
	# standing in water: soaked to the waterline (and a splash above it when wading), the water washes the dirt off
	if water > 0.02:
		var top := water + (0.05 + 0.06 * minf(speed, 2.0) if moving else 0.02)
		# soaks in over a second or two, the water washes the dirt off over a few seconds (never at once)
		_add_band(0.0, top, wet, 0.9 * dt, ALL)
		_add_band(0.0, water, mud, -0.15 * dt * (1.0 + speed), ALL)
		_add_band(0.0, water, dust, -0.35 * dt, ALL)
		_add_band(0.0, water, snow, -0.3 * dt, ALL)
		if stance == 2:
			_front(wet, 0.9 * dt, false)
			_front(mud, -0.15 * dt, false)
			_front(dust, -0.35 * dt, false)
		elif stance == 1 and not moving:
			_add_box(-0.18, 0.18, 0.0, maxf(top, lie), wet, 0.9 * dt, [2])
	# what the ground puts on the boots and trousers, as deep as he sinks (+ spatter when he walks)
	elif ground == &"mud" or (ground != &"snow" and sink > 0.05):
		mud_col = mud_col.lerp(soil, 0.05)
		_add_band(0.0, sink + 0.06, mud, (0.4 if moving else 0.1) * dt, LEGS)
		_add_band(0.0, sink + 0.04, wet, (0.5 if moving else 0.2) * dt, LEGS)
		if moving:
			_spatter(mud, sink + 0.05, sink + 0.32 + 0.05 * speed, 2, 0.35)
	elif ground == &"snow":
		_snowy = true
		# snow packs on only as high as he is in it, a hand's width at most above the snow line (Grigor 2026-12-13)
		_add_band(0.0, sink + 0.03, snow, (0.35 if moving else 0.1) * dt, LEGS)
		_add_band(0.0, sink + 0.02, wet, (0.25 if moving else 0.08) * dt, LEGS)
		if moving and _rng.randf() < 0.5:
			_spatter(snow, sink, sink + 0.1, 1, 0.3)
	elif ground in [&"sand", &"dust", &"salt", &"ash", &"red"] and moving:
		dust_col = dust_col.lerp(soil, 0.05)
		var hi: float = {&"sand": 0.16, &"ash": 0.24}.get(ground, 0.10)
		_add_band(0.0, hi + sink, dust, 0.15 * dt, LEGS)
		if _rng.randf() < 0.4:
			_spatter(dust, 0.05, hi + 0.18, 1, 0.2)
	# kneeling (right knee down) or crawling (the whole front) takes on the ground
	if water < 0.02 and stance > 0:
		var tgt: PackedFloat32Array = mud if ground == &"mud" else (snow if ground == &"snow" else dust)
		_snowy = _snowy or ground == &"snow"
		var hard := ground in [&"paving", &"indoor", &"hard", &""]
		var rate := (0.3 if ground in [&"mud", &"snow"] else (0.04 if hard else 0.15)) * dt
		if stance == 1 and not moving:
			_add_box(-0.17, 0.17, 0.25, 0.56, tgt, rate, [2])         # right shin and knee on the ground
			_add_box(0.36, 0.64, 0.0, 0.10, tgt, rate * 0.4, [1])     # left boot heel
		elif stance == 2:
			_front(tgt, rate * (1.5 if moving else 0.5), false)
		if ground in [&"mud", &"snow"] or float(ctx.get("ground_wet", 0.0)) > 0.3:
			if stance == 1 and not moving:
				_add_box(-0.17, 0.17, 0.25, 0.56, wet, rate, [2])
			elif stance == 2:
				_front(wet, rate, false)
	# fresh snow falling settles on top of him; it melts in the warm or indoors
	if fall > 0.01 and temp < 2.0:
		snow_top = minf(1.0, snow_top + fall * dt * 0.02)
	var warm := temp > 0.5 or indoor
	var melt := dt * 0.012 * (1.0 + maxf(0.0, temp) / 8.0) * (2.0 if indoor else 1.0)
	if warm:
		snow_top = maxf(0.0, snow_top - melt)
	for p in PARTS.size():
		if bleeding[p] > 0.0:
			var v := inj[p]
			inj[p] = Vector4(v.x, v.y, v.z, minf(1.0, v.w + 0.012 * dt))
	# slow changes, a tenth of the rows each tick (every row once a second): rain soaking from the top down,
	# caked snow melting, drying, dry mud flaking, dust shaking off
	var dc := dt * float(H) / float(CHUNK)
	var dry := 0.0
	if water < 0.02 and rain < 0.2:
		dry = (0.0012 + 0.00015 * maxf(0.0, temp - 5.0) + 0.0004 * wind) * dc * (1.6 if indoor else 1.0)
	var flake := 0.0004 * dc
	var shake := flake * 2.0 * (1.0 + wind / 10.0)
	var r0 := _cursor
	var r1 := mini(_cursor + CHUNK, H)
	_cursor = 0 if r1 >= H else r1
	for r in range(r0, r1):
		var z := _z_of(r)
		var lane := r / ROWS
		var soak := 0.0
		if rain > 0.01:
			soak = rain * dc * 0.05 * (0.25 + 0.75 * smoothstep(0.6, 1.7, z)) * (0.8 if lane >= 3 else 1.0)
		var rinse := rain * dc * 0.004 if rain > 0.5 and z > 0.4 else 0.0
		var o := r * W
		for x in W:
			var i := o + x
			var w := wet[i]
			if _snowy and warm and snow[i] > 0.0:
				var m := minf(snow[i], melt * float(H) / float(CHUNK))
				snow[i] -= m
				w += m * 0.8
			w = clampf(w + soak - dry, 0.0, 1.0)
			wet[i] = w
			if mud[i] > 0.0:
				mud[i] = maxf(0.0, mud[i] - (flake if w < 0.1 else 0.0) - rinse)
			if dust[i] > 0.0:
				dust[i] = maxf(0.0, dust[i] - shake)
	_mark(r0, r1 - 1)
	if r1 >= H and _snowy:
		_snowy = false
		for i in W * H:
			if snow[i] > 0.0:
				_snowy = true
				break
	_flush()


## ------------------------------------------------------------------ helpers
func _z_of(row: int) -> float:
	return (float(row % ROWS) + 0.5) / float(ROWS) * ZMAX


func _row_of(z: float, lane: int) -> int:
	return clampi(int(z / ZMAX * float(ROWS)), 0, ROWS - 1) + ROWS * lane


func _mark(r0: int, r1: int) -> void:
	_rows_dirty = Vector2i(mini(_rows_dirty.x, r0), maxi(_rows_dirty.y, r1))


func _add_row(r: int, arr: PackedFloat32Array, k: float) -> void:
	var o := r * W
	for x in W:
		arr[o + x] = clampf(arr[o + x] + k, 0.0, 1.0)
	_mark(r, r)


## add k to every angle between heights z0 and z1 (soft top row) in the given lanes
func _add_band(z0: float, z1: float, arr: PackedFloat32Array, k: float, lanes: Array) -> void:
	if z1 <= z0:
		return
	for lane in lanes:
		var r0 := _row_of(z0, lane)
		var r1 := _row_of(z1, lane)
		for r in range(r0, r1 + 1):
			var f := 1.0 if r < r1 else clampf((z1 - _z_of(r) + ZMAX / ROWS * 0.5) / (ZMAX / ROWS), 0.0, 1.0)
			_add_row(r, arr, k * f)


func _set_band(z0: float, z1: float, arr: PackedFloat32Array, v: float, lanes: Array) -> void:
	for lane in lanes:
		var r0 := _row_of(z0, lane)
		var r1 := _row_of(minf(z1, ZMAX), lane)
		for r in range(r0, r1 + 1):
			var o := r * W
			for x in W:
				arr[o + x] = maxf(arr[o + x], v)
		_mark(r0, r1)


## add k in a box of angles u0..u1 (may start below 0 to wrap round the front) and heights z0..z1
func _add_box(u0: float, u1: float, z0: float, z1: float, arr: PackedFloat32Array, k: float, lanes: Array) -> void:
	var x0 := int(floor(u0 * W))
	var x1 := int(floor(u1 * W))
	for lane in lanes:
		var r0 := _row_of(z0, lane)
		var r1 := _row_of(z1, lane)
		for r in range(r0, r1 + 1):
			var o := r * W
			for x in range(x0, x1 + 1):
				var i := o + posmod(x, W)
				arr[i] = clampf(arr[i] + k, 0.0, 1.0)
		_mark(r0, r1)


## the side he crawls on: chest, belly and thighs of the trunk, fronts of both legs, forearms and hands
func _front(arr: PackedFloat32Array, k: float, set_max: bool) -> void:
	if set_max:
		for lane in ALL:
			var zz := Vector2(0.9, 1.5) if lane == 0 else (Vector2(0.0, 1.0) if lane < 3 else Vector2(0.7, 1.25))
			var r0 := _row_of(zz.x, lane)
			var r1 := _row_of(zz.y, lane)
			for r in range(r0, r1 + 1):
				for x in range(-12, 13):
					var i := r * W + posmod(x, W)
					arr[i] = maxf(arr[i], k)
			_mark(r0, r1)
		return
	_add_box(-0.19, 0.19, 0.9, 1.5, arr, k, [0])
	_add_box(-0.19, 0.19, 0.04, 1.0, arr, k, LEGS)
	_add_box(-0.22, 0.22, 0.7, 1.25, arr, k, ARMS)


## flecks thrown up by the boots: the backs of the calves and the fronts of the shins
func _spatter(arr: PackedFloat32Array, z0: float, z1: float, n: int, amt: float) -> void:
	for i in n:
		var lane := 1 + _rng.randi_range(0, 1)
		var back := _rng.randf() < 0.65
		var u := _rng.randf_range(0.30, 0.70) if back else fposmod(_rng.randf_range(-0.18, 0.18), 1.0)
		var z := lerpf(z0, z1, pow(_rng.randf(), 1.6))
		var r := _row_of(z, lane)
		var x := int(u * W)
		for dy in range(-1, 1):
			for dx in range(-1, 2):
				var rr := clampi(r + dy, ROWS * lane, ROWS * lane + ROWS - 1)
				var xx := posmod(x + dx, W)
				var k := amt * (1.0 if dx == 0 and dy == 0 else 0.45)
				arr[rr * W + xx] = minf(1.0, arr[rr * W + xx] + k)
		_mark(maxi(r - 1, 0), r)


func _flush() -> void:
	if _rows_dirty.y < _rows_dirty.x:
		return
	var data := img.get_data()
	for r in range(_rows_dirty.x, _rows_dirty.y + 1):
		var o := r * W
		for x in W:
			var i := o + x
			var j := i * 4
			data[j] = int(wet[i] * 255.0)
			data[j + 1] = int(mud[i] * 255.0)
			data[j + 2] = int(dust[i] * 255.0)
			data[j + 3] = int(snow[i] * 255.0)
	img.set_data(W, H, false, Image.FORMAT_RGBA8, data)
	tex.update(img)
	_rows_dirty = Vector2i(H, -1)
