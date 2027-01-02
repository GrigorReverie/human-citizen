class_name V3Storm
extends Node
## Weather round 1 (12-28, Grigor "Put it into the game"): the sandstorm. It builds, peaks and clears on its own:
## Ines calls it about half a minute ahead, the wall comes down the valley from the northwest (world -z), heavy for
## a couple of minutes, then it thins out. Now and then (rare) it is a blackout.
## What it does: everybody's sight shrinks (V3Combat.range_k), Halden's people go indoors (townsfolk.gd), the ship is
## pushed about low down, lamps come on, sand buries tracks faster, wind is loud (pixel_sound.gd), he leans into it.
## No storm reaches the forest end, the cave or the room he stands in. While there is no storm nothing is drawn.
## Links: wx=0 never; storm=0|1|2 start one now (light / heavy / blackout), stormt= seconds already run.

const SPEED := 7.4                  # m/s the wall travels
const AHEAD := 460.0                # m upwind of him it starts: about a minute in which the wind and the haze build up
                                    # (Grigor 12-30: "The storm just started right away")
const AHEAD_LINK := 240.0           # ... for links and tests with storm= (stormt counts from here)
const AHEAD_ASK := 280.0            # ... asked for on the YOU page
const LEVEL := [
	{"name": "Light", "ext": 0.55, "cut": 0.45, "see": 20.0, "top": 26.0, "hold": 100.0, "wind": 0.7},
	{"name": "Heavy", "ext": 1.0, "cut": 0.75, "see": 12.5, "top": 38.0, "hold": 150.0, "wind": 1.0},
	{"name": "Blackout", "ext": 1.7, "cut": 0.89, "see": 7.5, "top": 46.0, "hold": 100.0, "wind": 1.1}]
const CLEAR_S := 25.0               # it thins out over this long
const FIRST := Vector2(300, 480)    # s of play before the first one
const GAP := Vector2(720, 1200)     # s between them
const BLACKOUT := 0.15              # how often it is a blackout (never the first)
const EAST := Vector2(1230, 1420)   # it dies out between these x (the forest begins)
const NOISE := preload("res://pixel/fx/storm_noise.png")

var main: Node3D
var rain_node: V3Rain               # rain, downpour, fog (v3_rain.gd): one weather at a time, picked in _next
var on := false
var level := 1
var t := 0.0                        # s since it was called
var front := -9999.0                # world z the wall has reached
var amt := 0.0                      # 1 blowing, fades as it clears
var wind := 0.0                     # 0..1
var laid := 0.0                     # fresh sand lying about afterwards
var auto := true
var next_in := 400.0
var count := 0
var _f0 := 0.0
var _arrive := 60.0                  # s from the call until the wall reaches him
var pre := 0.0                      # 0..1 the air browning before the wall is there
var _hold := 150.0
var _end := INF                     # t when it starts to clear
var _clock := 0.0
var _tint: MeshInstance3D
var _dust: MeshInstance3D
var _said := {}
var _sand := Vector4(1, 0, 0, 0)     # how much of the sand's country lies round him, and how it changes along x and z
var _sand_now := Vector4.ZERO
var _sand_at := Vector2.ZERO
var _sand_t := 0.0
var _grit := 0.0
var _lee := 0.0
var _lee_t := 0.0
var _rng := RandomNumberGenerator.new()


func setup(m: Node3D) -> void:
	main = m
	name = "Storm"
	_rng.randomize()
	var o: Dictionary = main.opts
	# scripted test runs keep clear skies unless they ask for a storm
	auto = o.get("wx", "0" if get_tree().get_script() != null else "1") != "0"
	next_in = _rng.randf_range(FIRST.x, FIRST.y)
	rain_node = V3Rain.new()
	add_child(rain_node)
	rain_node.setup(main)
	CaptainSprite.storm = self
	rain_node.thunder.connect(func(d): thunder.emit(d))
	if o.has("storm"):
		start(int(o["storm"]), AHEAD_LINK)
		skip(float(o.get("stormt", "0")))


