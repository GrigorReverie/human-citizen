class_name GameSound
extends Node
## The game's sound (Grigor 2026-12-18: "bring the old game's sounds over", plus footsteps by ground, the ship cooling,
## weather and the world, combat; and it must never stop the music he is playing, see SoundMix).
##
## What is NOT here on purpose (his words): no animal sounds, nothing for a suit (helmet breath, visor, suit warnings),
## no interface sounds, no ships passing in the distance.
##
## How it works: SoundKit renders every sound from maths a few per frame after the game starts (no sound files).
## One node watches the game (the ships, weather, the captain, fights) and plays what it sees; the feet come in
## through Fx.step_cb, which every walker's footfall already goes through (captain, crew and townspeople alike;
## far ones are quieter and past 45 m silent). Looped beds (engine, wind, rain, hum, water, cave air) are faded
## by what is around the captain. Inside the ship the beds swap to pre-muffled copies ("_in").
##
## WEB LESSON (2026-12-18, "I don't hear any sounds"): in the web build (no threads) ANY audio bus added at run time
## or any bus effect made the whole game silent. Everything plays on the Master bus; no AudioServer bus is created
## and no effect is used. Muffling is baked into the "_in" recipes, muting is done here.

const BUS := "Master"
const POOL := 14
## the ship's engine sounds (growl, air rush, start-up, shut-down, touchdown thump) are OFF for now (Grigor 2026-12-18: too
## intrusive). Set true to bring them back; ramp, door, gear, cooling ticks, creak and beacon are not affected.
const SHIP_ENGINE := false
const HEAR_STEP := 45.0          ## m: beyond this nobody's step is played
const BUILD_BUDGET_US := 4000    ## microseconds of sound-making per frame

## how loud each sound is when it plays at full (linear, after the recipe is normalised): calm on purpose
const VOL := {
	"step": 0.30, "step_water": 0.30, "step_wade": 0.22, "engine_start": 0.40, "engine_stop": 0.35, "ramp_down": 0.30, "ramp_up": 0.30,
	"door": 0.34, "gear": 0.30, "touchdown": 0.5, "tick": 0.2, "clunk": 0.3, "cool": 0.24, "creak": 0.2, "beacon": 0.12,
	"thunder_near": 0.55, "thunder_far": 0.4, "drip": 0.26, "pebbles": 0.22, "shot": 0.42, "shot_hostile": 0.40, "shot_far": 0.30,
	"impact_rock": 0.30, "impact_metal": 0.32, "impact_dirt": 0.28, "impact_body": 0.30, "ricochet": 0.18, "whiz": 0.26,
	"grunt_hit": 0.38, "grunt_jump": 0.28, "grunt_land": 0.26, "aim": 0.18, "reload": 0.28,
}
## beds: [volume at full]
const BED := {"engine": 0.34, "rush": 0.22, "wind": 0.34, "moan": 0.16, "rain": 0.30, "rain_hull": 0.34, "lap": 0.28, "hum": 0.10, "cave_air": 0.22}
## heard from outside: quieter when he is inside the ship
const OUTSIDE_SHOTS := ["thunder_near", "thunder_far", "shot", "shot_hostile", "shot_far", "impact_rock", "impact_metal", "impact_dirt", "impact_body", "ricochet", "whiz"]
const INSIDE_COPY := ["engine", "rush", "wind", "moan", "lap", "hum"]
const STEP_KIND := {&"hard": "hard", &"dust": "dust", &"sand": "sand", &"salt": "salt", &"mud": "mud", &"snow": "snow",
	&"regolith": "regolith", &"litter": "litter", &"gravel": "gravel"}

var main: Node3D
var sys: Node
var muted := false:
	set(v):
		muted = v
		_apply_mute()
