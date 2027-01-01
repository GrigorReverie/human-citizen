class_name V3Rain
extends Node
## Weather round 2 (12-29, Grigor "Rain and fog. Yes"): rain, a downpour with far thunder, and fog, a child of
## V3Storm (main.storm.rain_node), which picks one kind of weather at a time.
## Rain: clouds close first, then drops; the land soaks slowly (soak), puddles fill in level hollows and mirror the
## lamps, tracks wash out, the creek goes brown and comes up; it all dries over a few minutes. Seen less far, heard
## much less far. Fog: banks that lie low, thickest along the creek and in the forest, roofs and tree tops stand out
## of it; nobody sees far, everybody hears as well as ever.
## Everything is drawn by three passes on the camera from the depth picture (no art, no particles), off when dry.
## Links: rain=0|1 (rain / downpour), fog=1, raint= seconds already run.

signal thunder(dist_m: float)

const KINDS := {
	"rain": {"name": "Rain", "hard": 0.55, "in": 35.0, "hold": 150.0, "out": 30.0, "over": 0.75, "see": 0.8, "ears": 0.6},
	"pour": {"name": "Downpour", "hard": 1.0, "in": 28.0, "hold": 120.0, "out": 35.0, "over": 1.0, "see": 0.6, "ears": 0.35},
	"fog": {"name": "Fog", "hard": 0.0, "in": 45.0, "hold": 210.0, "out": 55.0, "over": 0.85, "see": 0.36, "ears": 1.0},
	# the snow land's own (12-31): V3Storm.pick gives them only there, and rain that he flies into it with turns to snow
	"snow": {"name": "Snowfall", "hard": 0.6, "in": 30.0, "hold": 200.0, "out": 40.0, "over": 0.6, "see": 0.85, "ears": 0.75},
	"blizzard": {"name": "Blizzard", "hard": 1.0, "in": 40.0, "hold": 130.0, "out": 40.0, "over": 0.95, "see": 0.4, "ears": 0.4}}
const SOAK := 45.0                  # s of full rain until the land is soaked
const DRY := 260.0                  # s until it is dry again
const CREEK := 0.25                 # m the creek comes up at most

var main: Node3D
var on := false
var kind := "rain"
var t := 0.0
var amt := 0.0                      # drops falling (rain kinds) or how thick the fog is, 0..1
var over := 0.0                     # clouds closed, 0..1 (comes before the drops, leaves after them)
var soak := 0.0                     # how wet the land is, 0..1
var creek := 0.0                    # 0..1 of CREEK
var flash := 0.0
var _hold := 150.0
var _clock := 0.0
var _said := {}
var _bolt := 9.0
var _flash_t := -1.0
var _tint: MeshInstance3D
var _fall: MeshInstance3D
var _hull: MeshInstance3D           # the rain on a ship in the air
var _fog: MeshInstance3D
var _snow: MeshInstance3D
var snow_k := 0.0                   # how much of the snow land he is in (snow falls only there)
var _mine := false                  # the captain's weather move was set here
var _rng := RandomNumberGenerator.new()


func setup(m: Node3D) -> void:
	main = m
	name = "Rain"
	_rng.randomize()
	var o: Dictionary = main.opts
	var skip_s := float(o.get("raint", "0"))
	if o.has("snowfall"):                    # link snowfall=0|1 (snowfall / blizzard)
		start("blizzard" if o["snowfall"] == "1" else "snow")
		skip(skip_s)
	elif o.has("rain"):
		start("pour" if o["rain"] == "1" else "rain")
		skip(skip_s)
	elif o.has("fog"):
		start("fog")
		skip(skip_s)


func start(k: String) -> void:
	kind = k
	on = true
	t = 0.0
	_hold = float(KINDS[k]["hold"]) * _rng.randf_range(0.85, 1.2)
	_said.clear()
	_bolt = _rng.randf_range(4.0, 9.0)
	_make()


func skip(s: float) -> void:
	while s > 0.0:
		_said["warn"] = true
		_step(minf(s, 1.0))
		s -= 1.0
	_draw()


func stop() -> void:
	if on:
		var L: Dictionary = KINDS[kind]
		if t < float(L["in"]) + _hold:
			# leave from as thick as it is now
			var back: float = float(L["out"]) * (1.0 - amt / maxf(peak(), 0.01))
			t = float(L["in"]) + _hold + back


func peak() -> float:
	return 1.0 if kind == "fog" else float(KINDS[kind]["hard"])


func wetting() -> bool:
	return on and kind in ["rain", "pour"]


func snowing() -> bool:
	return on and kind in ["snow", "blizzard"]


