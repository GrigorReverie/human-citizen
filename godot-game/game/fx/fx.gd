class_name Fx
extends Node3D
## Special effects for the Godot game: footprints, dust, puddles, splashes, ripples, breath, blast.
## One node. Add it to a scene, tell it about the place, and call it when things happen:
##
##   var fx := Fx.new()
##   add_child(fx)
##   fx.camera = my_camera                       # so tiny grains keep a minimum size on screen
##   fx.surface_fn = func(p): return &"sand"     # ground type at a world position (FxSurfaces.TABLE)
##   fx.water_fn = func(p): return -INF          # water surface height there, -INF where there is none
##   fx.ground_fn = func(p): return 0.0          # ground height there
##   fx.indoor_fn = func(p): return false        # under a roof (no rain, no wind, no breath fog)
##   fx.follow(captain)                          # footprints, wading, drips, breath for a walker
##   fx.set_world(&"pell")                       # gravity + air (FxSurfaces.WORLDS)
##   fx.set_weather({"rain": 0.8, "wind": Vector2(6, 0), "temp": 12.0, "snow": 0.0})
##   fx.register_water(pond_material)            # a shader that includes fx_water.gdshaderinc
##   fx.wash(ground_point, radius, power, delta) # thruster blast (dust ring, wipes prints)
##   fx.stamp_gear(point, yaw, Vector2(1.2, 2.0))
##
## Weather drives the rest: `wet` (how wet the ground is), `puddles`, `ice`, how fast marks wear.

var world_key := &"tessaly"
var g := 7.4
var air := 1.0
var rain := 0.0                 # 0..1
var snow := 0.0                 # 0..1
var wind := Vector2.ZERO        # m/s along world x, z
var temp := 23.0                # C
var wet := 0.0                  # ground wetness 0..1 (rain builds it, warmth and wind dry it)
var puddles := 0.0              # standing water in low spots 0..1
var ice := 0.0                  # 0..1, standing water frozen
var age_speed := 1.0            # fast-forward for wear, drying and puddles (tests, labs)
var sealed_helmet := false      # no breath fog with the visor shut
var phone := false
var now := 0.0                  # effect clock (s)
var sim := 0.0                  # weathering clock (s, runs at age_speed)

var surface_fn := Callable()
var water_fn := Callable()
var ground_fn := Callable()
var indoor_fn := Callable()
var camera: Camera3D
var focus: Node3D               # where gusts appear (usually the captain)

var marks: FxMarks
var parts: FxParticles
var walkers: Array[FxFeet] = []
var ripples_made := 0
var _rip: Array[Vector4] = []
var _rip_i := 0
var _water_mats: Array[ShaderMaterial] = []
var _gust_acc := 0.0
var _wash_acc := 0.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	for i in 16:
		_rip.append(Vector4(0, 0, -100, 0))


func _ready() -> void:
	phone = OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile")
	marks = FxMarks.new(640 if phone else 1024)
	marks.name = "Marks"
	add_child(marks)
	parts = FxParticles.new(512 if phone else 900)
	parts.name = "Particles"
	add_child(parts)
	_rng.seed = 58


# ------------------------------------------------------------------ setup
func set_world(key: StringName) -> void:
	var w: Dictionary = FxSurfaces.WORLDS.get(key, FxSurfaces.WORLDS[&"tessaly"])
	world_key = key
	g = w["g"]
	air = w["air"]
	if air <= 0.0:
		rain = 0.0
		snow = 0.0
		wind = Vector2.ZERO
		wet = 0.0
		puddles = 0.0
		ice = 0.0


## keys: rain 0..1, snow 0..1, wind (Vector2 m/s), temp (C). No weather without air.
func set_weather(d: Dictionary) -> void:
	if air <= 0.0:
		if d.has("temp"):
			temp = d["temp"]
		return
	rain = clampf(d.get("rain", rain), 0.0, 1.0)
	snow = clampf(d.get("snow", snow), 0.0, 1.0)
	wind = d.get("wind", wind)
	temp = d.get("temp", temp)


func follow(body: Node3D) -> FxFeet:
	var f := FxFeet.new()
	f.fx = self
	f.body = body
	add_child(f)
	walkers.append(f)
	if focus == null:
		focus = body
	return f


func register_water(mat: ShaderMaterial) -> void:
	if not _water_mats.has(mat):
		_water_mats.append(mat)
		mat.set_shader_parameter("fx_ripples", _rip)