# ------------------------------------------------------------------ which weather comes next
signal thunder(dist_m: float)


## anything going on at all (the YOU page, the scheduler)
func busy() -> bool:
	return on or rain_node.on


func now_name() -> String:
	return String(LEVEL[level]["name"]) + " sandstorm" if on else String(V3Rain.KINDS[rain_node.kind]["name"]) if rain_node.on else "Clear"


## sand needs dry ground at the dry end; the forest gets the wet kinds; fog likes the hours round dawn, and evenings after rain
func pick() -> String:
	if _in_snow():
		return "blizzard" if _rng.randf() < 0.28 and _last != "blizzard" else "snow" if _rng.randf() < 0.85 else "fog"
	var dry: bool = _sand_land() and rain_node.soak < 0.05
	var early: bool = main.hour > 3.0 and main.hour < 9.0
	var w := {"sand": 0.45 if dry else 0.0, "rain": 0.28, "pour": 0.12, "fog": 0.6 if early else 0.35 if rain_node.soak > 0.05 else 0.1}
	if count > 0 and _last != "" and w.has(_last):
		w[_last] *= 0.35                       # not the same again and again
	var sum := 0.0
	for k in w:
		sum += w[k]
	var x := _rng.randf() * sum
	for k in w:
		x -= w[k]
		if x <= 0.0:
			return k
	return "rain"


## in the snow land: no sand blows there
func _in_snow() -> bool:
	var f := focus()
	return main.ground.planet != null and main.ground.planet.snow_at(f.x, f.z) > 0.4


## the one that comes next, settled once anybody asks (the weather scan), so what it says is what comes
var due := ""
func next_kind() -> String:
	if due == "" or (due in ["snow", "blizzard"]) != _in_snow() and due != "fog" or due == "sand" and not _sand_land():
		due = pick()
	return due


func begin(k: String) -> void:
	due = ""
	_last = k
	if k == "sand":
		start(2 if count > 0 and _rng.randf() < BLACKOUT else 1)
	else:
		count += 1
		rain_node.start(k)


## the YOU page: whatever blows now ends (its puddles stay), the asked one begins, nearer than a real one
func ask(k: String) -> void:
	var sand := k.is_valid_int()
	if k == "off" or not sand:
		stop()
	if k == "off" or sand:
		rain_node.stop()
	if k == "off":
		return
	if sand:
		start(int(k), AHEAD_ASK)
	else:
		_last = k
		rain_node.start(k)


func passed(_k: String) -> void:
	next_in = _rng.randf_range(GAP.x, GAP.y)


var _last := ""


## the wet kinds, for everybody who asks (bodies, sound, ears): see v3_rain.gd
func rain() -> float:
	return rain_node.rain()


func snow_at(p: Vector3) -> float:
	return rain_node.snow_on(p)


func fog() -> float:
	return rain_node.fog()


func wet_at(p: Vector3) -> float:
	return rain_node.wet_at(p)


func wet_ground() -> float:
	return rain_node.soak


func creek_up() -> float:
	return rain_node.creek * V3Rain.CREEK


## how much colder the weather makes the air, 0..1
func chill() -> float:
	return maxf(maxf(0.5 * rain(), 0.2 * fog()), (0.6 if rain_node.kind == "blizzard" else 0.1) * rain_node.snow())


## how far a noise carries, x1 in still air
func ears_k() -> float:
	return rain_node.ears_k() * (1.0 - 0.5 * here())


## what the weather takes from the sun, 0..1
func shade() -> float:
	return maxf(0.6 * gloom_dust(), rain_node.shade())


## lamps have to shine through it
func hazy() -> bool:
	return on or rain_node.on