## how hard it snows, 0..1
func snow() -> float:
	return amt * snow_k if snowing() else 0.0


func snow_on(p: Vector3) -> float:
	var r := snow()
	return 0.0 if r <= 0.0 or roofed(p) else r


# ------------------------------------------------------------------ what the rest of the game asks (through main.storm)
func rain() -> float:
	return amt if wetting() else 0.0


func fog() -> float:
	return amt if on and kind == "fog" else 0.0


## a roof over this spot: a room, the ship's hold, the cave
func roofed(p: Vector3) -> bool:
	if main.in_ship(p) != "":
		return true
	if main.scatter.in_cave(p.x, p.z):
		return true
	for b in main.scatter.inside:
		if b.has("cave"):
			continue                     # (open desert lies over it)
		if (b["rect"] as Rect2).has_point(Vector2(p.x, p.z)):
			return true
	return false


## how hard it rains on somebody standing here, 0..1 (the forest's crowns keep some of it off)
func wet_at(p: Vector3) -> float:
	var r := rain()
	if r <= 0.0 or roofed(p):
		return 0.0
	return r * (1.0 - 0.45 * float(main.ground.kinds_at(p.x, p.z).r))


## the fog at a spot, 0..1: thickest by the creek, in the forest and in the low west, thin up the valley's sides
func fog_at(x: float, z: float) -> float:
	var a := fog()
	if a <= 0.0:
		return 0.0
	var k: Color = main.ground.kinds_at(x, z)
	var near := 1.0 - smoothstep(20.0, 90.0, absf(z - ValleyMap.creek_z(x)))
	var up := smoothstep(14.0, 34.0, main.ground.height_at(x, z) - 0.018 * maxf(x, 0.0))
	return a * clampf(0.78 + 0.22 * maxf(near, k.r), 0.0, 1.0) * (1.0 - up)


func sight_k(p: Vector3) -> float:
	if not on:
		return 1.0
	if kind == "fog":
		return 1.0 - (1.0 - float(KINDS["fog"]["see"])) * fog_at(p.x, p.z)
	return 1.0 - (1.0 - float(KINDS[kind]["see"])) * amt / peak() * (snow_k if snowing() else 1.0)


func ears_k() -> float:
	return 1.0 - (1.0 - float(KINDS[kind]["ears"])) * amt / peak() if wetting() or snowing() else 1.0


## how much the clouds take from the sun, 0..1
func shade() -> float:
	return over * (0.7 if kind == "fog" else 0.55 * snow_k if snowing() else 0.78)


func gloom() -> float:
	return over * {"rain": 0.4, "pour": 0.7, "fog": 0.35, "snow": 0.25, "blizzard": 0.6}[kind]


func wind() -> float:
	return over * {"rain": 0.35, "pour": 0.6, "fog": 0.0, "snow": 0.15, "blizzard": 0.95}[kind] + 0.3 * squall()


## the hard gusts of a downpour, 0..1: a few seconds of driving rain about every quarter minute (V3Storm.brace)
func squall() -> float:
	if not on or kind != "pour" or over < 0.5:
		return 0.0
	return smoothstep(0.35, 0.8, sin(_clock * 0.42) + 0.35 * sin(_clock * 0.17 + 1.0)) * rain()


# ------------------------------------------------------------------ running
func _step(dt: float) -> void:
	t += dt
	_clock += dt
	var L: Dictionary = KINDS[kind]
	var a: float = float(L["in"])
	var e := a + _hold
	var o: float = float(L["out"])
	if on:
		if kind == "fog":
			amt = smoothstep(0.0, a, t) * (1.0 - smoothstep(e, e + o, t))
			over = float(L["over"]) * amt
		else:
			amt = float(L["hard"]) * smoothstep(a * 0.35, a, t) * (1.0 - smoothstep(e, e + o, t))
			over = float(L["over"]) * smoothstep(0.0, a * 0.6, t) * (1.0 - smoothstep(e + o * 0.5, e + o + 20.0, t))
		if t > e + o + 20.0:
			on = false
			amt = 0.0
			over = 0.0
	var r := rain()
	if r > 0.02:
		soak = minf(1.0, soak + dt / SOAK * r)
	else:
		soak = maxf(0.0, soak - dt / DRY * (1.0 - 0.5 * over))
	creek = move_toward(creek, soak * soak, dt / (70.0 if r > 0.02 else 200.0))