## Ground of the Halden Flats pad scene (main.gd): paved apron, dusty plain beyond.
static func halden_pad_surface(p: Vector3) -> StringName:
	return &"hard" if maxf(absf(p.x), absf(p.z)) < 52.5 else &"dust"


# ------------------------------------------------------------------ the place
func surface_at(p: Vector3) -> StringName:
	if surface_fn.is_valid():
		return surface_fn.call(p)
	return FxSurfaces.WORLDS[world_key]["ground"]


func ground_y(p: Vector3) -> float:
	return ground_fn.call(p) if ground_fn.is_valid() else 0.0


## water depth at p in metres (0 = dry). No liquid water without air.
func depth_at(p: Vector3) -> float:
	if air <= 0.0 or not water_fn.is_valid():
		return 0.0
	var wy: float = water_fn.call(p)
	return maxf(wy - ground_y(p), 0.0) if wy > -1e8 else 0.0


func is_indoor(p: Vector3) -> bool:
	return indoor_fn.is_valid() and indoor_fn.call(p)


## Is there a rain puddle on the ground here? Same low spots as fx_puddle_mask in the shader.
func puddle_at(p: Vector3) -> bool:
	if puddles < 0.02 or is_indoor(p):
		return false
	var s := surface_at(p)
	if s != &"hard" and s != &"mud" and s != &"salt" and s != &"dust":
		return false
	var q := Vector2(p.x + 0.7 * sin(p.z * 0.83 + 0.4), p.z + 0.7 * sin(p.x * 0.71 + 2.1))
	var f := sin(q.x * 0.9 + 1.3) * sin(q.y * 1.1 + 0.7) + 0.5 * sin(q.x * 2.3 + q.y * 1.7)
	return f > lerpf(1.5, 0.75, puddles) + 0.03


func _dry_rate() -> float:
	if temp < 0.0:
		return 0.08
	return clampf((temp + 5.0) / 25.0, 0.15, 2.5) * (1.0 + wind.length() / 8.0)


# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	now += delta
	var sdt := delta * age_speed
	sim += sdt
	if air > 0.0:
		if rain > 0.02:
			wet = minf(1.0, wet + rain * sdt / 25.0)
		else:
			wet = maxf(0.0, wet - sdt * 0.012 * _dry_rate())
		if rain > 0.05 and wet > 0.6 and temp > -1.0:
			puddles = minf(1.0, puddles + rain * sdt / 50.0)
		elif temp > -1.0:
			puddles = maxf(0.0, puddles - sdt * 0.004 * _dry_rate())
		ice = move_toward(ice, 1.0 if temp < -1.0 else 0.0, sdt / 20.0)
	marks.step(sim, 48 if phone else 110, _mark_rates)
	var mpp := 0.02
	if camera:
		var vp := get_viewport()
		mpp = camera.size / maxf(float(vp.size.y) * vp.scaling_3d_scale, 1.0)
	parts.frame(now, Vector3(wind.x, 0.0, wind.y) * air, mpp)
	var wl := wind.length()
	var wd := wind / wl if wl > 0.01 else Vector2(1, 0)
	for m in _water_mats:
		m.set_shader_parameter("fx_now", now)
		m.set_shader_parameter("fx_wx", Vector4(wd.x, wd.y, wl, rain))
		m.set_shader_parameter("fx_ice", ice)
	_gusts(delta, wl)


## How one mark weathers over dt seconds (called a few marks per frame).
func _mark_rates(i: int, dt: float) -> void:
	var out := marks.indoor[i] == 0
	if air <= 0.0 and out:
		return                              # no air, no weather: prints stay
	var key: StringName = FxSurfaces.ORDER[marks.surf[i]]
	var s: Dictionary = FxSurfaces.TABLE[key]
	var r := 0.0
	if s["life"] > 0.0:
		r += 1.0 / s["life"]
	var w := wind.length()
	if key == &"trace_wet":
		r *= clampf((temp + 5.0) / 25.0, 0.2, 2.5)
	if out:
		r += s["wind"] * maxf(0.0, w - 4.0) / marks.firm[i]
		r += s["rain"] * rain
		r += 0.008 * snow                   # fresh snow fills it
		if key == &"snow" and temp > 2.0:
			r += 0.002 * (temp - 2.0)       # thaw
		if temp < 0.0:
			r *= s["frost"]                 # frost holds it
		elif temp > 30.0 and key == &"mud":
			r *= 0.4                        # baked hard
	var k := marks.kind[i]
	if k == FxMarks.GEAR:
		r *= 0.15
	elif k == FxMarks.BLOT:
		r *= 3.0
	marks.wear[i] += r * dt
	var hold: float = s["hold"]
	if out and hold > 0.0 and k != FxMarks.BLOT:
		if temp < -1.0:
			if marks.water[i] > 0.02:
				marks.frozen[i] = 1
		elif temp > 1.0:
			marks.frozen[i] = 0
		if marks.frozen[i] == 0:
			if rain > 0.05:
				marks.water[i] = minf(hold, marks.water[i] + rain * 0.05 * dt)
			elif marks.water[i] > 0.0:
				marks.water[i] = maxf(0.0, marks.water[i] - dt * 0.004 * clampf((temp + 5.0) / 25.0, 0.1, 2.5) * (1.0 + w / 10.0))


