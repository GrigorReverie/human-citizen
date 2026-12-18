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
##   fx.set_world(&"pell")                       # the world's rules (mechanics/world_rules.gd): gravity, air, liquids
##   fx.set_world(&"tessaly", {"temp": -4.0})    # ... a region of it
##   waters.hook_fx(fx)                          # every water body of the place (mechanics/water/waters.gd)
##   fx.set_weather({"rain": 0.8, "wind": Vector2(6, 0), "temp": 12.0, "snow": 0.0})
##   fx.register_water(pond_material)            # a shader that includes fx_water.gdshaderinc
##   fx.wash(ground_point, radius, power, delta) # thruster blast (dust ring, wipes prints)
##   fx.stamp_gear(point, yaw, Vector2(1.2, 2.0))
##   fx.ground_feel(p) -> Vector3(sink m, speed kept, suck)  # deep snow / mud: walkers sink and slow
##   fx.register_ground(snow_material)          # a ground shader that includes fx_deform.gdshaderinc (deep snow tracks)
##
## Weather drives the rest: `wet` (how wet the ground is), `puddles`, `ice`, how fast marks wear.

var world_key := &"tessaly"
var rules := WorldRules.make(&"tessaly")   # the world's rules; g and air below are its numbers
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
## the painted ground colour at a point (alpha 0 = unknown, use the table's dust). Dust kicked up takes this colour so a
## red canyon throws red dust and a pale salt pan pale flakes. Optional.
var ground_col_fn := Callable()
## small plants (grass, tufts) 0..1 at a point: the blast tears bits off them. Optional.
var veg_fn := Callable()
var blood_drops := 0
## 0..1: how bad a headache is (the colour drains, a soft vignette throbs in at random). Set from health.
var headache := 0.0
var ache_k := 0.0
var ache_pulse := 0.0
var _ache_t := 1.0
var _ache_beats := 0
var _view: ColorRect
var wash_slots: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]   # x, z, power, reach: what the plant shader sees
var wash_dirs: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]    # downstream x, z, slant
var _wash_hits: Array[Vector4] = []
var _wash_hit_dirs: Array[Vector4] = []
var _wash_dn := Vector3.ZERO
var _wash_slant := 0.0
var water_fn := Callable()
var flow_fn := Callable()          # (p) -> current at p, m/s along x, z (rivers); set by Waters.hook_fx
var waters: Waters                 # the place's water bodies, when it uses the library
var ground_fn := Callable()
var snow_depth_fn := Callable()   # (p) -> metres of snow lying there (optional; default the table depth)
var indoor_fn := Callable()
## a film of loose ground on paving (a desert pad collects drifted dust): what an engine blast lifts off
## bare "hard" ground instead of a little grit. &"" = none (clean paving).
var blast_film := &""
var camera: Camera3D
var focus: Node3D               # where gusts appear (usually the captain)

var marks: FxMarks
var deform := FxDeform.new()   # deep snow: one carved depth map, tracks merge where they cross
var snow_holes := 0            # boot holes carved (tests)
var parts: FxParticles
var walkers: Array[FxFeet] = []
var ripples_made := 0
var _rip: Array[Vector4] = []
var _rip_i := 0
var _trail: Array[Vector4] = []           # wake: where the wader has been in water (x, z, time, speed), newest first
var _head := Vector4.ZERO                 # wake: the wader now (x, z, velocity x, z)
var _head_depth := 0.0                    # water depth at the wader now (0 = out of the water)
var wake_points := 0
var carried_steps := 0                    # prints made with what the boots brought from another ground (tests)
var _water_mats: Array[ShaderMaterial] = []
var _gust_acc := 0.0
var _wash_acc := 0.0
var _sweeps: Array[Vector3] = []          # x, z, time of recent blast-swept marks
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	for i in 16:
		_rip.append(Vector4(0, 0, -100, 0))
	for i in 24:
		_trail.append(Vector4(0, 0, -100, 0))


func _ready() -> void:
	phone = OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile")
	marks = FxMarks.new(640 if phone else 1024)
	marks.name = "Marks"
	add_child(marks)
	parts = FxParticles.new(1024 if phone else 2200)
	parts.name = "Particles"
	add_child(parts)
	_rng.seed = 58


# ------------------------------------------------------------------ setup
func set_world(key: StringName, over := {}) -> void:
	set_rules(WorldRules.make(key, over))


func set_rules(r: WorldRules) -> void:
	rules = r
	world_key = r.key
	g = r.g
	air = r.air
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


## A ground material whose shader includes fx_deform.gdshaderinc: deep snow tracks show in it.
func register_ground(mat: ShaderMaterial) -> void:
	deform.register(mat)


## Carving only happens in deep snow, outdoors or in, never under water.
## How deep the snow lies at p (m). The place sets snow_depth_fn; without it snow is the table's depth.
func snow_depth(p: Vector3) -> float:
	if surface_at(p) != &"snow" or depth_at(p) > 0.0:
		return 0.0
	if snow_depth_fn.is_valid():
		return snow_depth_fn.call(p)
	return FxSurfaces.get_s(&"snow")["sink"]


## Share of snow depth a body clears as it wades: none at ankle depth (only prints), most of it
## from the knee up (a cleared path, the boots going only a little deeper than its floor).
static func snow_clear(d: float) -> float:
	return 0.85 * pow(smoothstep(0.05, 0.8, d), 0.7)


func is_snow(p: Vector3) -> bool:
	return surface_at(p) == &"snow" and depth_at(p) <= 0.0


func register_water(mat: ShaderMaterial) -> void:
	if not _water_mats.has(mat):
		_water_mats.append(mat)
		mat.set_shader_parameter("fx_ripples", _rip)