# ------------------------------------------------------------------ what the rest of the game asks
## how thick the dust is at a point of the ground, 0..1
func dust_at(x: float, z: float) -> float:
	if not on:
		return 0.0
	var k := amt * smoothstep(-3.0, 12.0, front - z)
	return k * sandy(x, z) if k > 0.0 else 0.0


## how much of the sand's own country a place is, 0..1: out on the planet the bare dry lands (sand_k in
## storm_common.gdshaderinc carries it to the picture), on the first map everything up to its forest
func sandy(x: float, z: float) -> float:
	var g = main.ground
	var w: float = g.planet_w(x, z)
	var old := 1.0 - smoothstep(EAST.x, EAST.y, x) if w < 1.0 else 0.0
	if w <= 0.0:
		return old
	var f: Vector4 = g.planet.feel(x, z)
	return lerpf(old, (1.0 - smoothstep(0.13, 0.29, f.x + f.y + f.z)) * (1.0 - smoothstep(0.05, 0.4, g.planet.snow_at(x, z))), w)


## is he in it, well inside
func _sand_land() -> bool:
	var p := focus()
	return sandy(p.x, p.z) > 0.5 if main.ground.planet_w(p.x, p.z) > 0.5 else p.x < EAST.x - 80.0


## the game's x, z were moved by d (Planet's jumps)
func shift(d: Vector2) -> void:
	front += d.y
	_f0 += d.y
	_sand_at += d


## where the picture's middle is: him, the rover he drives, the ship he flies
func focus() -> Vector3:
	if main.aloft.on:
		return main.where()
	var tg: Node3D = main.rig.target if main.rig.target != null else main.captain
	return tg.global_position


func here() -> float:
	var p := focus()
	return dust_at(p.x, p.z)


## out of it: in a room or the cave
func inside() -> bool:
	return main.in_cave_dark or (main.walk_in != null and not main.walk_in.current().is_empty() and main.walk_in.fade > 0.5)


## everybody's sight is multiplied by this (raiders, scouts and his own crew alike)
func sight_k() -> float:
	var c: Vector3 = main.captain.global_position
	if not on:
		return rain_node.sight_k(c)
	return 1.0 - float(LEVEL[level]["cut"]) * dust_at(c.x, c.z)


## Halden's people stay indoors from a little before the wall arrives until it has thinned out
func indoors_now(z: float) -> bool:
	return (on and amt > 0.35 and front - z > -110.0) or (rain_node.kind == "pour" and rain_node.on and rain_node.over > 0.55)


## extra darkness for lamps and lit windows, 0..1
func gloom() -> float:
	return maxf(gloom_dust(), rain_node.gloom())


func gloom_dust() -> float:
	return here() * [0.35, 0.75, 1.0][level]


## wind as heard and felt where he is, 0..1
func wind_here() -> float:
	if not on:
		return rain_node.wind()
	return clampf(wind * (0.3 + 0.7 * here()) * float(LEVEL[level]["wind"]), 0.0, 1.0)


# ------------------------------------------------------------------ start and stop
func start(lv: int, dist := AHEAD) -> void:
	level = clampi(lv, 0, 2)
	on = true
	t = 0.0
	amt = 1.0
	wind = 0.0
	_said.clear()
	_grit = 0.0
	_f0 = focus().z - dist
	front = _f0
	_arrive = dist / SPEED
	pre = 0.0
	_hold = float(LEVEL[level]["hold"])
	_end = dist / SPEED + _hold
	count += 1
	_make()


## run it forward at once (tests, stills, links)
func skip(s: float) -> void:
	t += s
	_clock += s
	for k in ["wind", "warn", "near"]:
		if s > 5.0:
			_said[k] = true
	_state(0.0)


func stop() -> void:
	if on:
		_end = minf(_end, t)


func _over() -> void:
	on = false
	amt = 0.0
	wind = 0.0
	next_in = _rng.randf_range(GAP.x, GAP.y)