func _gusts(delta: float, wl: float) -> void:
	if air <= 0.0 or focus == null or wl < 7.0 or wet > 0.35:
		_gust_acc = 0.0
		return
	_gust_acc += (wl - 7.0) * (0.7 if phone else 1.3) * delta
	while _gust_acc >= 1.0:
		_gust_acc -= 1.0
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * 16.0
		var p := focus.global_position + Vector3(cos(a) * r, 0, sin(a) * r)
		if is_indoor(p) or depth_at(p) > 0.0:
			continue
		var s := FxSurfaces.get_s(surface_at(p))
		if s["puff"] == &"none" or s["puff"] == &"splat":
			continue
		var gy := ground_y(p)
		var c: Color = s["dust"]
		parts.emit(now, Vector3(p.x, gy + 0.12, p.z), Vector3(wind.x, 0.1, wind.y) * 0.45, Color(c.r, c.g, c.b, 0.34),
			_rng.randf_range(1.8, 2.8), 0.3, _rng.randf_range(1.4, 2.6), FxParticles.PUFF, 1.0, 0.0, gy, 1.0)


# ------------------------------------------------------------------ things that happen
## A foot lands. `feet` carries what the boots have on them (wet, dirt).
func footfall(feet: FxFeet, p: Vector3, yaw: float, speed: float) -> void:
	var gy := ground_y(p)
	p.y = gy
	var indoor := is_indoor(p)
	var key := surface_at(p)
	var s := FxSurfaces.get_s(key)
	var dir := Vector3(-sin(yaw), 0, -cos(yaw))
	if puddle_at(p) and ice < 0.5:
		splash(p, 0.3 + speed * 0.14)
		ripple(p, 0.5 + speed * 0.2)
		feet.boots_wet = 1.0
		return
	if s["print"] > 0.0:
		var damp := 0.0 if indoor else wet
		var strength: float = s["print"] * (1.0 + 0.5 * damp) * clampf(0.85 + speed * 0.06, 0.85, 1.15)
		var tint: Color = s["col"].darkened(0.72)
		if key == &"snow":
			tint = Color(0.5, 0.57, 0.72)
		var long := 1.0 + clampf((speed - 2.0) * 0.06, 0.0, 0.15)      # running prints smear a little longer
		marks.add(sim, FxMarks.BOOT, p, yaw, Vector2(0.17, 0.36 * long), tint, strength, s["relief"],
			FxSurfaces.index(key), 1.0 + 2.0 * damp, indoor, 0.0)
		puff(p, dir, speed, key, indoor)
		feet.carry = s["carry"]
		feet.carry_max = maxi(s["carry"], 1)
		feet.carry_col = s["col"].darkened(0.45)
		if key == &"mud" or (damp > 0.5 and key == &"dust"):
			feet.carry_col = FxSurfaces.TABLE[&"mud"]["col"].darkened(0.3)
		if feet.boots_wet > 0.0:
			feet.boots_wet = maxf(0.0, feet.boots_wet - 1.0 / 40.0)
		return
	# hard ground: nothing presses in, but the boots leave what they carry
	if not indoor and wet > 0.4:
		if speed > 2.0:
			splash(p, 0.12 + speed * 0.03)
		feet.carry = 0
		return
	if feet.boots_wet > 0.05:
		marks.add(sim, FxMarks.TRACE, p, yaw, Vector2(0.17, 0.36), Color(0.1, 0.11, 0.13), 0.42 * feet.boots_wet, 0.0,
			FxSurfaces.index(&"trace_wet"), 1.0, indoor)
		feet.boots_wet = maxf(0.0, feet.boots_wet - 1.0 / 14.0)
	elif feet.carry > 0:
		var k := float(feet.carry) / float(feet.carry_max)
		marks.add(sim, FxMarks.TRACE, p, yaw, Vector2(0.17, 0.36), feet.carry_col, 0.34 * k, 0.0,
			FxSurfaces.index(&"trace_dirt"), 1.0, indoor)
		feet.carry -= 1