## Ground of the Halden Flats pad scene (main.gd): paved apron, dusty plain beyond.
static func halden_pad_surface(p: Vector3) -> StringName:
	return &"hard" if maxf(absf(p.x), absf(p.z)) < 52.5 else &"dust"


# ------------------------------------------------------------------ the place
## Colour of what a step or a blast throws up at p: the ground's own colour, a touch paler (fine dust catches the light),
## so the puff matches the biome. Snow powder and mud splats keep their table colour; paving falls back to the table grit.
func dust_col(p: Vector3, s: Dictionary) -> Color:
	var c: Color = s["dust"]
	var kind: StringName = s["puff"]
	if not ground_col_fn.is_valid() or kind == &"powder" or kind == &"splat":
		return c
	var g: Color = ground_col_fn.call(p)
	if g.a <= 0.0:
		return c
	g.a = 1.0
	# the terrain lights its biome colour as a linear value (pow 2.2), so the puff must too or it reads pale and washed out;
	# then a little brighter and a touch toward the sunlit haze so it still shows against the ground it came off
	var l := g.srgb_to_linear()
	return Color(minf(l.r * 1.45, 1.0), minf(l.g * 1.45, 1.0), minf(l.b * 1.45, 1.0)).lerp(Color(0.92, 0.88, 0.8), 0.1)


func surface_at(p: Vector3) -> StringName:
	if surface_fn.is_valid():
		return surface_fn.call(p)
	return rules.ground


func ground_y(p: Vector3) -> float:
	return ground_fn.call(p) if ground_fn.is_valid() else 0.0


## water depth at p in metres (0 = dry). No liquid water without air.
func depth_at(p: Vector3) -> float:
	if air <= 0.0 or not water_fn.is_valid():
		return 0.0
	var wy: float = water_fn.call(p)
	return maxf(wy - ground_y(p), 0.0) if wy > -1e8 else 0.0


## the current at p (m/s along world x, z); zero in still water and on land
func flow_at(p: Vector3) -> Vector2:
	if not flow_fn.is_valid() or depth_at(p) <= 0.0:
		return Vector2.ZERO
	return flow_fn.call(p)


## the liquid at p (&"water", &"brine" ...), &"" where it is dry
func liquid_at(p: Vector3) -> StringName:
	if depth_at(p) <= 0.0:
		return &""
	return waters.liquid_at(p) if waters else rules.liquid


func is_indoor(p: Vector3) -> bool:
	return indoor_fn.is_valid() and indoor_fn.call(p)


## How the ground takes a foot at p: x = how far a standing walker sinks in (m), y = share of walking
## speed kept, z = how hard it holds the foot as it lifts (mud suction). Frozen mud is firm.
func ground_feel(p: Vector3) -> Vector3:
	if depth_at(p) > 0.04 or is_indoor(p):
		return Vector3(0.0, 1.0, 0.0)
	var key := surface_at(p)
	var s := FxSurfaces.get_s(key)
	if key == &"mud" and temp < -2.0 and air > 0.0:
		return Vector3(0.03, 0.95, 0.0)
	if key == &"snow":
		# the legs go nearly to the bottom; going gets slow from the knee up, a crawl at the waist
		var d := snow_depth(p)
		return Vector3(d * 0.92, lerpf(1.0, 0.25, smoothstep(0.05, 1.15, d)), 0.15 * smoothstep(0.1, 0.4, d))
	return Vector3(s["sink"], s["slow"], s["suck"])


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


## Share of a snow track's depth filled in per second: time, falling snow, wind; frost holds it.
func _snow_fill_rate() -> float:
	var s: Dictionary = FxSurfaces.TABLE[&"snow"]
	var r := 3.0 / float(s["life"]) + 0.02 * snow + 2.0 * float(s["wind"]) * maxf(0.0, wind.length() - 4.0)
	if temp < 0.0:
		r *= float(s["frost"])
	elif temp > 2.0:
		r += 0.0005 * (temp - 2.0)          # thaw softens the edges and slumps them in
	return r


func _dry_rate() -> float:
	if temp < 0.0:
		return 0.08
	return clampf((temp + 5.0) / 25.0, 0.15, 2.5) * (1.0 + wind.length() / 8.0)


# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	now += delta
	_wash_globals(delta)
	_view_step(delta)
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
	if focus:
		deform.follow(focus.global_position)
	if air > 0.0:
		deform.fill(_snow_fill_rate() * sdt)
	deform.flush()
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
		m.set_shader_parameter("fx_trail", _trail)
		m.set_shader_parameter("fx_head", _head)
		m.set_shader_parameter("fx_head_depth", _head_depth)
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
	elif k == FxMarks.SWEEP:
		r = r * 0.4 + (0.03 * rain if out else 0.0)
	elif k == FxMarks.BLOT:
		r *= 3.0
	elif k == FxMarks.BLOOD:
		# Grigor 2026-12-17: all blood (drops, trails, splatter, pools) fades in 15 minutes, 5 on the moon (Pell)
		r = 1.0 / (300.0 if world_key == &"pell" else 900.0) + (0.02 * rain if out else 0.0)
	marks.wear[i] += r * dt
	var hold: float = s["hold"]
	if out and hold > 0.0 and k != FxMarks.BLOT and k != FxMarks.BLOOD:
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
		var c: Color = dust_col(p, s)
		parts.emit(now, Vector3(p.x, gy + 0.12, p.z), Vector3(wind.x, 0.1, wind.y) * 0.45, Color(c.r, c.g, c.b, 0.34),
			_rng.randf_range(1.8, 2.8), 0.3, _rng.randf_range(1.4, 2.6), FxParticles.PUFF, 1.0, 0.0, gy, 1.0)


