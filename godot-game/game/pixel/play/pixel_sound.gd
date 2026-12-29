class_name PixelSound
extends GameSound
## Version 2's sound (sound/game_sound.gd, every recipe made from maths, no files) in the Version 3 pixel valley
## (gameplay port round G1, 2026-12-20). Same rules as Version 2 (Grigor 12-18): calm and low, no animal sounds, no
## suit sounds, no interface sounds, no distant passing ships, the ship's engine growl off, his music keeps playing.
##
## What the valley gives it instead of Version 2's effects node and weather:
##  - steps: every walker's footfall (the captain's and the townsfolk's CaptainSprite.foot_side), with the ground under
##    the foot read from the valley's ground kinds (water, forest floor, rock, path) plus the pad, the town and the
##    walk-in rooms
##  - water: the creek and the seep pool lap when he is close (ground kinds water depth in a ring round him)
##  - the town hums near Halden's doors; the cave mouth breathes cold air and drips as he comes close
##  - wind: a calm valley breeze with slow gusts, stronger on high ground, the ridge moan on the rim, sheltered indoors
##  - the Brask: cooling ticks after she lands, a slow creak now and then, the beacon chime as he walks away
## Where he hears from: the captain on foot, the ship while he flies (the camera's focus), the rover while he rides.
## When the world track adds real weather (main.weather with Version 2's Weather API), Version 2's weather sounds
## (rain, rain on the hull, thunder) take over by themselves.

const CAVE_NEAR := 40.0          ## m from the cave mouth where its cold air starts to be heard
const TOWN_HUM_R := 28.0

var _cave_near := 0.0
var _was_parked := true
var _gust := 0.0
var _gust_goal := 0.3
var _gust_t := 0.0
var baked := 0                  ## how many sounds came from files (tests)
var _seen_feet := {}            ## CaptainSprite -> last foot_side (so a held value is one step, not many)


func setup(m: Node3D, s: Node = null) -> void:
	super.setup(m, s)
	name = "PixelSound"


## where the ears are: the captain on foot, else whatever the camera follows (the ship or the rover)
func ear() -> Vector3:
	var cap: Node3D = main.captain
	if cap.visible:
		return cap.global_position
	var rig = main.get("rig")
	if rig != null and rig.target != null:
		return rig.target.global_position
	return cap.global_position


func _process(delta: float) -> void:
	if main == null or main.captain == null:
		return
	_feet()
	super._process(delta)


# ------------------------------------------------------------------ feet
func _feet() -> void:
	var walkers: Array = []
	if main.captain.visible and main.cs != null:
		walkers.append(main.cs)
	var folk = main.get("folk")
	if folk != null and folk.get("awake"):
		for f in folk.folk:
			var c = f.get("cs")
			if c != null and c.is_visible_in_tree():
				walkers.append(c)
	for c in walkers:
		var side: int = c.foot_side
		var was: int = _seen_feet.get(c, 0)
		_seen_feet[c] = side
		if side == 0 or side == was:
			continue
		var p: Vector3 = c.global_position
		var k: Color = main.ground.kinds_at(p.x, p.z)
		var spd := 5.0 if String(c.move).begins_with("run") else 1.9
		_on_step(p, surface_at(p, k), inside_room(p), spd, k.g)


## the ground under a foot, as Version 2's step recipe names
func surface_at(p: Vector3, k: Color) -> StringName:
	var c := Vector2(p.x, p.z)
	if inside_room(p):
		return &"hard"
	if c.distance_to(ValleyMap.PAD) < ValleyMap.PAD_R:
		return &"hard"
	if ValleyMap.OUTPOST.has_point(c):
		return &"gravel"
	if k.b > 0.5:
		return &"gravel"
	if k.r > 0.4:
		return &"litter"
	if k.a > 0.5:
		return &"gravel"
	return &"dust"


func inside_room(p: Vector3) -> bool:
	var wi = main.get("walk_in")
	if wi == null or int(wi.cur) < 0:
		return false
	var b: Dictionary = wi.current()
	return not b.is_empty() and (b["rect"] as Rect2).grow(0.3).has_point(Vector2(p.x, p.z))