func _state(dt: float) -> void:
	front = _f0 + t * SPEED
	# he may ride away from the wall for a while; the storm still blows itself out
	amt = 1.0 - smoothstep(_end, _end + CLEAR_S, t)
	# it builds: first loose sand creeping in gusts, then steady, the air browning, and only then the wall
	var lull := 0.72 + 0.28 * sin(t * 0.55) * sin(t * 0.23 + 1.0)
	var near := smoothstep(_arrive * 0.55, _arrive, t)
	pre = smoothstep(_arrive * 0.2, _arrive * 0.95, t) * amt
	wind = (0.45 * smoothstep(_arrive * 0.08, _arrive * 0.6, t) + 0.55 * smoothstep(_arrive * 0.5, _arrive * 0.97, t)) * lerpf(lull, 1.0, near) * (1.0 - smoothstep(_end + 4.0, _end + CLEAR_S + 5.0, t))


func _process(delta: float) -> void:
	if main == null or main.rig == null:
		return
	delta = minf(delta, 0.1)
	rain_node.tick(delta)
	_blown_t -= delta
	if _blown_t <= 0.0:
		_blown_t = 0.5
		_blown.clear()
		CaptainSprite.storm_near = CaptainSprite.storm_near or on or rain_node.on and rain_node.kind == "pour"
	if not on:
		if laid > 0.0:
			laid = maxf(0.0, laid - delta / 90.0)
			_draw()
		elif _dust != null and _dust.visible:
			_dust.visible = false
			_tint.visible = false
		if auto and not rain_node.on:
			next_in -= delta
			if next_in <= 0.0:
				if _may():
					begin(next_kind())
				else:
					next_in = 20.0
		return
	t += delta
	_clock += delta
	if t < _end and _in_snow() or t < _end and main.ground.planet_w(focus().x, focus().z) > 0.5 and not _sand_land():
		stop()                                 # (he flew out of the sand's country)
	_state(delta)
	var d := here()
	if d > 0.6:
		laid = minf(1.0, laid + delta / 40.0)
	var sheltered := inside()
	if main.trail != null:
		main.trail.now += delta * 1.4 * d          # tracks fill in about twice as fast
	_talk(delta, d, sheltered)
	if t > _end + CLEAR_S + 5.0:
		_over()
	_draw()


## no weather starts while he is in the cave or taking a photo (what may come where: pick)
func _may() -> bool:
	return not main.in_cave_dark and main.captain.is_inside_tree()


# ------------------------------------------------------------------ what people say (no icons: the pilot warns, he thinks)
func _talk(delta: float, d: float, sheltered: bool) -> void:
	var hud = main.hud
	if hud == null:
		return
	var from: String = {"N": "north", "NE": "northeast", "E": "east", "SE": "southeast", "S": "south", "SW": "southwest", "W": "west", "NW": "northwest"}[ValleyMap.dir_word(Vector2(0, -1))]
	if t > 3.0 and _arrive - t > 40.0 and not _said.has("wind"):
		_said["wind"] = true
		_ines("Wind's getting up, Captain. The %s is going brown." % from)
	if _arrive - t < 32.0 and t > 1.0 and not _said.has("warn"):
		_said["warn"] = true
		_ines(["Dust coming in from the %s, Captain. Half a minute." % from,
			"Sandstorm from the %s, Captain. Half a minute, get to a wall." % from,
			"That's a black one, %s of us. Half a minute. Get inside, Captain." % from][level])
	if not _said.has("over") and t > _end + 12.0:
		_said["over"] = true
		_ines("It's blowing itself out, Captain.")
	if not main.captain.visible:
		return
	if d > 0.6 and not sheltered:
		_lee_t -= delta
		if _lee_t <= 0.0:
			_lee_t = 0.4
			_lee = lee_at(main.captain.global_position)
	else:
		_lee = 0.0
	_grit = maxf(0.0, _grit + (delta if d > 0.6 and not sheltered and _lee < 0.5 else -delta * 2.0))
	if _grit > 14.0 and not _said.has("grit"):
		_said["grit"] = true
		_think("Sand everywhere. A wall would help.")
	if _said.has("grit") and _lee > 0.8 and not _said.has("lee"):
		_said["lee"] = true
		_think("Better. The wall takes the wind.")
	if sheltered and d > 0.5 and not _said.has("in") and not main.in_cave_dark:
		_said["in"] = true
		_think("Let it blow over.")