## Crawling: a body smear with two knee furrows, no boot prints, no puffs (HTML game rule).
func drag(p: Vector3, yaw: float) -> void:
	p.y = ground_y(p)
	var key := surface_at(p)
	var s := FxSurfaces.get_s(key)
	if s["print"] <= 0.0 or depth_at(p) > 0.0:
		return
	var indoor := is_indoor(p)
	var tint: Color = Color(0.5, 0.57, 0.72) if key == &"snow" else s["col"].darkened(0.7)
	marks.add(sim, FxMarks.DRAG, p, yaw, Vector2(0.62, 0.34), tint, s["print"] * 0.75, s["relief"] * 0.7,
		FxSurfaces.index(key), 1.0 + 2.0 * (0.0 if indoor else wet), indoor)


## Taking a knee: one knee, the toe behind it, the other boot beside.
func knee(p: Vector3, yaw: float) -> void:
	p.y = ground_y(p)
	var key := surface_at(p)
	var s := FxSurfaces.get_s(key)
	if s["print"] <= 0.0 or depth_at(p) > 0.0:
		return
	var indoor := is_indoor(p)
	var tint: Color = Color(0.5, 0.57, 0.72) if key == &"snow" else s["col"].darkened(0.72)
	marks.add(sim, FxMarks.KNEE, p, yaw, Vector2(0.5, 0.66), tint, s["print"], s["relief"],
		FxSurfaces.index(key), 1.0 + 2.0 * (0.0 if indoor else wet), indoor)
	puff(p, Vector3.ZERO, 1.0, key, indoor, 0.7)


## A landing gear pad pressed into soft ground. size = (across, along) metres.
func stamp_gear(p: Vector3, yaw: float, size: Vector2) -> void:
	p.y = ground_y(p)
	var key := surface_at(p)
	var s := FxSurfaces.get_s(key)
	if s["print"] <= 0.0:
		return
	var tint: Color = Color(0.5, 0.57, 0.72) if key == &"snow" else s["col"].darkened(0.75)
	marks.add(sim, FxMarks.GEAR, p, yaw, size, tint, minf(0.75, s["print"] * 1.5), 1.0, FxSurfaces.index(key), 3.0, false)