var level := 1.0
var heard := {}                  ## name -> how many times played (tests)
var _streams := {}               ## "name:v" -> AudioStreamWAV
var _queue: Array = []           ## [name, variant]
var _pool: Array[AudioStreamPlayer] = []
var _beds := {}                  ## name -> {p: AudioStreamPlayer, v: float (now), t: float (target), pitch: float}
var _later: Array = []           ## [time, name, variant, volume, pitch]
var _t := 0.0
var _slow_t := 0.0
var _rng := RandomNumberGenerator.new()
var _muffle := 0.0               ## 0 open air .. 1 inside the ship
# watched state
var _phase := ""
var _ramp := 0.0
var _door := 0.0
var _gear := 1.0
var _eng_gate := 0.0             ## the engine growl waits for the ignition of the start-up sound
var _cool_until := 0.0
var _cool_next := 0.0
var _creak_at := 20.0
var _beacon_at := 4.0
var _thunder_at := 30.0
var _drip_at := 3.0
var _bolt_seq := 0
var _cap_y := 0.0
var _cap_vy := 0.0
var _fall := 0.0
var _jump_cd := 0.0
var _aiming := false
var _rounds := -1
var _ridge := 0.0
var _lap := 0.0
var _hum := 0.0
var _in_cave := false
var _in_town := false
var _mix_at: Array = [1.0, 4.0, 12.0, 30.0]
var _stats := {}                 ## what the beds target right now (tests)


func setup(m: Node3D, s: Node = null) -> void:
	main = m
	sys = s
	name = "GameSound"
	_rng.seed = 2026
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		add_child(p)
		_pool.append(p)
	for n in BED:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		p.volume_db = -80.0
		add_child(p)
		_beds[n] = {"p": p, "v": 0.0, "t": 0.0, "pitch": 1.0}
	# the order the kit gets made in: what the first minute needs first
	for n in ["step_hard", "step_dust", "engine", "wind", "engine_start", "touchdown", "rush", "rain", "clunk", "door", "ramp_down", "ramp_up"]:
		_enqueue(n)
	for n in SoundKit.names():
		_enqueue(n)
	var fx = main.get("fx")
	if fx != null:
		fx.step_cb = Callable(self, "_on_step")


func _apply_mute() -> void:
	if muted:
		for p in _pool:
			p.stop()
		for n in _beds:
			var bp: AudioStreamPlayer = _beds[n]["p"]
			bp.stop()


func _enqueue(n: String) -> void:
	var v := SoundKit.variants_of(n)
	for i in v:
		var k := "%s:%d" % [n, i]
		if not _streams.has(k) and not _queue.has([n, i]):
			_queue.append([n, i])


## how much of the kit is made (0..1)
func progress() -> float:
	var total := 0
	for n in SoundKit.names():
		total += SoundKit.variants_of(n)
	return float(_streams.size()) / float(maxi(total, 1))


func _build(budget_us: int) -> void:
	var t0 := Time.get_ticks_usec()
	while not _queue.is_empty():
		var j: Array = _queue.pop_front()
		_streams["%s:%d" % [j[0], j[1]]] = SoundKit.build(j[0], j[1])
		if Time.get_ticks_usec() - t0 > budget_us:
			break


func _stream(n: String, v := 0) -> AudioStreamWAV:
	var k := "%s:%d" % [n, v]
	if _streams.has(k):
		return _streams[k]
	# asked for before it was made: move it to the front and skip it this time
	var i := _queue.find([n, v])
	if i > 0:
		_queue.remove_at(i)
		_queue.push_front([n, v])
	return null


# ------------------------------------------------------------------ playing
## play a one-shot: base name (variants picked at random), volume, pitch, after `delay` seconds
func play(n: String, vol := 1.0, pitch := 1.0, delay := 0.0, v := -1) -> void:
	if delay > 0.0:
		_later.append([_t + delay, n, v, vol, pitch])
		return
	var nv := SoundKit.variants_of(n)
	var vi := v if v >= 0 else (_rng.randi() % nv)
	var st := _stream(n, vi)
	if st == null:
		return
	var base: float = VOL.get(n, VOL["step"] if n.begins_with("step_") else 0.3)
	var lin: float = base * vol * level
	if muted:
		return
	if _muffle > 0.5 and n in OUTSIDE_SHOTS:
		lin *= 0.5                                      # heard through the hull
	if lin < 0.004:
		return
	var p := _free_player()
	p.stream = st
	p.volume_db = linear_to_db(lin)
	p.pitch_scale = pitch
	p.play()
	heard[n] = int(heard.get(n, 0)) + 1