func _ines(line: String) -> void:
	if main.in_air():
		main.ines_says(line, 5.0)
	else:
		main.hud.toast("Ines: " + line, 5.0)


func _think(line: String) -> void:
	main.hud.say(main.captain, "", line, 3.5, "thought")


## something solid just upwind of him (walls, the ship, big rocks): 0..1
func lee_at(p: Vector3) -> float:
	if not main.has_method("_solid"):
		return 0.0
	for i in 4:
		var q := p + Vector3(0, 0, -1.5 - 1.6 * i)
		if main._solid(q):
			return 1.0 - 0.15 * i
	return 0.0


# ------------------------------------------------------------------ what the wind does to a body
## Grigor 12-29: "whatever happens to my character should be able to happen to other NPCs as well". ONE rule for the
## captain, the squad, townsfolk, raiders, Kesh and anyone added later: CaptainSprite.drive() asks brace() for whoever
## it draws, and everybody's pace on the ground (V3Surface.pace) is multiplied by pace() here. They lean into the dust
## with an arm over the face and stand with their back to it; behind a wall, under a roof or in the ship they stand
## easy. The gusts of a downpour (V3Rain.squall) do the same, a little.
const DRAG := [0.10, 0.26, 0.38]        # share of their speed the light, heavy and blackout kind take
const DRAG_RAIN := 0.14
var _blown := {}                         # metre of ground -> how hard it blows there (kept half a second)
var _blown_t := 0.0
var _braced := {}                        # CaptainSprite instance id -> [seconds to the next look, what was set]


## how hard the wind takes somebody standing at p, 0..1: 0 in a room, the ship, the cave or close behind a wall
func blown(p: Vector3) -> float:
	var sq: float = rain_node.squall()
	if not on and sq <= 0.0:
		return 0.0
	var k: float = dust_at(p.x, p.z) if on else sq
	if k <= 0.02:
		return 0.0
	var key := Vector2i(floori(p.x), floori(p.z))
	if not _blown.has(key):
		_blown[key] = 0.0 if rain_node.roofed(p) else 1.0 - smoothstep(0.65, 0.95, lee_at(p))
	return k * float(_blown[key])


## the share of their speed it leaves them
func pace(p: Vector3) -> float:
	var b := blown(p)
	return 1.0 if b <= 0.0 else 1.0 - b * (float(DRAG[level]) if on else DRAG_RAIN)


## one person, from CaptainSprite.drive: looked at three times a second; only ever clears what was set here
func brace(cs: CaptainSprite, delta: float) -> void:
	var id := cs.get_instance_id()
	if hazy() or main.in_cave_dark:
		_stand[id] = [cs, Time.get_ticks_msec()]
	if not _braced.has(id):
		if not on and rain_node.squall() <= 0.0:
			return
		_braced[id] = [randf() * 0.3, &""]
		cs.tree_exiting.connect(func(): _braced.erase(id), CONNECT_ONE_SHOT)
	var b: Array = _braced[id]
	b[0] = float(b[0]) - delta
	if float(b[0]) > 0.0:
		return
	b[0] = 0.33
	var mine: bool = b[1] != &"" and cs.weather == b[1]
	var k := 0.0 if cs.indoor or cs.cave_move != "" else blown(cs.global_position)
	var want := &""
	if k > (0.3 if mine else 0.45):
		want = &"dust" if on else &"wind"
	if want != &"":
		cs.weather = want
	elif mine:
		cs.weather = &""
	b[1] = want