## What a step throws up, by ground type and world. Small and low in Tessaly's air (the puffs fix),
## a bright fan of grains in Pell's vacuum that flies a clean arc and lies where it lands.
func puff(p: Vector3, dir: Vector3, speed: float, key: StringName, indoor := false, scale := 1.0) -> void:
	var s := FxSurfaces.get_s(key)
	var kind: StringName = s["puff"]
	if kind == &"none":
		return
	var sp := clampf(speed / 4.2, 0.2, 1.2)
	var c: Color = s["dust"]
	var gy := p.y
	var amt: float = s["amt"] * scale
	var vac := air <= 0.0 and not indoor
	if kind == &"vac" or vac:
		for i in int((8.0 + 6.0 * sp) * amt):
			var a := _rng.randf() * TAU
			var out := _rng.randf_range(0.06, 0.36)
			var v := Vector3(cos(a) * out, _rng.randf_range(0.55, 1.35) * (0.6 + 0.6 * sp), sin(a) * out) + dir * speed * 0.25
			var tl := 2.0 * v.y / g
			parts.emit(now, p + Vector3(0, 0.01, 0), v, Color(c.r, c.g, c.b, 0.95), tl + 1.5, _rng.randf_range(0.007, 0.016),
				0.012, FxParticles.GRAIN, 0.0, g, gy, 0.0)
		for i in int(5.0 * amt):
			var a := _rng.randf() * TAU
			var out := _rng.randf_range(0.05, 0.3)
			var v := Vector3(cos(a) * out, _rng.randf_range(0.4, 1.0) * (0.6 + 0.6 * sp), sin(a) * out) + dir * speed * 0.2
			parts.emit(now, p + Vector3(0, 0.01, 0), v, Color(c.r, c.g, c.b, 0.22), 2.0 * v.y / g + 1.5,
				_rng.randf_range(0.022, 0.044), 0.05, FxParticles.PUFF, 0.0, g, gy, 0.0)
		return
	var damp := 1.0 if indoor else 1.0 - smoothstep(0.15, 0.5, wet)
	var back := -dir * speed
	match kind:
		&"dust":
			if damp < 0.05:
				return
			for i in int((2.0 + 4.0 * sp) * amt):
				var v := back * _rng.randf_range(0.05, 0.14) + Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf_range(0.05, 0.15) * (1.0 + 1.5 * sp), _rng.randf_range(-0.2, 0.2))
				var s0 := _rng.randf_range(0.03, 0.06) * (1.0 + 1.2 * sp)
				parts.emit(now, p + Vector3(_rng.randf_range(-0.05, 0.05), 0.02, _rng.randf_range(-0.05, 0.05)), v,
					Color(c.r, c.g, c.b, 0.6 * damp), _rng.randf_range(0.6, 1.05) * (1.0 + 0.6 * sp), s0, s0 * 3.2,
					FxParticles.PUFF, 3.0, 0.25, gy, 1.0)
			_grains(p, back, c, 2 + int(sp * 2.0), 0.5, 0.9, 0.6)
		&"sand":
			_grains(p, -back * 0.6, c, int((4.0 + 4.0 * sp) * amt), 0.4, 1.0 * (0.6 + sp), 0.7 * damp + 0.3)
			if damp > 0.3:
				parts.emit(now, p + Vector3(0, 0.02, 0), back * 0.08 + Vector3(0, 0.1, 0), Color(c.r, c.g, c.b, 0.18 * damp), 0.8,
					0.05, 0.16, FxParticles.PUFF, 3.0, 0.3, gy, 1.0)
		&"flake":
			_grains(p, back * 0.4, c, 2 + int(sp * 2.0), 0.3, 0.7, 0.8)
			parts.emit(now, p + Vector3(0, 0.02, 0), back * 0.06 + Vector3(0, 0.08, 0), Color(c.r, c.g, c.b, 0.14 * damp), 0.7,
				0.04, 0.13, FxParticles.PUFF, 3.0, 0.3, gy, 1.0)
		&"splat":
			if speed > 2.4 or wet > 0.5:
				_grains(p, -back * 0.3, c, 3 + int(sp * 3.0), 0.7, 1.5, 1.0)
		&"powder":
			for i in int((2.0 + 3.0 * sp) * amt):
				var v := back * _rng.randf_range(0.04, 0.12) + Vector3(_rng.randf_range(-0.25, 0.25), _rng.randf_range(0.1, 0.3) * (1.0 + sp), _rng.randf_range(-0.25, 0.25))
				var s0 := _rng.randf_range(0.04, 0.08) * (1.0 + sp)
				parts.emit(now, p + Vector3(0, 0.03, 0), v, Color(c.r, c.g, c.b, 0.5), _rng.randf_range(0.7, 1.1), s0, s0 * 2.6,
					FxParticles.PUFF, 2.5, 0.5, gy, 1.0)


func _grains(p: Vector3, bias: Vector3, c: Color, n: int, up0: float, up1: float, alpha: float) -> void:
	for i in n:
		var v := bias * _rng.randf_range(0.1, 0.35) + Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(up0, up1), _rng.randf_range(-0.4, 0.4))
		var drag_k := 0.7 if air > 0.0 else 0.0
		var life := 2.0 * v.y / g + (0.25 if air > 0.0 else 1.5)
		parts.emit(now, p + Vector3(0, 0.02, 0), v, Color(c.r, c.g, c.b, alpha), life, _rng.randf_range(0.012, 0.022), 0.014,
			FxParticles.GRAIN, drag_k, g, p.y, 0.0)


## Water thrown up: droplets that fall back. p = point on the water or wet ground.
func splash(p: Vector3, power: float) -> void:
	var n := int((6.0 + 10.0 * power) * (0.6 if phone else 1.0))
	for i in n:
		var a := _rng.randf() * TAU
		var out := _rng.randf_range(0.3, 1.2) * power
		var v := Vector3(cos(a) * out, _rng.randf_range(1.0, 2.6) * sqrt(power), sin(a) * out)
		parts.emit(now, p + Vector3(0, 0.03, 0), v, Color(0.86, 0.91, 0.96, 0.85), minf(2.0 * v.y / g + 0.15, 1.6),
			_rng.randf_range(0.02, 0.04), 0.02, FxParticles.DROP, 0.3 if air > 0.0 else 0.0, g, p.y, 0.1)