## the snow land has snow, the others rain: what he flies through changes with the land under him
func _by_land(delta: float) -> void:
	var f: Vector3 = main.storm.focus()
	var pl = main.ground.planet
	var k: float = pl.snow_at(f.x, f.z) if pl != null else 0.0
	snow_k = move_toward(snow_k, k, maxf(delta, 0.0) / 6.0) if _seen_land else k
	_seen_land = true
	if wetting() and k > 0.6:
		kind = "blizzard" if kind == "pour" else "snow"
		_make()
	elif snowing() and k < 0.05 and snow_k <= 0.0:
		stop()
	main.trail.snowing = snow()

var _seen_land := false


func tick(delta: float) -> void:
	if not on and soak <= 0.0 and creek <= 0.0:
		if _tint != null and _tint.visible:
			_tint.visible = false
			_fall.visible = false
		if _fog != null and _fog.visible:
			_fog.visible = false
		if _snow != null and _snow.visible:
			_snow.visible = false
			main.trail.snowing = 0.0
		return
	var was := on
	_by_land(delta)
	_step(delta)
	_lightning(delta)
	var r := rain()
	if main.trail != null and r > 0.05:
		main.trail.now += delta * 1.4 * r          # tracks wash out about twice as fast
	if main.cs != null:                            # collar up, head down (only ever clears what it set itself)
		var want: bool = r > 0.3 and main.captain.visible and not roofed(main.captain.global_position)
		_mine = _mine and main.cs.weather == &"rain"
		if want and main.cs.weather == &"":
			main.cs.weather = &"rain"
			_mine = true
		elif _mine and not want:
			main.cs.weather = &""
			_mine = false
	if on:
		_talk()
	elif was:
		main.storm.passed(kind)
	_draw()


## far lightning in a downpour: a soft glow of the whole sky, thunder some seconds later; never close, never in series
func _lightning(delta: float) -> void:
	if _flash_t >= 0.0:
		_flash_t += delta
		flash = exp(-_flash_t * 5.0) * smoothstep(0.0, 0.06, _flash_t)
		if _flash_t > 1.2:
			_flash_t = -1.0
			flash = 0.0
	if not on or kind != "pour" or amt < 0.6:
		return
	_bolt -= delta
	if _bolt <= 0.0:
		_bolt = _rng.randf_range(16.0, 34.0)
		_flash_t = 0.0
		thunder.emit(_rng.randf_range(1200.0, 3500.0))


func _talk() -> void:
	if main.hud == null:
		return
	var L: Dictionary = KINDS[kind]
	if t > 1.0 and not _said.has("warn"):
		_said["warn"] = true
		main.storm._ines({"rain": "Rain coming over the ridge, Captain. It'll be on us in a minute.",
			"pour": "Heavy rain on the way, Captain, and thunder behind it. The creek will come up.",
			"fog": "Fog rising off the creek, Captain. Nobody will see far in it, them or us.",
			"snow": "Snow coming in, Captain. It will cover your tracks.",
			"blizzard": "Blizzard on the way, Captain. Get to the ship or under a roof before it hits."}[kind])
	if t > float(L["in"]) + _hold + float(L["out"]) * 0.6 and not _said.has("over"):
		_said["over"] = true
		main.storm._ines({"rain": "Rain's moving off, Captain.", "pour": "Worst of it's past, Captain. Mind the creek for a while.",
			"fog": "Fog's lifting, Captain.", "snow": "Snow's easing off, Captain.", "blizzard": "It's blowing itself out, Captain. Dig yourself free."}[kind])
	if not main.captain.visible or main.in_cave_dark:
		return
	if snowing() and amt > 0.5 and snow_k > 0.5 and t > float(L["in"]) + 15.0 and not _said.has("mid"):
		_said["mid"] = true
		main.storm._think("I can't feel my face." if kind == "blizzard" and not roofed(main.captain.global_position) else "Quiet. Snow eats every sound.")
	if wetting() and amt > 0.4 and t > float(L["in"]) + 20.0 and not _said.has("mid"):
		_said["mid"] = true
		main.storm._think("At least it covers the sound of boots." if not roofed(main.captain.global_position) else "Good roof, this.")
	if kind == "fog" and amt > 0.8 and not _said.has("mid"):
		_said["mid"] = true
		main.storm._think("Can't see them. They can't see me.")


# ------------------------------------------------------------------ drawing
func _quad(nm: String, path: String, prio: int) -> MeshInstance3D:
	var g: PixelGround = main.ground
	var n := MeshInstance3D.new()
	n.name = nm
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	n.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load(path)
	m.render_priority = prio
	m.set_shader_parameter("noise_tex", V3Storm.NOISE)
	for k in ["hmap", "kmap"]:
		m.set_shader_parameter(k, g.mat.get_shader_parameter(k))
	m.set_shader_parameter("wide_on", 1.0 if g.wide_on else 0.0)
	m.set_shader_parameter("east", Vector2(1.0e6, 1.1e6))       # rain and fog reach the forest too
	n.material_override = m
	n.extra_cull_margin = 16384.0
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visible = false
	main.rig.camera.add_child(n)
	n.position = Vector3(0, 0, -2)
	return n