# ------------------------------------------------------------------ flying low in it
## the push on the ship this frame (m/s), and how much she rocks (rad)
func gust(p: Vector2, alt: float, delta: float) -> Vector2:
	var k := dust_at(p.x, p.y) * (1.0 - smoothstep(float(LEVEL[level]["top"]) * 0.8, float(LEVEL[level]["top"]) * 1.5, alt)) if on else 0.0
	if k <= 0.01:
		return Vector2.ZERO
	k *= float(LEVEL[level]["wind"])
	var a := _clock
	return Vector2(sin(a * 1.7) * 1.1 + sin(a * 3.1 + 1.0) * 0.8, 0.9 * sin(a * 0.9 + 0.5) + sin(a * 2.3) * 0.9) * k * delta * 2.4


func rock(p: Vector2, alt: float) -> float:
	if not on:
		return 0.0
	var k := dust_at(p.x, p.y) * (1.0 - smoothstep(30.0, 60.0, alt)) * float(LEVEL[level]["wind"])
	return (sin(_clock * 2.1) * 0.6 + sin(_clock * 3.7 + 0.8) * 0.4) * 0.035 * k


# ------------------------------------------------------------------ what the passes need to know on the phone
const FOLK_N := 14                       # as in pixel/fx/scene_point.gdshaderinc
var _stand := {}                         # CaptainSprite instance id -> [him, when he was last drawn (ms)]
var _folk := []                          # the nearest ones' feet and height, for scene_point (worked out once a frame)
var _folk_f := -1


## no pass reads the depth picture (see scene_point.gdshaderinc): every full-screen pass gets who stands where
func phone_view(m: ShaderMaterial) -> void:
	if _folk_f != Engine.get_process_frames():
		_folk_f = Engine.get_process_frames()
		var at := focus()
		var now := Time.get_ticks_msec()
		var near := []
		for id in _stand.keys():
			var e: Array = _stand[id]
			if not is_instance_valid(e[0]) or now - int(e[1]) > 1500:
				_stand.erase(id)
				continue
			var cs: CaptainSprite = e[0]
			if cs.is_visible_in_tree():
				var p := cs.global_position
				near.append([Vector2(p.x - at.x, p.z - at.z).length_squared(), Vector4(p.x, p.y, p.z, 1.8)])
		near.sort_custom(func(a, b): return a[0] < b[0])
		if main.rover != null and main.rover.is_visible_in_tree():
			var rp: Vector3 = main.rover.global_position
			near.push_front([0.0, Vector4(rp.x, rp.y, rp.z, 1.9 + 180.0)])      # (100 x half her width + height)
		_folk = []
		for i in FOLK_N:
			_folk.append(near[i][1] if i < near.size() else Vector4.ZERO)
	m.set_shader_parameter("folk", _folk)
	m.set_shader_parameter("aboard", 1.0 if main.walk_in != null and main.walk_in.current().has("ship") else 0.0)


# ------------------------------------------------------------------ drawing: two full-screen passes on the camera, off when clear
func _make() -> void:
	if _dust != null:
		return
	var g: PixelGround = main.ground
	for i in 2:
		var n := MeshInstance3D.new()
		n.name = ["StormTint", "StormDust"][i]
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		n.mesh = q
		var m := ShaderMaterial.new()
		m.shader = load(["res://pixel/fx/storm_tint.gdshader", "res://pixel/fx/storm_dust.gdshader"][i])
		m.render_priority = 109 + i            # over everything drawn, his ghost (107) too
		m.set_shader_parameter("noise_tex", NOISE)
		# (01-01, Grigor: "There is a square after which the dust storm is generated". Without kmap the planet's land was
		# worked out wrong here, metres off; only the square round him that the height buffer covers was right)
		for k in ["hmap", "kmap"]:
			m.set_shader_parameter(k, g.mat.get_shader_parameter(k))
		m.set_shader_parameter("wide_on", 1.0 if g.wide_on else 0.0)
		m.set_shader_parameter("east", EAST)
		n.material_override = m
		n.extra_cull_margin = 16384.0
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = false
		main.rig.camera.add_child(n)
		n.position = Vector3(0, 0, -2)
		if i == 0:
			_tint = n
		else:
			_dust = n