func _free_player() -> AudioStreamPlayer:
	var oldest: AudioStreamPlayer = _pool[0]
	for p in _pool:
		if not p.playing:
			return p
		if p.get_playback_position() > oldest.get_playback_position():
			oldest = p
	return oldest


func _att(d: float, r: float) -> float:
	return 1.0 / (1.0 + (d / r) * (d / r))


# ------------------------------------------------------------------ feet (every walker's footfall goes through Fx.step_cb)
func _on_step(p: Vector3, key: StringName, indoor: bool, speed: float, wet: float) -> void:
	var cap: Node3D = main.captain
	var d := p.distance_to(cap.global_position)
	if d > HEAR_STEP:
		return
	var fx = main.get("fx")
	var t20 = main.get("t20")
	var kind := "dust"
	var loud := clampf(0.5 + speed * 0.12, 0.5, 1.3)
	if wet > 0.04 or key == &"water":
		play("step_wade" if speed < 0.8 else "step_water", loud * _near(d), 0.92 + _rng.randf() * 0.16)
		return
	if fx != null and fx.puddle_at(p) and fx.ice < 0.5:
		play("step_water", loud * _near(d), 1.1 + _rng.randf() * 0.2)
		return
	if t20 != null and t20.inside and d < 12.0 and p.distance_to(t20.global_position) < 9.0:
		kind = "deck"
	elif cap.mode == "cave":
		kind = "stone"
	elif indoor:
		kind = "hard"
	else:
		kind = STEP_KIND.get(key, "dust")
	var nm := "step_" + kind
	var g: float = SoundKit.STEP_GAIN.get(kind, 0.4)
	var vol := loud * _near(d) * (g / 0.45)
	if cap.get("stance") != null and int(cap.stance) == 1:
		vol *= 0.8                                       # kneel-walking is softer
	if _stream(nm, 0) == null:
		return
	play(nm, vol, 0.9 + _rng.randf() * 0.2)
	if kind == "gravel" and _cap_vy > 0.7 and d < 3.0 and _rng.randf() < 0.3:
		play("pebbles", 0.7, 0.9 + _rng.randf() * 0.2, 0.05)


func _near(d: float) -> float:
	return clampf(1.0 - d / HEAR_STEP, 0.0, 1.0) if d > 6.0 else 1.0


# ------------------------------------------------------------------ the frame
func _process(delta: float) -> void:
	if main == null or main.captain == null:
		return
	var dt := minf(delta, 0.1)
	_t += dt
	_build(BUILD_BUDGET_US)
	# his music keeps playing: the 'ambient' audio session is set at start (SoundMix) and again once the browser has
	# really started the sound (the first tap), in case starting it reset the session
	if _mix_at.size() > 0 and _t >= _mix_at[0]:
		_mix_at.pop_front()
		SoundMix.apply()
	_run_later()
	_slow_t -= dt
	var slow := _slow_t <= 0.0
	if slow:
		_slow_t = 0.4
		_scan_world()
	_ships(dt)
	_weather(dt)
	_captain(dt)
	_combat()
	_world_beds(dt)
	_update_beds(dt)
	_muffle = move_toward(_muffle, _inside_ship_target(), dt * 3.0)


func _run_later() -> void:
	var i := 0
	while i < _later.size():
		var j: Array = _later[i]
		if _t >= float(j[0]):
			_later.remove_at(i)
			play(j[1], j[3], j[4], 0.0, j[2])
		else:
			i += 1


