class_name PixelSound
extends GameSound
## Version 2's sound (sound/game_sound.gd, every recipe made from maths, no files) in the Version 3 pixel valley
## (gameplay port round G1, 2026-12-20). Same rules as Version 2 (Grigor 12-18): calm and low, no animal sounds, no
## suit sounds, no distant passing ships, the ship's engine growl off, his music keeps playing. "No interface sounds" ended
## for the buttons and the wrist device on 12-24 ("Worn mechanical clicks"): those, and every other Version 3 sound, are
## in pixel/play/v3_sound.gd (life).
##
## What the valley gives it instead of Version 2's effects node and weather:
##  - steps: every walker's footfall (the captain's and the townsfolk's CaptainSprite.foot_side), with the ground under
##    the foot read from the valley's ground kinds (water, forest floor, rock, path) plus the pad, the town and the
##    walk-in rooms
##  - water: the creek and the seep pool lap when he is close (ground kinds water depth in a ring round him)
##  - Halden is V3Sound's (life); the cave mouth breathes cold air and drips as he comes close
##  - wind: a calm valley breeze with slow gusts, stronger on high ground, the ridge moan on the rim, sheltered indoors
##  - the Brask: cooling ticks after she lands, a slow creak now and then, the beacon chime as he walks away
## Where he hears from: the captain on foot, the ship while he flies (the camera's focus), the rover while he rides.
## When the world track adds real weather (main.weather with Version 2's Weather API), Version 2's weather sounds
## (rain, rain on the hull, thunder) take over by themselves.

const CAVE_NEAR := 40.0          ## m from the cave mouth where its cold air starts to be heard

var _cave_near := 0.0
var _was_parked := true
var _gust := 0.0
var _gust_goal := 0.3
var _gust_t := 0.0
var baked := 0                  ## how many sounds came from files (tests)
var life: V3Sound               ## Version 3's own sounds
var _swam := {}                 ## CaptainSprite -> was swimming
## Version 2 sounds nothing in the valley plays (the engine is off, no salt here, new rain): not loaded here and
## left out of the "Web Pixel" export (export_presets.cfg exclude_filter names the same files)
const SKIP := ["engine", "engine_in", "engine_start", "engine_stop", "rush", "rush_in", "touchdown", "rain", "rain_hull",
	"step_salt", "step_regolith", "step_wade", "step_water", "step_mud", "tick", "clunk", "door", "grunt_jump", "grunt_land",
	"lap_in", "moan_in", "hum_in", "hum", "thunder_far"]      # the hull only needs a muffled wind; these just get quieter
var _seen_feet := {}            ## CaptainSprite -> last foot_side (so a held value is one step, not many)


func setup(m: Node3D, s: Node = null) -> void:
	super.setup(m, s)
	name = "PixelSound"
	life = V3Sound.new()
	add_child(life)
	life.setup(self)
	# the buttons first, then what the first minute needs, then the rest
	var mine := V3Sound.files()
	_queue = mine.filter(func(j): return j[0].begins_with("ui_")) + _queue + mine.filter(func(j): return not j[0].begins_with("ui_"))


func _enqueue(n: String) -> void:
	if n not in SKIP:
		super._enqueue(n)


## how much is ready (0..1)
func progress() -> float:
	return float(_streams.size()) / float(maxi(_streams.size() + _queue.size(), 1))


func _apply_mute() -> void:
	super._apply_mute()
	if muted and life != null:
		life.stop_all()


## one-shots by name, Version 2's or 3's (the cave's plain drip is Version 3's, placed round him)
func play(n: String, vol := 1.0, pitch := 1.0, delay := 0.0, v := -1) -> void:
	if n in SKIP or n == "drip" and _in_cave:
		return
	if V3Sound.KIT.has(n):
		if delay > 0.0:
			get_tree().create_timer(delay).timeout.connect(life.at.bind(n, null, vol, pitch, v))
		else:
			life.at(n, null, vol, pitch, v)
		return
	super.play(n, vol, pitch, delay, v)


## he hears the valley through the hull while he is inside the Brask: shut in = muffled, in the hold with the ramp
## down = the world is still there
func _inside_ship_target() -> float:
	if not main.captain.visible and not (main.get("rover") != null and main.rover.aboard):
		return 1.0
	return 0.8 if not main.ramp_open and main.in_ship(main.captain.global_position) == "hold" else 0.0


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
	life.tick(minf(delta, 0.1))