## Version 2's step player, with the valley's ground and no cave / deck modes (the captain here has no 'mode')
func _on_step(p: Vector3, key: StringName, indoor: bool, speed: float, wet: float) -> void:
	var d := p.distance_to(ear())
	if d > HEAR_STEP:
		return
	var loud := clampf(0.5 + speed * 0.12, 0.5, 1.3)
	if wet > 0.03:
		play("step_wade" if speed < 3.0 else "step_water", loud * _near(d), 0.92 + _rng.randf() * 0.16)
		return
	var kind: String = "hard" if indoor else ("stone" if _in_cave else String(STEP_KIND.get(key, "dust")))
	var nm := "step_" + kind
	var g: float = SoundKit.STEP_GAIN.get(kind, 0.4)
	if _stream(nm, 0) == null:
		return
	play(nm, loud * _near(d) * (g / 0.45), 0.9 + _rng.randf() * 0.2)


# ------------------------------------------------------------------ where he is (every 0.4 s)
func _scan_world() -> void:
	var c := ear()
	var g: PixelGround = main.ground
	_in_cave = sys != null and sys.cave != null and sys.cave.inside
	var lap := 0.0
	if g.kinds_at(c.x, c.z).g > 0.03:
		lap = 1.0
	else:
		for k in 8:
			var a := TAU * float(k) / 8.0
			for r in [5.0, 12.0]:
				if g.kinds_at(c.x + cos(a) * r, c.z + sin(a) * r).g > 0.03:
					lap = maxf(lap, 1.0 if r < 6.0 else 0.5)
	var alt := c.y - g.height_at(c.x, c.z)
	_lap = lap * clampf(1.0 - alt / 30.0, 0.0, 1.0)
	var hum := 0.0
	var sc = main.get("scatter")
	if sc != null:
		var c2 := Vector2(c.x, c.z)
		for dp in sc.doors:
			var dd := c2.distance_to(Vector2(dp.x, dp.z))
			if dd < TOWN_HUM_R:
				hum = maxf(hum, 1.0 - dd / TOWN_HUM_R)
	_hum = hum * clampf(1.0 - alt / 40.0, 0.0, 1.0)
	var dc := Vector2(c.x, c.z).distance_to(PixelPlay.cave_mouth())
	_cave_near = clampf(1.0 - dc / CAVE_NEAR, 0.0, 1.0)
	var h0 := g.height_at(c.x, c.z)
	var s := 0.0
	for k in 4:
		var a := TAU * float(k) / 4.0 + 0.4
		s += g.height_at(c.x + cos(a) * 35.0, c.z + sin(a) * 35.0)
	_ridge = clampf((h0 - s * 0.25) / 5.0, 0.0, 1.0)


func _world_beds(dt: float) -> void:
	super._world_beds(dt)
	var cn := _cave_near * _cave_near
	_beds["cave_air"]["t"] = 1.0 if _in_cave else cn * 0.8
	if _in_cave:
		_beds["lap"]["t"] = 0.0
		_beds["hum"]["t"] = 0.0
	elif cn > 0.35 and _t >= _drip_at:
		_drip_at = _t + _rng.randf_range(2.5, 8.0)
		play("drip", _rng.randf_range(0.3, 0.6) * cn)


# ------------------------------------------------------------------ wind (until the world track brings weather)
func _weather(dt: float) -> void:
	if main.get("weather") != null:
		super._weather(dt)
		return
	_gust_t -= dt
	if _gust_t <= 0.0:
		_gust_t = _rng.randf_range(4.0, 11.0)
		_gust_goal = _rng.randf_range(0.15, 0.55)
	_gust = move_toward(_gust, _gust_goal, dt * 0.12)
	var c := ear()
	var alt: float = c.y - main.ground.height_at(c.x, c.z)
	var wind := clampf(_gust + _ridge * 0.25 + clampf(alt / 300.0, 0.0, 0.35), 0.0, 1.0)
	var stm = main.get("storm")
	if stm != null and stm.on:
		wind = maxf(wind, stm.wind_here() * (0.82 + 0.35 * _gust))      # the sandstorm roars, gust by gust
	var indoor := inside_room(c)
	var shelter := (0.12 if stm == null or not stm.on else 0.3) if indoor else 1.0
	_beds["wind"]["t"] = (0.07 + 0.93 * wind * wind) * shelter
	_beds["wind"]["pitch"] = 0.85 + 0.32 * wind
	_beds["moan"]["t"] = maxf(_ridge * wind, stm.wind_here() * 0.55 if stm != null else 0.0) * (0.0 if indoor else 1.0)
	_beds["moan"]["pitch"] = 0.9 + 0.2 * wind
	_beds["rain"]["t"] = 0.0
	_beds["rain_hull"]["t"] = 0.0