func _inside_ship_target() -> float:
	var t20 = main.get("t20")
	return 1.0 if (t20 != null and t20.inside) else 0.0


## every 0.4 s: where is the captain (cave, town, near water, on a ridge)
func _scan_world() -> void:
	var cap: Node3D = main.captain
	var c := cap.global_position
	_in_cave = cap.mode == "cave"
	var fx = main.get("fx")
	# water close by
	var lap := 0.0
	if fx != null and fx.air > 0.0 and not _in_cave:
		for k in 8:
			var a := TAU * float(k) / 8.0
			for r in [4.0, 10.0]:
				var q := c + Vector3(cos(a) * r, 0, sin(a) * r)
				if fx.depth_at(q) > 0.05:
					lap = maxf(lap, 1.0 if r < 5.0 else 0.5)
	if fx != null and fx.depth_at(c) > 0.05:
		lap = 1.0
	_lap = lap
	# outposts and pad lights hum
	var hum := 0.0
	var world = null if sys == null else sys.get("world")
	if world != null and not _in_cave:
		var c2 := Vector2(c.x, c.z)
		for p in world.pois:
			var kd: String = p["kind"]
			if kd == "outpost" or kd == "building" or kd == "service":
				var d := c2.distance_to(p["pos"])
				if d < 28.0:
					hum = maxf(hum, 1.0 - d / 28.0)
	_hum = hum
	# a ridge: the ground here stands above the ground round about
	if main.has_method("ground_height") and not _in_cave:
		var h0: float = main.ground_height(c.x, c.z)
		var s := 0.0
		for k in 4:
			var a := TAU * float(k) / 4.0 + 0.4
			s += main.ground_height(c.x + cos(a) * 35.0, c.z + sin(a) * 35.0)
		_ridge = clampf((h0 - s * 0.25) / 5.0, 0.0, 1.0)
	else:
		_ridge = 0.0


# ------------------------------------------------------------------ ships: engine, start-up, ramp, doors, cooling, beacon
func _sources() -> Array:
	var out := []
	var t20 = main.get("t20")
	if t20 != null:
		out.append({"pos": t20.global_position, "power": float(t20.power), "speed": t20.vel.length(), "alt": float(t20.alt), "t20": true})
	var br = main.get("ship")
	var fl = main.get("flight")
	if br != null and fl != null and br.visible:
		out.append({"pos": br.global_position, "power": float(fl.engine_power), "speed": 0.0, "alt": 0.0, "t20": false})
	return out