## Version 2's beds go through the page's player too on the phone (V3WebSound says why)
func _update_beds(dt: float) -> void:
	if life.web == null:
		super._update_beds(dt)
		return
	for n in _beds:
		var b: Dictionary = _beds[n]
		var tg: float = float(b["t"]) * float(BED[n]) * level
		if _muffle > 0.01 and n in INSIDE_COPY:
			tg *= 1.0 - 0.45 * _muffle
		b["v"] = move_toward(float(b["v"]), tg, dt * 1.6 * maxf(BED[n], 0.1))
		var on: bool = float(b["v"]) >= 0.004 and not muted
		var hull: bool = _muffle > 0.5 and life.web.has(n + "_in:0")
		life.web.loop(n + "_in:0", b["v"] if on and hull else 0.0, 0.0, clampf(b["pitch"], 0.5, 2.0))
		life.web.loop(n + ":0", b["v"] if on and not hull and life.web.has(n + ":0") else 0.0, 0.0, clampf(b["pitch"], 0.5, 2.0))
	_stats = {"engine": _beds["engine"]["v"], "wind": _beds["wind"]["v"], "rain": _beds["rain"]["v"], "lap": _beds["lap"]["v"], "hum": _beds["hum"]["v"]}


# ------------------------------------------------------------------ feet
func _feet() -> void:
	var own = main.cs if main.captain.visible else null
	var walkers: Array = []
	if own != null:
		walkers.append(own)
	var folk = main.get("folk")
	if folk != null and folk.any_awake():
		for f in folk.folk:
			walkers.append(f.get("cs"))
	var rv = main.get("rover")
	if rv != null:
		for n in rv.crew:
			walkers.append(rv.crew[n].get("cs"))
	var cb = sys.get("combat") if sys != null else null
	if cb != null:
		for r in cb.raiders:
			walkers.append(r.get("cs"))
	var sf = sys.get("surface") if sys != null else null          # the water and mud thread's V3Surface, once it is in
	var here := ear()
	for c in walkers:
		if c == null or not is_instance_valid(c):
			continue
		var side: int = c.foot_side
		var was: int = _seen_feet.get(c, 0)
		_seen_feet[c] = side
		if side == 0 and not (sf != null and c == own) or not c.is_visible_in_tree():
			continue
		var p: Vector3 = c.global_position
		if p.distance_to(here) > V3Sound.FEET_R:
			continue
		var st: Dictionary = sf.of(c) if sf != null else {}
		if sf != null and c == own:
			var sw := bool(st.get("swim", false))
			if sw != bool(_swam.get(c, sw)):
				life.swim_edge(sw, null)
			_swam[c] = sw
		if side == 0 or side == was:
			continue
		var k: Color = main.ground.kinds_at(p.x, p.z)
		var run := String(c.move).begins_with("run")
		if life.step(c, p, c == own, run, k, st):
			continue
		if life.ground_step(c, p, surface_at(p, k), inside_room(p), run, c == own):
			continue
		_foot(p, surface_at(p, k), inside_room(p), 5.0 if run else 1.9, c == own)


const KIND_SOUND := [&"dust", &"gravel", &"salt", &"ash", &"litter", &"grass", &"dust", &"snow", &"rock", &"red"]       # by GroundKind

## the ground under a foot, as Version 2's step recipe names
func surface_at(p: Vector3, k: Color) -> StringName:
	var c := Vector2(p.x, p.z)
	if inside_room(p):
		return &"hard"
	if main.in_ship(p) != "":
		return &"deck"
	if on_pad(c):
		return &"hard"
	if main.ground.planet != null and main.ground.planet.snow_at(p.x, p.z) > 0.4:
		return &"snow"
	if main.ground.planet != null and main.ground.planet_w(p.x, p.z) >= 1.0 and main.get("footfall") != null:
		return KIND_SOUND[GroundKind.at(main, p.x, p.z).kind] if not LandKits.at(main.ground, p.x, p.z).get("id", "") == "dunes" else &"dune"
	if ValleyMap.OUTPOST.has_point(c):
		return &"gravel"
	if k.b > 0.5:
		return &"gravel"
	if k.r > 0.4:
		return &"litter"
	if k.a > 0.5:
		return &"gravel"
	return &"dust"