func _make() -> void:
	if kind == "fog":
		if _fog == null:
			_fog = _quad("Fog", "res://pixel/fx/fog.gdshader", 110)
	elif kind in ["snow", "blizzard"]:
		if _snow == null:
			_snow = _quad("SnowFall", "res://pixel/fx/snow_fall.gdshader", 109)
	elif _tint == null:
		_tint = _quad("RainTint", "res://pixel/fx/rain_tint.gdshader", 108)
		_fall = _quad("RainFall", "res://pixel/fx/rain_fall.gdshader", 109)
		_hull = _quad("RainShip", "res://pixel/fx/rain_ship.gdshader", 109)


## the lamps, for their mirror in the puddles (valley_main hands them over with everybody else's)
func lamps(gp: Array, gc: Array, n: int) -> void:
	if _fall != null and _fall.visible:
		var m: ShaderMaterial = _fall.material_override
		m.set_shader_parameter("glow_p", gp)
		m.set_shader_parameter("glow_c", gc)
		m.set_shader_parameter("glow_n", n)


## the ship while she flies: her belly's middle and how far round it she reaches (w 0 = she stands, or is not here)
func _ship_up() -> Vector4:
	if main.ship == null or not main.ship.is_visible_in_tree():
		return Vector4.ZERO
	var p: Vector3 = main.ship.global_position
	return Vector4(p.x, p.y, p.z, main.sk.shadow_r * 1.6 + 12.0)


func _draw() -> void:
	var c: Vector3 = main.captain.global_position
	var f: Vector3 = main.storm.focus()
	var view: float = main.rig.camera.size
	var sun: float = 1.0 - 0.80 * float(main.night)
	var day := Vector3(sun, sun, lerpf(sun, 1.0, 0.10 * float(main.night)))
	if _tint != null:
		var wet: bool = wetting() or soak > 0.0 or creek > 0.0
		_tint.visible = wet
		_fall.visible = wet
		var up := _ship_up()
		_hull.visible = wet and up.w > 0.0
		if wet:
			for n in [_tint, _fall, _hull]:
				var m: ShaderMaterial = n.material_override
				main.storm.phone_view(m)
				m.set_shader_parameter("ship_up", up)
				m.set_shader_parameter("st", _clock)
				m.set_shader_parameter("rain", rain())
				m.set_shader_parameter("squall", squall())
				m.set_shader_parameter("soak", soak)
				m.set_shader_parameter("creek_up", creek * CREEK)
				m.set_shader_parameter("over", over if kind != "fog" else 0.0)
				m.set_shader_parameter("flash", flash)
				m.set_shader_parameter("view_m", view)
				m.set_shader_parameter("day_k", day)
	if _snow != null:
		_snow.visible = snow() > 0.004
		if _snow.visible:
			var m3: ShaderMaterial = _snow.material_override
			main.storm.phone_view(m3)
			m3.set_shader_parameter("st", fmod(_clock, 1000.0))
			m3.set_shader_parameter("amt", snow())
			m3.set_shader_parameter("storm_k", snow() if kind == "blizzard" else 0.0)
			m3.set_shader_parameter("him", (c + Vector3(0, 1.0, 0)) if main.captain.visible else f)
			m3.set_shader_parameter("see", 11.0 * (sqrt(clampf(view / 50.0, 0.3, 1.0)) if main.captain.visible else clampf(view / 50.0, 1.0, 5.0)))
			m3.set_shader_parameter("view_m", view)
			m3.set_shader_parameter("day_k", day)
	if _fog != null:
		_fog.visible = fog() > 0.0
		if _fog.visible:
			var on_foot: bool = main.captain.visible
			var see := 15.0
			if on_foot:
				see *= sqrt(clampf(view / 50.0, 0.3, 1.0))
			else:
				see *= clampf(view / 50.0, 1.0, 5.0)
			var m2: ShaderMaterial = _fog.material_override
			main.storm.phone_view(m2)
			m2.set_shader_parameter("st", _clock)
			m2.set_shader_parameter("amt", fog())
			m2.set_shader_parameter("him", (c + Vector3(0, 1.1, 0)) if on_foot else f + Vector3(0, 1.5, 0))
			m2.set_shader_parameter("see", see)
			m2.set_shader_parameter("view_m", view)
			m2.set_shader_parameter("day_k", day.lerp(Vector3(0.36, 0.42, 0.54), 0.6 * float(main.night)))      # the moon gets into it