func _ships(dt: float) -> void:
	var cap: Node3D = main.captain
	var cp := cap.global_position
	var eng := 0.0
	var rush := 0.0
	var pitch := 1.0
	var near_ship := 9999.0
	for s in _sources():
		var d := cp.distance_to(s["pos"])
		near_ship = minf(near_ship, d)
		var a := _att(d, 32.0)
		var pw: float = s["power"]
		eng = maxf(eng, pw * a)
		rush = maxf(rush, clampf(float(s["speed"]) / 30.0 + pw * 0.3, 0.0, 1.0) * pw * a)
		pitch = maxf(pitch, 0.8 + pw * 0.42 + clampf(float(s["speed"]) / 70.0, 0.0, 0.25))
	# the growl waits for the start-up's ignition
	if _t < _eng_gate or not SHIP_ENGINE:
		eng = 0.0
		rush = 0.0 if not SHIP_ENGINE else rush
	_beds["engine"]["t"] = eng
	_beds["engine"]["pitch"] = pitch
	_beds["rush"]["t"] = rush
	_beds["rush"]["pitch"] = 0.8 + rush * 0.35
	var t20 = main.get("t20")
	if t20 == null:
		return
	var d20 := cp.distance_to(t20.global_position)
	var a20 := _att(d20, 30.0)
	var ph: String = t20.phase
	if _phase == "":
		_phase = ph
		_ramp = t20.ramp
		_door = t20.door
		_gear = t20.gear
	if ph != _phase:
		if _phase == "parked" and ph == "air":
			if SHIP_ENGINE:
				play("engine_start", a20, 1.0)
			_eng_gate = _t + 1.55                     # the ignition whump of the start-up recipe
		elif ph == "parked" and (_phase == "landing" or _phase == "air"):
			if SHIP_ENGINE:
				play("touchdown", a20)
				play("engine_stop", a20, 1.0, 0.35)
			_cool_until = _t + 45.0
			_cool_next = _t + 3.0
		_phase = ph
	# ramp and doors start to move: one motor sound each
	var r: float = t20.ramp
	if absf(r - _ramp) > 0.0004 and not _moving("ramp"):
		play("ramp_down" if r > _ramp else "ramp_up", a20, 1.3)
		_mark("ramp", 2.0)
	_ramp = r
	var dr: float = t20.door
	if absf(dr - _door) > 0.0004 and not _moving("door"):
		play("door", a20)
		_mark("door", 1.0)
	_door = dr
	var gr: float = t20.gear
	if absf(gr - _gear) > 0.0004 and not _moving("gear"):
		play("gear", a20)
		_mark("gear", 1.0)
	_gear = gr
	# after landing the hull cools: small ticks that come further and further apart
	if _t < _cool_until and _t >= _cool_next:
		var k := 1.0 - (_cool_until - _t) / 45.0
		play("cool", a20 * (1.0 - 0.6 * k), 0.9 + _rng.randf() * 0.3)
		_cool_next = _t + 0.35 + k * 5.5 * _rng.randf_range(0.5, 1.4)
	# parked and quiet: a slow creak now and then, and the beacon's chime that fades as he walks away
	if ph == "parked":
		if _t >= _creak_at:
			_creak_at = _t + _rng.randf_range(25.0, 60.0)
			if d20 < 30.0:
				play("creak", _att(d20, 12.0))
		if _t >= _beacon_at:
			_beacon_at = _t + 7.0
			if d20 > 6.0 and d20 < 140.0:
				play("beacon", pow(1.0 - d20 / 140.0, 2.0))


var _marks := {}
func _moving(k: String) -> bool:
	return _t < float(_marks.get(k, 0.0))


func _mark(k: String, secs: float) -> void:
	_marks[k] = _t + secs


# ------------------------------------------------------------------ weather
func _weather(dt: float) -> void:
	var fx = main.get("fx")
	var wx = main.get("weather")
	var cap: Node3D = main.captain
	var air: float = 1.0 if fx == null else float(fx.air)
	var indoor: bool = fx != null and fx.is_indoor(cap.global_position)
	var ship_in := _inside_ship_target() > 0.5
	var open := 1.0 if (not indoor and not ship_in and not _in_cave) else 0.0
	var wind := 0.0
	var rain := 0.0
	var storm := 0.0
	if wx != null and air > 0.0:
		wind = clampf(float(wx.wind_now) / 14.0, 0.0, 1.0)
		rain = clampf(float(wx.cur.get("rain", 0.0)), 0.0, 1.0)
		storm = float(wx.cur.get("storm", 0.0))
	elif fx != null and air > 0.0:
		wind = clampf(fx.wind.length() / 14.0, 0.0, 1.0)
		rain = fx.rain
	var shelter := 1.0 if open > 0.5 else (0.45 if ship_in else (0.12 if indoor else 0.0))
	var bed := 0.07 + 0.93 * wind * wind
	_beds["wind"]["t"] = bed * shelter * (1.0 if air > 0.0 else 0.0)
	_beds["wind"]["pitch"] = 0.85 + 0.32 * wind
	_beds["moan"]["t"] = _ridge * wind * open
	_beds["moan"]["pitch"] = 0.9 + 0.2 * wind
	_beds["rain"]["t"] = rain * (1.0 if open > 0.5 else 0.0)
	_beds["rain_hull"]["t"] = rain * (1.0 if ship_in else 0.0)
	if wx != null and air > 0.0:
		var seq: int = wx.bolt_seq
		if seq != _bolt_seq:
			if _bolt_seq != 0 or seq > 0:
				var dist: float = cap.global_position.distance_to(wx.bolt_at)
				var near := dist < 700.0
				play("thunder_near" if near else "thunder_far", _att(dist, 500.0) * (0.5 if shelter < 0.5 else 1.0), 1.0 - minf(dist / 6000.0, 0.15), clampf(dist / 343.0, 0.25, 7.0))
			_bolt_seq = seq
		if storm > 0.5 and _t >= _thunder_at:
			_thunder_at = _t + _rng.randf_range(25.0, 70.0)
			play("thunder_far", 0.5 * shelter, 0.9 + _rng.randf() * 0.2, _rng.randf_range(0.0, 2.0))