# ------------------------------------------------------------------ things that happen
## the sound of feet listens here: (p, ground key, indoor, speed, water depth) for every foot that lands (GameSound)
var step_cb := Callable()


## A foot lands. `feet` carries what the boots have on them (wet, dirt).
func footfall(feet: FxFeet, p: Vector3, yaw: float, speed: float) -> void:
	var gy := ground_y(p)
	p.y = gy
	var indoor := is_indoor(p)
	var key := surface_at(p)
	var s := FxSurfaces.get_s(key)
	var dir := Vector3(-sin(yaw), 0, -cos(yaw))
	if step_cb.is_valid():
		step_cb.call(p, key, indoor, speed, 0.0)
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
		var feel := ground_feel(p)
		var centre := feet.body.global_position if feet.body else p
		centre.y = gy
		if key == &"snow" and snow_depth(p) > 0.015:
			var sd := snow_depth(p)
			snow_hole(p, dir, sd)
			if sd > 0.12:
				# deep: the snow heaves up off his thighs and waist, at the body, not out at the boot
				var deep := smoothstep(0.3, 0.7, sd)
				var at := p.lerp(Vector3(centre.x, p.y, centre.z) + dir * 0.14, deep)
				clods(at, dir, speed, key, clampf(0.4 + sd, 0.4, 1.5), deep)
		elif feel.x > 0.1:
			marks.add(sim, FxMarks.DEEP, p, yaw, Vector2(0.4, 0.62), s["col"].darkened(0.38), 1.0, feel.x * 0.75,
				FxSurfaces.index(key), 1.0 + 2.0 * damp, indoor, 0.0)
			clods(p, dir, speed, key, 1.0)
		elif key == &"sand" and damp < 0.35:
			# dry sand will not hold a shape: a soft dish, a bit bigger than the boot, rim spilling in
			marks.add(sim, FxMarks.SLUMP, p, yaw, Vector2(0.24, 0.42 * long), tint, strength * 0.8, s["relief"] * 0.7,
				FxSurfaces.index(key), 1.0, indoor, 0.0)
		else:
			marks.add(sim, FxMarks.BOOT, p, yaw, Vector2(0.17, 0.36 * long), tint, strength, s["relief"],
				FxSurfaces.index(key), 1.0 + 2.0 * damp, indoor, 0.0)
		feet.last_centre = centre
		puff(p, dir, speed, key, indoor)
		if feet.carry > 0 and feet.carry_key != key and feet.carry_key != &"":
			# coming off another ground: the boots still shed what they picked up there, a little less
			# each step (mud smears, sand and dust dust the print, snow drops off in crumbs)
			var kc := float(feet.carry) / float(feet.carry_max)
			marks.add(sim, FxMarks.TRACE, p + dir * 0.02, yaw, Vector2(0.17, 0.36), feet.carry_col, 0.4 * kc, 0.0,
				FxSurfaces.index(&"trace_dirt"), 1.0, indoor)
			if feet.carry_key == &"snow":
				clods(p, dir, 0.6, &"snow", 0.35 * kc)
			feet.carry -= 1
			carried_steps += 1
		else:
			feet.carry = s["carry"]
			feet.carry_max = maxi(s["carry"], 1)
			feet.carry_key = key
			feet.carry_col = s["col"].darkened(0.45) if key != &"snow" else Color(0.93, 0.95, 0.98)
			if key == &"sand" or key == &"salt":
				feet.carry_col = s["col"].lightened(0.15)
			if key == &"mud" or (damp > 0.5 and key == &"dust"):
				feet.carry_col = FxSurfaces.TABLE[&"mud"]["col"].darkened(0.3)
				feet.carry_key = &"mud"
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
		if feet.carry_key == &"snow":
			clods(p, Vector3(-sin(yaw), 0, -cos(yaw)), 0.6, &"snow", 0.35 * k)
		feet.carry -= 1
		carried_steps += 1
	if feet.carry <= 0:
		feet.carry_key = &""


## Deep snow: the boot goes in at a slant and drags forward, so each hole is long, shallow at the
## heel and deepest at the toe. Carved into the depth map (so holes and paths merge cleanly).
func snow_hole(p: Vector3, dir: Vector3, d: float) -> void:
	# shallow: a short, clean boot print. Deeper: the boot slants in and drags (longer, wider), but the
	# body has already cleared most of the depth, so the print is only a little dip in the path floor.
	var s := smoothstep(0.1, 0.6, d)
	var back := lerpf(0.12, 0.24, s)
	var fwd := lerpf(0.13, 0.15, s)
	var a := Vector2(p.x, p.z) - Vector2(dir.x, dir.z) * back
	var b := Vector2(p.x, p.z) + Vector2(dir.x, dir.z) * fwd
	var k := snow_clear(d)
	var hole := minf(d * maxf(0.85, k + (1.0 - k) * 0.6), FxDeform.MAX_DEPTH)
	deform.carve(a, b, lerpf(0.065, 0.09, s), lerpf(0.075, 0.12, s), hole * 0.85, hole, lerpf(0.035, 0.08, s), is_snow)
	snow_holes += 1


## The legs (deeper: the whole body) plough a path through snow between a and b, and push a bow of
## snow ahead that is left beside the path as a berm.
var _plough_end := Vector2.INF

func plough(a: Vector3, b: Vector3, d: float, stance: int) -> void:
	var k := snow_clear(d)
	if k < 0.02:
		return
	var r: float = lerpf(0.12, 0.3, smoothstep(0.1, 1.0, d)) * [1.0, 1.25, 1.6][stance]
	var depth: float = d * k * [1.0, 1.0, 0.8][stance]
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var cont := a2.distance_to(_plough_end) < 0.001
	_plough_end = b2
	deform.carve(a2, b2, r, r, depth, depth, r, is_snow, INF, 0.0, not cont)
	if d > 0.2:
		deform.berm(a2, b2, r * 1.45, r * 2.9, clampf(0.09 * d, 0.0, 0.14), is_snow)