## on the pad's concrete, which is a 72 m square: the 46 m circle used before gave the sand beside it hard steps
static func on_pad(p: Vector2) -> bool:
	return maxf(absf(p.x - ValleyMap.PAD.x), absf(p.y - ValleyMap.PAD.y)) < 37.0


func inside_room(p: Vector3) -> bool:
	var wi = main.get("walk_in")
	if wi == null or int(wi.cur) < 0:
		return false
	var b: Dictionary = wi.current()
	return not b.is_empty() and (b["rect"] as Rect2).grow(0.3).has_point(Vector2(p.x, p.z))


## Version 2's step sounds on the valley's ground; his own in the middle, the others where they walk
func _foot(p: Vector3, key: StringName, indoor: bool, speed: float, own: bool) -> void:
	var kind: String = "hard" if indoor else ("deck" if key == &"deck" else String(STEP_KIND.get(key, "dust")))
	var g: float = SoundKit.STEP_GAIN.get(kind, 0.4)
	var vol := clampf(0.5 + speed * 0.12, 0.5, 1.3) * g / 0.45
	if own:
		if int(main.get("stance_pick")) == 1 and main.get("low_up") != true:
			vol *= 0.6                                       # crouched: he sets his feet down
		play("step_" + kind, vol, 0.9 + _rng.randf() * 0.2)
	else:
		vol *= 0.55 * clampf(1.0 - p.distance_to(ear()) / V3Sound.FEET_R, 0.0, 1.0)
		life.at("step_" + kind, p, vol, 0.9 + _rng.randf() * 0.2)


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
	var dc := Vector2(c.x, c.z).distance_to(CaveSite.mouth())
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
	# (12-30) the recordings carry the cave's breath and the water now; Version 2's beds stay as a soft ground under them
	var soft := 0.45 if life.rich else 1.0
	_beds["cave_air"]["t"] = (1.0 if _in_cave else cn * 0.8) * soft
	_beds["lap"]["t"] *= soft
	if _in_cave:
		_beds["lap"]["t"] = 0.0
	elif cn > 0.35 and _t >= _drip_at:
		_drip_at = _t + _rng.randf_range(2.5, 8.0)
		var m2 := CaveSite.mouth()
		life.at("cave_drip", Vector3(m2.x, ear().y, m2.y), _rng.randf_range(0.3, 0.6) * cn)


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
	life.wind = wind
	var indoor := inside_room(c)
	var shelter := (0.12 if stm == null or not stm.on else 0.3) if indoor else 1.0
	var under := 1.0 if not life.rich else lerpf(0.45, 1.0, clampf(stm.wind_here(), 0.0, 1.0) if stm != null and stm.on else 0.0)
	_beds["wind"]["t"] = (0.07 + 0.93 * wind * wind) * shelter * under
	_beds["wind"]["pitch"] = 0.85 + 0.32 * wind
	_beds["moan"]["t"] = maxf(_ridge * wind, stm.wind_here() * 0.55 if stm != null else 0.0) * (0.0 if indoor else 1.0)
	_beds["moan"]["pitch"] = 0.9 + 0.2 * wind
	_beds["rain"]["t"] = 0.0
	_beds["rain_hull"]["t"] = 0.0


# ------------------------------------------------------------------ the Brask (a picture while parked)
func _ships(dt: float) -> void:
	_beds["engine"]["t"] = 0.0
	_beds["rush"]["t"] = 0.0
	var parked: bool = main.landed()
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
		life.shot_tail(sh["a"])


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
		var path := V3Sound.path_of(j[0], j[1]) if V3Sound.KIT.has(j[0]) or V3Sound.LOOPS.has(j[0]) else "res://pixel/sound/kit/%s_%d.res" % [j[0], j[1]]
		if ResourceLoader.exists(path):
			_queue.pop_front()
			var key := "%s:%d" % [j[0], j[1]]
			var wav: AudioStreamWAV = load(path)
			if life.web != null and (V3Sound.KIT.has(j[0]) or V3Sound.LOOPS.has(j[0]) or BED.has(j[0]) or String(j[0]).trim_suffix("_in") in BED) and life.web.give(key, wav):
				wav = AudioStreamWAV.new()                       # the page has it now: only a sign here that it is ready
			_streams[key] = wav
			baked += 1
		elif still:
			_queue.pop_front()
			_streams["%s:%d" % [j[0], j[1]]] = SoundKit.build(j[0], j[1])
		else:
			break