# ------------------------------------------------------------------ water, hum, caves
func _world_beds(dt: float) -> void:
	var cap: Node3D = main.captain
	_beds["lap"]["t"] = _lap * (0.55 if _inside_ship_target() > 0.5 else 1.0) * (0.0 if _in_cave else 1.0)
	_beds["hum"]["t"] = _hum * _hum
	_beds["cave_air"]["t"] = 1.0 if _in_cave else 0.0
	if _in_cave and _t >= _drip_at:
		_drip_at = _t + _rng.randf_range(1.6, 6.0)
		play("drip", _rng.randf_range(0.5, 1.0))


# ------------------------------------------------------------------ the captain: jump and landing
func _captain(dt: float) -> void:
	var cap: Node3D = main.captain
	var y := cap.global_position.y
	var vy := (y - _cap_y) / maxf(dt, 0.001) if _cap_y != 0.0 else 0.0
	_cap_y = y
	_jump_cd = maxf(0.0, _jump_cd - dt)
	if cap.mode == "world" or cap.mode == "cave":
		if vy > 3.2 and _cap_vy < 1.5 and _jump_cd <= 0.0:
			_jump_cd = 0.5
			play("grunt_jump", 1.0, 0.95 + _rng.randf() * 0.1)
		if vy < -4.0:
			_fall = minf(_fall + dt, 1.0)
		if _fall > 0.12 and vy > -1.5:
			if _jump_cd <= 0.0:
				_jump_cd = 0.5
				var fx = main.get("fx")
				var key: StringName = fx.surface_at(cap.global_position) if fx != null else &"dust"
				var kind: String = "stone" if cap.mode == "cave" else String(STEP_KIND.get(key, "dust"))
				var nm := "step_" + kind
				var hard := clampf(_fall * 3.0, 0.6, 1.6)
				play(nm, hard * 1.4, 0.8)
				play(nm, hard, 0.85, 0.04)
				if hard > 1.0:
					play("grunt_land", 1.0)
			_fall = 0.0
		elif vy > -1.5 and _fall > 0.0 and _fall <= 0.12:
			_fall = 0.0
	_cap_vy = vy


# ------------------------------------------------------------------ fights (read from Combat's own shot list)
func _combat() -> void:
	var cb = main.get("combat")
	if cb == null:
		return
	var cap: Node3D = main.captain
	var cp := cap.global_position
	var aiming: bool = cb.is_aiming()
	if aiming and not _aiming:
		play("aim", 1.0)
	_aiming = aiming
	var af = sys.get("aimfire") if sys != null else null
	if af != null:
		var r: int = af.rounds
		if _rounds >= 0 and r > _rounds:
			play("reload", 1.0)
		_rounds = r
	for sh in cb.shots:
		if sh.has("heard"):
			continue
		sh["heard"] = true
		_shot(sh, cp)


func _seg_dist(a: Vector3, b: Vector3, p: Vector3) -> float:
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var ap := Vector2(p.x - a.x, p.z - a.z)
	var l2 := maxf(ab.length_squared(), 0.0001)
	var t := clampf(ap.dot(ab) / l2, 0.0, 1.0)
	return (ab * t - ap).length()