## Lumps thrown out of deep ground: snow kicked forward and to the sides as the leg ploughs through,
## mud flung off the back of the boot as it pulls free. They land and lie a moment.
func clods(p: Vector3, dir: Vector3, speed: float, key: StringName, scale := 1.0, deep := 0.0) -> void:
	var s := FxSurfaces.get_s(key)
	var c: Color = s["col"]
	var snowy := key == &"snow"
	var n := int((3 + int(speed * 1.2)) * scale * (0.6 if phone else 1.0))
	for i in n:
		var side := _rng.randf_range(-1.0, 1.0)
		var right := Vector3(-dir.z, 0, dir.x)
		var v: Vector3
		if snowy:
			v = dir * _rng.randf_range(0.4, 1.3) * (1.0 - 0.7 * deep) + right * side * (0.9 + 0.5 * deep) \
				+ Vector3(0, _rng.randf_range(0.9, 2.0) * (1.0 - 0.35 * deep), 0)
		else:
			v = -dir * _rng.randf_range(0.5, 1.6) + right * side * 0.5 + Vector3(0, _rng.randf_range(1.2, 2.4), 0)
		var cc := c.lightened(_rng.randf_range(0.0, 0.12)) if snowy else c.darkened(_rng.randf_range(0.2, 0.45))
		var sz := _rng.randf_range(0.035, 0.08) if snowy else _rng.randf_range(0.025, 0.055)
		parts.emit(now, p + Vector3(0, 0.08, 0), v, Color(cc.r, cc.g, cc.b, 1.0), 2.0 * v.y / g + (1.4 if snowy else 2.2),
			sz, sz * 0.9, FxParticles.CLOD, 0.3 if air > 0.0 else 0.0, g, p.y, 0.0)
	if snowy and air > 0.0:
		for i in 2:
			var v := dir * 0.3 + Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(0.3, 0.6), _rng.randf_range(-0.3, 0.3))
			parts.emit(now, p + Vector3(0, 0.15, 0), v, Color(0.97, 0.98, 1.0, 0.55), _rng.randf_range(0.6, 1.0), 0.08, 0.26,
				FxParticles.PUFF, 2.5, 0.4, p.y, 1.0)


## A drop of blood from a wound (Grigor 2026-12-13: bleeding leaves a small trace that fades over time).
## Walking smears it into a short tail along the way he goes; it darkens as it dries and is gone in a few minutes.
func blood(p: Vector3, yaw: float, speed: float, stance := 0) -> void:
	if depth_at(p) > 0.02:
		return
	p.y = ground_y(p)
	if surface_at(p) == &"snow":
		p.y -= deform.depth_at(p) if deform else 0.0
	var key := surface_at(p)
	var sz := randf_range(0.1, 0.16) * (1.0 + 0.5 * clampf(speed - 0.4, 0.0, 1.5))
	var col := Color(0.42, 0.03, 0.04).darkened(randf_range(0.0, 0.2))
	# relief carries the drop's own seed (satellites, tail), the shader dries it by wear
	marks.add(sim, FxMarks.BLOOD, p, yaw + randf_range(-0.3, 0.3), Vector2(sz, sz * (1.0 + 0.9 * clampf(speed, 0.0, 1.5))),
		col, 1.0, randf(), FxSurfaces.index(key), 1.0, is_indoor(p), 0.0)
	blood_drops += 1


## A splatter where someone is hit: a few drops thrown out to the sides, away from the shot.
func blood_splat(p: Vector3, dir: Vector3, n := 5) -> void:
	var yaw := atan2(-dir.x, -dir.z)
	for _i in n:
		var off := dir * randf_range(0.1, 0.9) + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))
		blood(p + off, yaw, randf_range(0.0, 1.2))


## A pool under someone who went down: a few big overlapping blots.
func blood_pool(p: Vector3, r := 1.1) -> void:
	for _i in 3:
		var q := p + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2))
		if depth_at(q) > 0.02:
			continue
		q.y = ground_y(q)
		var sz := r * randf_range(0.8, 1.3)
		marks.add(sim, FxMarks.BLOOD, q, randf() * TAU, Vector2(sz, sz), Color(0.36, 0.02, 0.03), 1.0, randf(),
			FxSurfaces.index(surface_at(q)), 1.0, is_indoor(q), 0.0)
		blood_drops += 1