# ------------------------------------------------------------------ the Brask (a picture while parked)
func _ships(dt: float) -> void:
	_beds["engine"]["t"] = 0.0
	_beds["rush"]["t"] = 0.0
	var parked: bool = main._parked
	var at: Vector3 = main._ship_at
	var d := ear().distance_to(at)
	var a := _att(d, 30.0)
	if parked and not _was_parked:
		_cool_until = _t + 45.0
		_cool_next = _t + 3.0
	_was_parked = parked
	if not parked:
		return
	if _t < _cool_until and _t >= _cool_next:
		var k := 1.0 - (_cool_until - _t) / 45.0
		play("cool", a * (1.0 - 0.6 * k), 0.9 + _rng.randf() * 0.3)
		_cool_next = _t + 0.35 + k * 5.5 * _rng.randf_range(0.5, 1.4)
	if _t >= _creak_at:
		_creak_at = _t + _rng.randf_range(25.0, 60.0)
		if d < 40.0:
			play("creak", _att(d, 14.0))
	if _t >= _beacon_at:
		_beacon_at = _t + 7.0
		if d > 30.0 and d < 160.0:
			play("beacon", pow(1.0 - d / 160.0, 2.0))


## no jumping or falling in the valley yet (Version 2's grunts come back with the rough-ground moves, round G5)
func _captain(dt: float) -> void:
	pass


# ------------------------------------------------------------------ fights: Version 2's shot sounds from V3Combat (round G7)
var _v3_aim := false
var _v3_mag := -1
func _combat() -> void:
	var cb = sys.get("combat") if sys != null else null
	if cb == null:
		return
	var ready: bool = cb.gun_ready()
	if ready and not _v3_aim:
		play("aim", 1.0)
	_v3_aim = ready
	if _v3_mag >= 0 and cb.mag > _v3_mag:
		play("reload", 1.0)
	_v3_mag = cb.mag
	var cp := ear()
	for sh in cb.shots:
		if sh.has("heard"):
			continue
		sh["heard"] = true
		_shot(sh, cp)


# ------------------------------------------------------------------ the kit comes baked (stability round 12-21)
# Making a sound from maths took up to 35 ms for one sound (a hitch you can see) and ~2.5 s in all, several times that
# in a phone browser. tools/bake_sounds.gd bakes the same recipes into small QOA files (pixel/sound/kit/), so here they
# are only loaded, a few per frame (under 0.5 ms each). A sound with no file (a recipe added since the bake) is still
# made from maths, and only while he stands still on foot.
func _build(budget_us: int) -> void:
	var t0 := Time.get_ticks_usec()
	var st = main.get("_stick")
	var still: bool = main.captain.visible and not (st is Vector2 and (st as Vector2).length() > 0.08)
	var cap := budget_us if still else mini(budget_us, 1000)
	while not _queue.is_empty() and Time.get_ticks_usec() - t0 < cap:
		var j: Array = _queue[0]
		var path := "res://pixel/sound/kit/%s_%d.res" % [j[0], j[1]]
		if ResourceLoader.exists(path):
			_queue.pop_front()
			_streams["%s:%d" % [j[0], j[1]]] = load(path)
			baked += 1
		elif still:
			_queue.pop_front()
			_streams["%s:%d" % [j[0], j[1]]] = SoundKit.build(j[0], j[1])
		else:
			break