## A ring spreading on water (and on puddles) from p.
func ripple(p: Vector3, strength: float) -> void:
	_rip[_rip_i] = Vector4(p.x, p.z, now, strength)
	_rip_i = (_rip_i + 1) % _rip.size()
	ripples_made += 1
	for m in _water_mats:
		m.set_shader_parameter("fx_ripples", _rip)


## A drop falls from a wet body and leaves a dark blot.
func drip(p: Vector3, from_height: float) -> void:
	var gy := ground_y(p)
	parts.emit(now, Vector3(p.x, gy + from_height, p.z), Vector3(0, -0.2, 0), Color(0.86, 0.91, 0.96, 0.8),
		sqrt(2.0 * from_height / g) + 0.05, 0.022, 0.022, FxParticles.DROP, 0.0, g, gy, 0.0)
	if depth_at(p) > 0.0:
		return
	marks.add(sim, FxMarks.BLOT, Vector3(p.x, gy, p.z), 0.0, Vector2.ONE * _rng.randf_range(0.05, 0.1), Color(0.1, 0.11, 0.13), 0.3, 0.0,
		FxSurfaces.index(&"trace_wet"), 1.0, is_indoor(p))


## Breath fog in the cold (under 6 C, with air, visor open, outdoors).
func breath(p: Vector3, yaw: float) -> void:
	var dir := Vector3(-sin(yaw), 0, -cos(yaw))
	for i in 3:
		parts.emit(now, p + dir * 0.14, dir * _rng.randf_range(0.25, 0.45) + Vector3(_rng.randf_range(-0.05, 0.05), 0.06, _rng.randf_range(-0.05, 0.05)),
			Color(0.96, 0.97, 1.0, 0.42), _rng.randf_range(1.0, 1.5), 0.05, _rng.randf_range(0.18, 0.26), FxParticles.PUFF, 2.5, -0.05, -1000.0, 1.0)


## Thruster blast on the ground around c: a ring of dust racing outward (spray on water, grains
## that fly far on Pell), and it wipes footprints inside the radius. Call every frame while it blows.
func wash(c: Vector3, radius: float, power: float, delta: float) -> void:
	if power <= 0.01:
		return
	marks.wear_radius(c, radius * 0.8, power * delta * 0.9)
	_wash_acc += power * delta * (45.0 if phone else 90.0)
	while _wash_acc >= 1.0:
		_wash_acc -= 1.0
		var a := _rng.randf() * TAU
		var r := radius * _rng.randf_range(0.25, 0.9)
		var d := Vector3(cos(a), 0, sin(a))
		var p := c + d * r
		var gy := ground_y(p)
		p.y = gy
		if depth_at(p) > 0.0:
			p.y = water_fn.call(p)
			splash(p, 0.5 * power)
			ripple(p, 0.8 * power)
			continue
		var s := FxSurfaces.get_s(surface_at(p))
		if s["puff"] == &"none" or s["puff"] == &"splat" or wet > 0.6:
			continue
		var col: Color = s["dust"]
		if air > 0.0:
			var v := d * _rng.randf_range(6.0, 14.0) * (0.4 + 0.6 * power) + Vector3(0, _rng.randf_range(0.6, 2.2), 0)
			var lc := col.lerp(Color.WHITE, 0.3)
			parts.emit(now, p + Vector3(0, 0.3, 0), v, Color(lc.r, lc.g, lc.b, 0.5), _rng.randf_range(1.8, 3.0),
				1.6, _rng.randf_range(3.5, 5.5), FxParticles.PUFF, 1.2, -0.25, gy, 0.6)
		else:
			var v := d * _rng.randf_range(8.0, 20.0) * (0.4 + 0.6 * power) + Vector3(0, _rng.randf_range(0.6, 2.4), 0)
			parts.emit(now, p + Vector3(0, 0.05, 0), v, Color(col.r, col.g, col.b, 0.8), 2.0 * v.y / g + 1.0,
				0.03, 0.03, FxParticles.GRAIN, 0.0, g, gy, 0.0)


## Wears away every mark within radius of c (blast, flood, a dragged crate...). amount 1 = gone.
func scour(c: Vector3, radius: float, amount: float) -> void:
	marks.wear_radius(c, radius, amount)


func clear() -> void:
	marks.clear()
	parts.clear(now)