## Crawling: a body smear with two knee furrows, no boot prints, no puffs (HTML game rule).
func drag(p: Vector3, yaw: float) -> void:
	p.y = ground_y(p)
	var key := surface_at(p)
	var s := FxSurfaces.get_s(key)
	if s["print"] <= 0.0 or depth_at(p) > 0.0 or (key == &"snow" and snow_depth(p) > 0.15):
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
	if key == &"snow" and snow_depth(p) > 0.015:
		var fw := Vector2(-sin(yaw), -cos(yaw))
		var rt := Vector2(-fw.y, fw.x)
		var k := Vector2(p.x, p.z) + rt * -0.1 + fw * 0.12
		var sd := snow_depth(p)
		deform.carve(k, k - fw * 0.3, 0.1, 0.07, minf(sd, 0.3), minf(sd, 0.3) * 0.6, 0.04, is_snow)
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
	var c: Color = dust_col(p, s)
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
			# a few flat painted puffs, mostly small, now and then one big kick; running throws more and bigger
			_wisps(p, back, c, int((2.0 + 4.0 * sp) * amt), 0.025, 0.11 * (1.0 + 0.8 * sp), 0.62 * damp, 0.14 * (1.0 + 1.5 * sp), 0.9 * (1.0 + 0.6 * sp))
			_grains(p, back, c, 2 + int(sp * 2.0), 0.5, 0.9, 0.6)
		&"sand":
			_grains(p, -back * 0.6, c, int((4.0 + 4.0 * sp) * amt), 0.4, 1.0 * (0.6 + sp), 0.7 * damp + 0.3)
			if damp > 0.3:
				_wisps(p, back, c, 1 + int(2.0 * sp), 0.03, 0.09 * (1.0 + sp), 0.32 * damp, 0.1, 0.8)
		&"flake":
			_grains(p, back * 0.4, c, 2 + int(sp * 2.0), 0.3, 0.7, 0.8)
			_wisps(p, back, c, 1 + int(sp * 1.5), 0.02, 0.07, 0.28 * damp, 0.08, 0.7)
		&"splat":
			if speed > 2.4 or wet > 0.5:
				_grains(p, -back * 0.3, c, 3 + int(sp * 3.0), 0.7, 1.5, 1.0)
		&"powder":
			_wisps(p, back, c, int((2.0 + 3.0 * sp) * amt), 0.035, 0.13 * (1.0 + sp), 0.6, 0.25 * (1.0 + sp), 0.9)


## Step puffs as flat painted shapes (FxParticles.WISP: curls, smears, clusters, swirls, picked by seed).
## Sizes lean small with the odd big one, each a little lighter or darker, each living its own time.
func _wisps(p: Vector3, back: Vector3, c: Color, n: int, size_lo: float, size_hi: float, alpha: float, rise: float, life: float) -> void:
	n = maxi(n + _rng.randi_range(-1, 1), 1)
	for i in n:
		var k := pow(_rng.randf(), 2.2)
		var s0 := lerpf(size_lo, size_hi, k)
		var v := back * _rng.randf_range(0.04, 0.16) + Vector3(_rng.randf_range(-0.25, 0.25), _rng.randf_range(0.03, rise) * (1.0 - 0.5 * k), _rng.randf_range(-0.25, 0.25))
		var shade := _rng.randf_range(-0.08, 0.08)
		var cc := c.lightened(shade) if shade > 0.0 else c.darkened(-shade)
		parts.emit(now, p + Vector3(_rng.randf_range(-0.07, 0.07), 0.02, _rng.randf_range(-0.07, 0.07)), v,
			Color(cc.r, cc.g, cc.b, alpha * lerpf(1.0, 0.8, k)), life * _rng.randf_range(0.7, 1.3) * (1.0 + 0.6 * k),
			s0, s0 * _rng.randf_range(1.7, 3.2), FxParticles.WISP, 3.0, 0.25, p.y, 1.0)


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


## The wader moving through water (called every frame by FxFeet while in water, depth 0 once out):
## its path is kept so the water draws a wake behind it, a bow wave ahead and churned water close behind.
func wade(p: Vector3, vel: Vector2, d: float) -> void:
	_head = Vector4(p.x, p.z, vel.x, vel.y)
	_head_depth = d
	if d <= 0.04:
		return
	var sp := vel.length()
	var last := Vector2(_trail[0].x, _trail[0].y)
	var gap := maxf(0.1, sp * 0.14)
	if _trail[0].z < 0.0 or Vector2(p.x, p.z).distance_to(last) >= gap:
		_trail.pop_back()
		_trail.push_front(Vector4(p.x, p.z, now, sp * clampf(d / 0.45, 0.45, 1.25)))
		wake_points += 1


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
			Color(0.96, 0.97, 1.0, 0.42), _rng.randf_range(1.0, 1.5), 0.05, _rng.randf_range(0.18, 0.26), FxParticles.STEAM, 2.5, -0.05, -1000.0, 1.0)


## Thruster blast on the ground around c: the engines hammer the ground. Sharp dashes of dust shoot
## out low and fast and stop short, ragged clouds of every size roll out after them, grit flies in
## flat arcs, and the ground under the pod is swept clean in streaks. On water: spray and rings; on
## Pell no clouds at all, only grains flying far. Wipes footprints inside the radius.
## Call every frame while it blows; power 0..1.
func _view_step(delta: float) -> void:
	ache_k = move_toward(ache_k, headache, delta * 0.5)
	if ache_k <= 0.001 and _view == null:
		return
	if _view == null:
		var layer := CanvasLayer.new()
		layer.layer = -1                     # over the world, under the HUD
		add_child(layer)
		_view = ColorRect.new()
		_view.set_anchors_preset(Control.PRESET_FULL_RECT)
		_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = preload("res://fx/shaders/fx_view.gdshader")
		_view.material = m
		layer.add_child(_view)
	# the throb: a beat (sometimes two close together) at uneven gaps, quick to come, slow to go
	_ache_t -= delta
	if _ache_t <= 0.0:
		ache_pulse = 1.0
		if _ache_beats == 0 and _rng.randf() < 0.35:
			_ache_beats = 1
			_ache_t = _rng.randf_range(0.28, 0.4)
		else:
			_ache_beats = 0
			_ache_t = _rng.randf_range(1.1, 3.6)
	ache_pulse = maxf(ache_pulse - delta / 0.75, 0.0)
	var pl := ache_pulse * ache_pulse * (3.0 - 2.0 * ache_pulse)
	_view.visible = ache_k > 0.001
	_view.material.set_shader_parameter("ache", ache_k)
	_view.material.set_shader_parameter("pulse", pl)