func _shot(sh: Dictionary, cp: Vector3) -> void:
	var a: Vector3 = sh["a"]
	var b: Vector3 = sh["b"]
	var hit: bool = sh["hit"]
	var hostile: bool = sh["hostile"]
	var da := a.distance_to(cp)
	var db := b.distance_to(cp)
	if da < 40.0:
		play("shot_hostile" if hostile else "shot", _att(da, 40.0) * (1.0 if da > 2.5 else 0.85), 0.96 + _rng.randf() * 0.08)
	elif da < 160.0:
		play("shot_far", _att(da, 90.0), 0.95 + _rng.randf() * 0.1, da / 343.0)       # a fight far off: muffled, and late
	# where it lands
	var delay := maxf(da / 340.0 if da > 20.0 else 0.04, float(sh.get("fly", 0.0)))      # Version 3's rounds take a moment
	if hit:
		if db < 1.9:
			play("grunt_hit", 1.0, 0.95 + _rng.randf() * 0.1, 0.08)
			play("impact_body", 1.0, 1.0, 0.03)
		else:
			play("impact_body", _att(db, 28.0), 0.9 + _rng.randf() * 0.2, delay)
	else:
		var fx = main.get("fx")
		var key: StringName = fx.surface_at(b) if fx != null else &"dust"
		var t20 = main.get("t20")
		var nm := "impact_dirt"
		if t20 != null and b.distance_to(t20.global_position) < 8.5:
			nm = "impact_metal"
		elif key in [&"hard", &"salt", &"gravel", &"regolith"]:
			nm = "impact_rock"
		play(nm, _att(db, 28.0), 0.92 + _rng.randf() * 0.16, delay)
		if nm != "impact_dirt" and _rng.randf() < 0.35:
			play("ricochet", _att(db, 28.0), 1.0, delay + 0.05)
	# a bullet going past
	if db > 1.9 and da > 4.0:
		var close := _seg_dist(a, b, cp)
		if close < 5.0:
			play("whiz", 1.0 - close / 5.0, 0.9 + _rng.randf() * 0.2, minf(da / 400.0, 0.4))


# ------------------------------------------------------------------ the looped beds: fade up and down, switch off when quiet
func _update_beds(dt: float) -> void:
	for n in _beds:
		var b: Dictionary = _beds[n]
		var tg: float = float(b["t"]) * (BED[n]) * level
		if _muffle > 0.01 and n in INSIDE_COPY:
			tg *= 1.0 - 0.45 * _muffle
		var rate := 1.2 if n == "engine" else 0.8
		var v: float = move_toward(float(b["v"]), tg, dt * rate * maxf(BED[n], 0.1) * 2.0)
		if n == "engine":
			v = lerpf(float(b["v"]), tg, minf(dt * 3.0, 1.0))
		b["v"] = v
		var p: AudioStreamPlayer = b["p"]
		if v < 0.004 or muted:
			if p.playing:
				p.stop()
			continue
		var want: String = n + "_in" if (_muffle > 0.5 and n in INSIDE_COPY) else n
		var st := _stream(want, 0)
		if st == null:
			st = _stream(n, 0)
		if st == null:
			continue
		if not p.playing or p.stream != st:
			var pos := p.get_playback_position() if p.playing else _rng.randf() * 0.5
			p.stream = st
			p.play(pos)
		p.volume_db = linear_to_db(v)
		p.pitch_scale = clampf(float(b["pitch"]), 0.5, 2.0)
	_stats = {"engine": _beds["engine"]["v"], "wind": _beds["wind"]["v"], "rain": _beds["rain"]["v"], "lap": _beds["lap"]["v"], "hum": _beds["hum"]["v"]}


## what is sounding now, for the tests
func snapshot() -> Dictionary:
	var d := {}
	for n in _beds:
		d[n] = float(_beds[n]["v"])
	return d