func _draw() -> void:
	if _dust == null:
		return
	var L: Dictionary = LEVEL[level]
	var c: Vector3 = main.captain.global_position
	var f := focus()
	var on_foot: bool = main.captain.visible
	var showing: bool = (on or laid > 0.0) and (f.x < EAST.y + 400.0 or main.ground.planet_w(f.x, f.z) > 0.0) and not main.aloft.on
	_dust.visible = showing
	_tint.visible = showing and on
	if not showing:
		return
	# the clear circle grows with the picture when he flies or drives, so the ship can be flown
	var see: float = float(L["see"]) * (1.0 + 0.35 * _lee)
	if on_foot:
		see *= sqrt(clampf(main.rig.camera.size / 50.0, 0.3, 1.0))     # zoomed in, the storm still stands round him
	else:
		see *= clampf(main.rig.camera.size / 50.0, 1.0, 5.0)
	var sun: float = 1.0 - 0.62 * float(main.night)
	# the sand's country round him, for the passes: worked out every half second, and it glides
	_sand_t -= get_process_delta_time()
	if _sand_t <= 0.0:
		_sand_t = 0.5
		const R := 150.0
		var e := sandy(f.x + R, f.z)
		var w := sandy(f.x - R, f.z)
		var s := sandy(f.x, f.z + R)
		var n := sandy(f.x, f.z - R)
		_sand = Vector4((e + w + s + n) * 0.25, (e - w) / (2.0 * R), (s - n) / (2.0 * R), 0.0)
		_sand_at = Vector2(f.x, f.z)
	var here_k := Vector4(clampf(_sand.x + (Vector2(f.x, f.z) - _sand_at).dot(Vector2(_sand.y, _sand.z)), 0.0, 1.0), _sand.y, _sand.z, 1.0)
	_sand_now = here_k if _sand_now.w == 0.0 else _sand_now.lerp(here_k, 1.0 - exp(-get_process_delta_time() * 1.5))
	for n in [_tint, _dust]:
		var m: ShaderMaterial = n.material_override
		m.set_shader_parameter("sand_k", _sand_now)
		m.set_shader_parameter("sand_at", Vector2(f.x, f.z))
		phone_view(m)
		m.set_shader_parameter("st", _clock)
		m.set_shader_parameter("front", front if on else -9999.0)
		m.set_shader_parameter("amt", amt)
		m.set_shader_parameter("pre", pre if on else 0.0)
		m.set_shader_parameter("windk", wind * float(L["wind"]))
		m.set_shader_parameter("ext", L["ext"])
		m.set_shader_parameter("topm", L["top"])
		m.set_shader_parameter("laid", laid)
		m.set_shader_parameter("day_k", Vector3(sun, sun, lerpf(sun, 1.0, 0.12 * float(main.night))))
	(_tint.material_override as ShaderMaterial).set_shader_parameter("him_y", f.y)
	var d := _dust.material_override as ShaderMaterial
	d.set_shader_parameter("him", (c + Vector3(0, 1.1, 0)) if on_foot else f + Vector3(0, 1.5, 0))
	d.set_shader_parameter("see", see)
	d.set_shader_parameter("clear_k", 1.0 if main.opts.get("halo", "0") == "1" else 0.0)      # Grigor 12-30: no halo
	d.set_shader_parameter("view_m", main.rig.camera.size)


func _exit_tree() -> void:
	if CaptainSprite.storm == self:
		CaptainSprite.storm = null