## The plant shaders read one blast per pod (fx_wash0..3): each hit this frame feeds the nearest slot, the
## power eases up fast and dies away a little slower, so plants settle once the engines lift.
func _wash_globals(delta: float) -> void:
	var used := [false, false, false, false]
	for hj in _wash_hits.size():
		var hit := _wash_hits[hj]
		var bi := -1
		var bd := 1e9
		for i in 4:
			if used[i]:
				continue
			var w := wash_slots[i]
			var d := Vector2(w.x - hit.x, w.y - hit.y).length() if w.z > 0.001 else 500.0 + float(i)
			if d < bd:
				bd = d
				bi = i
		if bi < 0:
			continue
		used[bi] = true
		var w := wash_slots[bi]
		var pw := move_toward(w.z if bd < 20.0 else 0.0, hit.z, delta * 3.0)
		wash_slots[bi] = Vector4(hit.x, hit.y, pw, hit.w)
		wash_dirs[bi] = _wash_hit_dirs[hj]
	for i in 4:
		if not used[i]:
			var w := wash_slots[i]
			wash_slots[i] = Vector4(w.x, w.y, move_toward(w.z, 0.0, delta * 1.2), w.w)
		RenderingServer.global_shader_parameter_set("fx_wash%d" % i, Vector4(wash_slots[i].x, wash_slots[i].z, wash_slots[i].y, wash_slots[i].w))
		RenderingServer.global_shader_parameter_set("fx_washd%d" % i, wash_dirs[i])
	_wash_hits.clear()
	_wash_hit_dirs.clear()


## The wind the engine blast makes at p (m/s along the ground), for people: they brace, turn away, shield
## their face. Strong close to where a jet hits, nothing upstream of a slanted jet, nothing once it lifts.
func blast_wind(p: Vector3) -> Vector2:
	var out := Vector2.ZERO
	for i in 4:
		var w := wash_slots[i]
		if w.z <= 0.01:
			continue
		var d := Vector2(p.x - w.x, p.z - w.y)
		var dist := d.length() + 0.001
		var R := maxf(w.w, 1.0)
		var near := 1.0 - smoothstep(0.05 * R, R, dist)
		if near <= 0.0:
			continue
		var dir := d / dist
		var wd := wash_dirs[i]
		var down := Vector2(wd.x, wd.y)
		near *= lerpf(1.0, smoothstep(-0.35, 0.6, dir.dot(down)), wd.z)
		dir = dir.lerp(down, wd.z * 0.6).normalized()
		out += dir * w.z * near * 30.0
	return out


## A ship hovering high (above ~26 m): its downwash reaches the ground only as wind. No dust is thrown, but water
## ruffles and rings (water.gdshader reads the same fx_wash globals), grass sways, floating bits drift off and
## people feel a breeze. power 0..1 (keep it soft, ~0.3 at most); call every frame while it blows.
func downwash(c: Vector3, radius: float, power: float, dir := Vector3.DOWN) -> void:
	dir = dir.normalized()
	if air <= 0.0 or power <= 0.005 or dir.y > -0.2:
		return
	var dh := Vector2(dir.x, dir.z)
	var slant := clampf(dh.length() / (dh.length() - dir.y) * 1.6, 0.0, 1.0)
	var dn := dh.normalized() if dh.length() > 0.01 else Vector2.ZERO
	_wash_hits.append(Vector4(c.x, c.z, clampf(power, 0.0, 1.0), radius))
	_wash_hit_dirs.append(Vector4(dn.x, dn.y, slant, 0.0))


## c = where the jet meets the ground, dir = the way the jet runs (default straight down). A jet that does not
## point at the ground blows nothing; a slanted one blows downstream (Grigor 2026-12-13: the engine only acts
## where it faces).
func wash(c: Vector3, radius: float, power: float, delta: float, dir := Vector3.DOWN) -> void:
	dir = dir.normalized()
	if dir.y > -0.2:
		return
	var dh := Vector2(dir.x, dir.z)
	var slant := clampf(dh.length() / (dh.length() - dir.y), 0.0, 1.0) * 1.6
	slant = clampf(slant, 0.0, 1.0)
	var dn := dh.normalized() if dh.length() > 0.01 else Vector2.ZERO
	power *= lerpf(1.0, 0.55, slant)
	if power <= 0.01:
		return
	if air > 0.0:
		_wash_hits.append(Vector4(c.x, c.z, clampf(power * 1.6, 0.0, 1.0), radius * 1.9))
		_wash_hit_dirs.append(Vector4(dn.x, dn.y, slant, 0.0))
	_wash_dn = Vector3(dn.x, 0.0, dn.y)
	_wash_slant = slant
	marks.wear_radius(c, radius * 0.8, power * delta * 0.9)
	_sweep(c, radius, power, delta)
	# the engines throb: the push comes in surges, not a steady hiss
	var throb := 0.7 + 0.3 * sin(now * 21.0 + c.x * 0.7) + 0.2 * sin(now * 57.0 + c.z)
	_wash_acc += power * delta * (180.0 if phone else 420.0) * throb
	var push := 0.55 + power
	while _wash_acc >= 1.0:
		_wash_acc -= 1.0
		var a := _rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		if _wash_slant > 0.02:
			# a slanted jet: most of the ground blast runs downstream, and what goes upstream is weak
			if _rng.randf() < _wash_slant * 0.85:
				var a0 := atan2(_wash_dn.z, _wash_dn.x) + _rng.randf_range(-0.9, 0.9)
				d = Vector3(cos(a0), 0, sin(a0))
			elif d.dot(_wash_dn) < -0.2 and _rng.randf() < _wash_slant:
				continue
		var p := c + d * radius * 0.5 * pow(_rng.randf(), 0.8)
		var gy := ground_y(p)
		p.y = gy
		if depth_at(p) > 0.0:
			p.y = water_fn.call(p)
			if _rng.randf() < 0.3:
				_spray(p, d, power)
			elif air > 0.0 and _rng.randf() < 0.45 * power:
				_mist(p, d, push)
			continue
		var s := FxSurfaces.get_s(surface_at(p))
		if s["puff"] == &"none" and blast_film != &"":
			s = FxSurfaces.get_s(blast_film)
		var col: Color = dust_col(p, s)
		var wet_ground: bool = s["puff"] == &"splat" or wet > 0.6
		if s["puff"] == &"none":
			# bare paving: only a little grit skitters out
			if _rng.randf() < 0.15:
				_grit(p, d, col.darkened(0.3), push, gy)
			continue
		if wet_ground:
			if _rng.randf() < 0.35:
				_spray(p, d, power)
			continue
		if air <= 0.0:
			# vacuum: no clouds, grains fly far in clean arcs and lie where they land
			var v := d * _rng.randf_range(10.0, 26.0) * push + Vector3(0, _rng.randf_range(0.5, 3.0), 0)
			var kind := FxParticles.JET if _rng.randf() < 0.5 else FxParticles.GRAIN
			parts.emit(now, p + Vector3(0, 0.05, 0), v, Color(col.r, col.g, col.b, 0.85), 2.0 * v.y / g + 1.2,
				_rng.randf_range(0.02, 0.05), 0.03, kind, 0.0, g, gy, 0.0)
			continue
		if veg_fn.is_valid():
			var veg: float = veg_fn.call(p)
			if veg > 0.0 and _rng.randf() < veg * 0.35:
				# bits torn off the grass, tumbling away from the pod and dropping a little way off
				var leaf := Color(0.55, 0.52, 0.3).lerp(Color(0.42, 0.5, 0.26), _rng.randf()).darkened(_rng.randf_range(0.0, 0.25))
				var lv := d * _rng.randf_range(5.0, 13.0) * push + swirl_of(d) + Vector3(0, _rng.randf_range(1.0, 3.5), 0)
				var ls := _rng.randf_range(0.03, 0.07)
				parts.emit(now, p + Vector3(0, 0.15, 0), lv, Color(leaf.r, leaf.g, leaf.b, 1.0), 2.0 * lv.y / g + 3.0,
					ls, ls * 0.6, FxParticles.CLOD, 0.9, g, gy, 0.5)
		var roll := _rng.randf()
		var tone := col.lerp(Color.WHITE, _rng.randf_range(0.0, 0.35)).darkened(_rng.randf_range(0.0, 0.18))
		var swirl := Vector3(-d.z, 0, d.x) * _rng.randf_range(-2.0, 2.0)
		if roll < 0.55:
			# dashes: fast, low, sharp, gone in a blink
			var v := d * _rng.randf_range(24.0, 46.0) * push + swirl + Vector3(0, _rng.randf_range(0.1, 1.6), 0)
			var lt := tone.lerp(Color.WHITE, 0.25)
			parts.emit(now, p + Vector3(0, _rng.randf_range(0.05, 0.5), 0), v, Color(lt.r, lt.g, lt.b, _rng.randf_range(0.6, 0.9)),
				_rng.randf_range(0.35, 0.75), _rng.randf_range(0.1, 0.3), _rng.randf_range(0.25, 0.6), FxParticles.JET,
				_rng.randf_range(2.4, 3.2), 0.6, gy, 0.2)
		elif roll < 0.87:
			# clouds: every size, rolling out hard along the ground, then hanging
			var big := pow(_rng.randf(), 1.6)
			var s0 := lerpf(0.3, 1.6, big)
			var v := d * _rng.randf_range(12.0, 26.0) * push * lerpf(1.0, 0.65, big) + swirl + Vector3(0, _rng.randf_range(0.2, 2.0), 0)
			parts.emit(now, p + Vector3(0, s0 * 0.4, 0), v, Color(tone.r, tone.g, tone.b, _rng.randf_range(0.5, 0.8)),
				_rng.randf_range(0.8, 1.8) * lerpf(1.0, 1.5, big), s0, s0 * _rng.randf_range(2.4, 4.0), FxParticles.BILLOW,
				_rng.randf_range(1.6, 2.2), -0.15, gy, 0.6)
		else:
			_grit(p, d, col.darkened(0.35), push, gy)


func swirl_of(d: Vector3) -> Vector3:
	return Vector3(-d.z, 0, d.x) * _rng.randf_range(-2.0, 2.0)


func _grit(p: Vector3, d: Vector3, col: Color, push: float, gy: float) -> void:
	var v := d * _rng.randf_range(9.0, 22.0) * push + Vector3(0, _rng.randf_range(1.0, 4.0), 0)
	parts.emit(now, p + Vector3(0, 0.05, 0), v, Color(col.r, col.g, col.b, 0.95), 2.0 * v.y / g + 0.5,
		_rng.randf_range(0.02, 0.045), 0.03, FxParticles.JET, 0.5, g, gy, 0.0)


## Water torn off the surface by a strong blast and blown out low as a white mist that rolls away and thins.
func _mist(p: Vector3, d: Vector3, push: float) -> void:
	var big := pow(_rng.randf(), 1.4)
	var s0 := lerpf(0.4, 1.8, big)
	var v := d * _rng.randf_range(10.0, 22.0) * push * lerpf(1.0, 0.6, big) + swirl_of(d) + Vector3(0, _rng.randf_range(0.2, 1.4), 0)
	var a := _rng.randf_range(0.45, 0.7)
	parts.emit(now, p + Vector3(0, s0 * 0.3, 0), v, Color(0.9, 0.94, 0.96, a), _rng.randf_range(0.9, 1.8) * lerpf(1.0, 1.4, big),
		s0, s0 * _rng.randf_range(2.2, 3.6), FxParticles.BILLOW, _rng.randf_range(1.8, 2.4), -0.1, p.y, 0.6)


## Water torn off the surface by the blast: flat fast spray streaks.
func _spray(p: Vector3, d: Vector3, power: float) -> void:
	for i in 3:
		var v := d * _rng.randf_range(8.0, 20.0) * (0.5 + power) + Vector3(0, _rng.randf_range(0.8, 3.0), 0)
		parts.emit(now, p + Vector3(0, 0.05, 0), v, Color(0.86, 0.92, 0.97, 0.8), _rng.randf_range(0.4, 0.8),
			_rng.randf_range(0.02, 0.05), 0.03, FxParticles.DROP, 1.5 if air > 0.0 else 0.0, g, p.y, 0.3)


## The ground under a jet, swept by the blast: streaks of random length laid radially around the jet's ground spot.
## They come quickly at first and slower the longer she hovers, up to a cap, so the ground gets more and more streaked
## but never becomes one clean patch. They weather like the ground they are on (long; rain takes them faster).
## On snow the blast melts a bowl instead (deep snow map) and leaves wet slush streaks.
var _blast := {}          # Vector2i cell (3 m) -> [streaks made, spawn accumulator, last sim time]
const SWEEP_CAP := 30


func _sweep(c: Vector3, radius: float, power: float, delta: float) -> void:
	if power < 0.12 or depth_at(c) > 0.0:
		return
	var key := surface_at(c)
	var s := FxSurfaces.get_s(key)
	if s["print"] <= 0.0 and blast_film != &"":
		key = blast_film
		s = FxSurfaces.get_s(key)
	if key == &"snow":
		_melt(c, radius, power, delta)
	if s["print"] <= 0.0 or key == &"mud":
		return
	var cell := Vector2i(roundi(c.x / 3.0), roundi(c.z / 3.0))
	var b: Array = _blast.get(cell, [0, 0.0, sim])
	if sim - float(b[2]) > 90.0:
		b = [0, 0.0, sim]                 # the old streaks have weathered: room for new ones
	var made: int = b[0]
	b[1] = float(b[1]) + 7.0 * exp(-float(made) / 12.0) * power * delta
	var R := clampf(radius * 0.75, 3.0, 8.0)
	var gy := ground_y(c)
	while float(b[1]) >= 1.0 and made < SWEEP_CAP:
		b[1] = float(b[1]) - 1.0
		made += 1
		var a := _rng.randf() * TAU
		if _wash_slant > 0.1:
			# a slanted jet lays its streaks downstream, where it faces (a fan that narrows as it tips)
			a = atan2(_wash_dn.z, _wash_dn.x) + _rng.randf_range(-1.0, 1.0) * lerpf(PI, 0.6, minf(1.0, _wash_slant * 1.4))
		var dir := Vector3(cos(a), 0, sin(a))
		var L := R * lerpf(0.18, 1.15, pow(_rng.randf(), 1.4))
		var r0 := R * _rng.randf_range(0.1, 0.5)
		var w := lerpf(0.2, 0.75, pow(_rng.randf(), 1.5)) * (0.6 + 0.5 * L / R)
		var p := c + _wash_dn * (R * _wash_slant * 0.6) + dir * (r0 + L * 0.5)
		p.y = gy
		var col: Color = s["col"]
		if key == &"snow":
			col = Color(0.42, 0.47, 0.55)
		marks.add(sim, FxMarks.SWEEP, p, atan2(-dir.x, -dir.z), Vector2(w * 2.0, L), col, 1.0, _rng.randf(),
			FxSurfaces.index(key), 4.0, false)
	b[0] = made
	b[2] = sim
	_blast[cell] = b
	if _blast.size() > 64:
		for k in _blast.keys():
			if sim - float(_blast[k][2]) > 90.0:
				_blast.erase(k)


## Snow under a hovering jet melts: a bowl that widens and deepens while she hovers (on the deep-snow map).
var melted := 0.0          # metres of snow melted at the deepest spot so far (tests)
var _melt_d := {}          # cell -> Vector2(depth melted, depth at the last carve)


func _melt(c: Vector3, radius: float, power: float, delta: float) -> void:
	var cell := Vector2i(roundi(c.x / 2.0), roundi(c.z / 2.0))
	var m: Vector2 = _melt_d.get(cell, Vector2.ZERO)        # x = melted depth, y = depth at the last carve
	m.x = minf(1.3, m.x + power * delta * 0.05)
	melted = maxf(melted, m.x)
	if m.x - m.y >= 0.04 or (m.y == 0.0 and m.x > 0.01):
		# carving is costly (2.5 cm pixels): only when another 4 cm has gone
		m.y = m.x
		var r := clampf(radius * 0.3, 1.2, 2.5) * (0.6 + 0.4 * minf(1.0, m.x / 0.3))
		var p := Vector2(c.x, c.z)
		deform.carve(p, p + Vector2(0.01, 0), r, r, m.x, m.x, r * 0.6)
	_melt_d[cell] = m


## Wears away every mark within radius of c (blast, flood, a dragged crate...). amount 1 = gone.
func scour(c: Vector3, radius: float, amount: float) -> void:
	marks.wear_radius(c, radius, amount)


func clear() -> void:
	for i in _trail.size():
		_trail[i] = Vector4(0, 0, -100, 0)
	marks.clear()
	_blast.clear()
	_melt_d.clear()
	melted = 0.0
	deform.clear()
	parts.clear(now)
