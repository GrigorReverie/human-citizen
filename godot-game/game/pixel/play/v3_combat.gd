class_name V3Combat
extends Node
## Fights, cover and sneaking, and who is on whose side (gameplay port round G7, 2026-12-20), with Version 2's rules
## (world/combat.gd, world/cover.gd, world/watcher.gd) in the pixel valley.
##
## THE SCOUR (Wren): a scavenger crew camped 150 m east of the crashed hauler, stripping it. Four of them: Vess runs
## the camp, Cobb walks the sentry beat, Tarn hauls salvage from the wreck by day, Ruk keeps the fire. They sit round
## the fire at night (looking in, so a quiet captain can get close), and only ever react to him on foot.
##
## Being seen (Version 2's Watcher + Cover): a 110 degree view, 28 m by day (14 m when he crouches), shorter at night unless his torch is on;
## standing / kneeling are seen x1.0 / x0.62; cover between him and them (the camp's crates, sheets and rubble, the
## lie of the land, trees) hides him; noise from running reaches 12 m. Notice builds while he is seen and fades when not.
## When they have noticed him:
##   - gun away (RELAXED or SNEAK) and no shots fired yet: a WARNING ("That's close enough, spacer."); closer than
##     10 m, staying, or drawing on them turns it into a fight; walking off (32 m) ends it
##   - COMBAT, or once shooting has started: they take cover behind the nearest crate and fire (Version 2: inside their
##     view and 12 m x night x how well they see him, every 1.4 s, 0.38 x seen to hit, cover blocks the line)
## His gun (Grigor 12-15: "the character shoots automatically when I aim within a 20 degree cone at an enemy"): in
## COMBAT he fires by himself at the nearest raider inside a 20 degree cone of where he faces, 12 m, every 0.9 s,
## 0.5 to hit (x0.6 moving, x0.6 when they're in cover); needs the Kestrel sidearm in his pack, 12 rounds a
## magazine, a new magazine from the pack takes 1.5 s. Standing still in COMBAT next to cover he crouches behind it.
## Three hits and a raider YIELDS (kneels, drops the gun: no death animations in this look, and Lili wanted them to
## give up); when more than half have yielded the rest give up too. SEARCH a yielded raider (ammo, credits) or LET THEM GO; they
## walk off north-east. With the camp empty, SEARCH THE CAMP once (med kit, ammo, scrap, credits) and Halden hears of
## it (standing +6). A new crew moves in three days later.
## Crew (V3Crew followers) fire by their FIRE RULE: hold fire / return fire (default) / fire at will; four hits put one
## down (kneels, stops following) until he HELPS THEM UP.
## Since 12-24 the squad fights in two pairs, one runs while the other shoots, and the Scour shift about too: see
## v3_fight_moves.gd. A round takes its time to get there and counts when it lands (v3_shot_fx.gd).
## The Scour's place among the others: V3Factions (outlaws).
##
## Interface hooks: status ("relaxed" | "sneak" | "combat", press status:<name>), cones() for the thin view cones,
## hostiles() (tap a raider -> press aim:<id>), fight() summary; shots[] for tracers + sound.

signal fight_started

const Moves := preload("res://pixel/play/v3_fight_moves.gd")      # who runs, who covers, who shoots (both sides)
const ShotFx := preload("res://pixel/play/v3_shot_fx.gd")         # flash, rounds, dust and chips

const HOME := Vector2(1185, -150)
## where the Scour are camped now. HOME, unless a job has put them somewhere else (pitch(); library jobs 12-30)
static var CAMP := HOME
const LEAVE_WAY := Vector2(235, -280)
## The distances of a fight, all in one place (Grigor 12-25: "The distance for field of view and engaging on combat is a bit
## too far"). Shots reach what an upright phone shows beside him; the raiders' eyes reach about two screens' width.
const RANGE := 12.0                 ## m anyone shoots at (was 16)
const RANGE_NIGHT := 0.72           ## the dark shortens it no further than this
const SIGHT := 28.0                 ## m a raider makes out someone upright by day (was 75)
const SIGHT_LOW := 14.0             ## ... someone crouched
const SIGHT_FLAT := 9.0             ## ... someone lying down
const EARS := 12.0                  ## m a run is heard
const DRAWN_R := 18.0               ## m a drawn gun is noticed at once
const VIEW_HALF := 55.0
const HIT_CAPTAIN := 0.38
const HIT_RAIDER := 0.10            ## a crew member's chance per round (they fire bursts since 12-24)
const HIT_CREW_BY := 0.22           ## a raider's chance per round against a crew member
const SEE_CREW := 45.0              ## m at which he and the squad make out a raider with a clear line (sees())
const SEE_SCOUT := 90.0             ## the scout sees much further (Grigor 12-25, a scout spotting most of them: "That's how I want it")
const CAP_HIT := 0.5
const CONE_HALF := 10.0
const COSTS := 1.4
const CAP_CD := 0.9
const MAG := 12
const RELOAD_S := 1.5
const RAIDER_HP := 3
const CREW_HP := 4
const BACK_AFTER_H := 72.0
const STANCE_H := [1.8, 1.1, 0.45]
const STANCE_SEEN := [1.0, 0.62, 0.36]
const STANCE_NOISE := [1.0, 0.45, 0.2]
const WARN_R := 8.0
const WARN_END := 26.0
const AWAKE_R := 320.0
## Wren: who they are, what they do, how they look (skin, hair, jacket, pants, harness)
const CREW := [
	{"id": "vess", "name": "Vess", "job": "sit", "seat": 0.4, "look": [Color(0.55, 0.40, 0.31), Color(0.16, 0.12, 0.10), Color(0.52, 0.20, 0.14), Color(0.22, 0.21, 0.20), Color(0.12, 0.10, 0.09)]},
	{"id": "cobb", "name": "Cobb", "job": "beat", "seat": 2.0, "look": [Color(0.70, 0.54, 0.42), Color(0.42, 0.33, 0.22), Color(0.40, 0.30, 0.22), Color(0.30, 0.27, 0.22), Color(0.20, 0.14, 0.10)]},
	{"id": "tarn", "name": "Tarn", "job": "haul", "seat": 3.6, "look": [Color(0.42, 0.30, 0.22), Color(0.10, 0.09, 0.08), Color(0.46, 0.34, 0.20), Color(0.18, 0.18, 0.19), Color(0.52, 0.20, 0.14)]},
	{"id": "ruk", "name": "Ruk", "job": "sit", "seat": 5.0, "look": [Color(0.62, 0.46, 0.36), Color(0.55, 0.50, 0.44), Color(0.30, 0.20, 0.17), Color(0.26, 0.24, 0.22), Color(0.12, 0.10, 0.09)]},
]
const LINES := {
	"warn": ["That's close enough, spacer. This wreck's spoken for.", "Turn round. Whatever you're after, it's ours.", "Keep walking, Halden boy."],
	"warn2": ["Last time I say it.", "One more step."],
	"calm": ["And stay gone.", "Smart."],
	"alert": ["Light him up!", "He's drawing! Down!", "Scour! On me!"],
	"lost": ["Lost him.", "He's gone to ground."],
	"yield": ["Enough! I'm done. Don't shoot.", "All right! All right. It's yours.", "I yield. Leg's gone."],
	"give_up": ["We're done. Take the junk."],
	"hit": ["Argh!", "I'm hit!"],
}
const CAMP_PROPS := [
	# [piece, offset x, offset z, scale, flip, cover radius, cover height]
	["scrap_sheet", -4.0, -3.4, 1.0, false, 1.3, 2.0],
	["scrap_sheet", -1.2, -4.6, 0.9, true, 1.2, 1.8],
	["town_crates", 5.4, -3.2, 0.9, false, 1.9, 2.2],
	["crate", 4.2, 2.4, 1.0, false, 0.7, 1.6],
	["crate", 5.4, 3.0, 0.8, true, 0.6, 1.3],
	["crate", -5.2, 2.2, 0.9, false, 0.65, 1.45],
	["rubble_pile", -7.6, -0.6, 1.0, false, 1.5, 1.4],
	["rubble_pile", 1.0, 7.4, 0.8, true, 1.2, 1.1],
]

var main: Node3D
var play: Node
var status := "relaxed"             ## relaxed | sneak | combat
var mag := MAG
var raiders: Array = []             ## {id, name, job, seat, node, cs, hp, state, notice, last, fire_cd, cover, up_t, goal, beat_i, wait, said_t, unseen, searched}
var shots: Array = []               ## [{a, b, t (s till it lands), fly (s in all), hit, hostile}] (PixelSound hears them)
var trails: Array = []              ## [{a, b, fade}]: the line a round leaves for a moment
var moves                           ## V3 fight moves: spots, pairs, bursts, call-outs
var fx                              ## the shot effects
## the plan map's running plan (or null). Asked per person: goal(n) -> Vector3/null, act(n) -> "" | cover | pin | rush |
## watch, target(n) -> raider id or "", and if it has them pace(n) -> run | walk | low, may_fire(n) -> bool
var plan = null
var cover: Array = []               ## [{pos: Vector2, r, h}]
var crew_fire := "return"
var crew_hits := {}                 ## name -> hits taken
var crew_down := {}                 ## name -> true
var crew_shot_t := {}               ## name -> clock when last shot at
var fought := false                 ## shooting has started at this camp
var cleared := false
var cleared_h := -1.0
var stash_taken := false
var looted := 0
var _built := false
var _clock := 0.0
var _cap_cd := 0.0
var _reload := 0.0
var _flash := []                    ## [[pos, t]]
var _gave_up_said := false
var _was_dead := false
var _rng := RandomNumberGenerator.new()
## round G9 (12-21, Grigor: "I got shot, but I can't shoot back"): fighting back
var target_id := ""                 ## the raider his aim is locked on
var tactic := ""                    ## the away team's fight order: "" (cover by him) | attack | flank | suppress
var supp := {}                      ## raider id -> seconds they keep their heads down
var crew_kneel := {}                ## name -> true while a crew member kneels in cover
var _tgt_t := 0.0
var _popup := 0.0                   ## he rose out of cover to fire: seen standing a moment
var aim_half := CONE_HALF           ## the interface's aim (Solo, Grigor 12-22): held steady the cone tightens to 4 deg
var aim_k := 1.0                    ## ... and the shot is truer (x0.7 just moved .. x1.4 steady)


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "Combat"
	CAMP = HOME
	_rng.seed = 7203
	moves = Moves.new(self)
	call_deferred("_build")


func hours() -> float:
	return float(play.day) * 24.0 + float(main.hour)


func _cap2() -> Vector2:
	return Vector2(main.captain.global_position.x, main.captain.global_position.z)


func _y(x: float, z: float) -> float:
	return main.ground.height_at(x, z)


# ------------------------------------------------------------------ the camp
func _build() -> void:
	if _built or not play.on("combat"):          # play_off=combat: no camp, no raiders
		return
	_built = true
	if CAMP != HOME and cleared and hours() - cleared_h > BACK_AFTER_H:
		CAMP = HOME
	main.pieces.begin_chunk("scour")
	main.pieces.add("camp_fire", Vector3(CAMP.x, _y(CAMP.x, CAMP.y), CAMP.y), 0.8)
	for pr in CAMP_PROPS:
		var at := CAMP + Vector2(pr[1], pr[2])
		main.pieces.add(pr[0], Vector3(at.x, _y(at.x, at.y), at.y), pr[3], pr[4])
		cover.append({"pos": at, "r": float(pr[5]), "h": float(pr[6]), "id": pr[0]})
		var r: float = float(pr[5]) * 0.8
		_solids.append(Rect2(at.x - r, at.y - r * 0.6, r * 2.0, r * 1.2))
	main.scatter.solids.append_array(_solids)
	main.pieces.end_chunk()
	if fx == null:
		fx = ShotFx.new()
		add_child(fx)
		fx.setup(main)
	_fire_fx()
	if cleared and hours() - cleared_h > BACK_AFTER_H:
		cleared = false
		stash_taken = false
	if not cleared:
		_spawn()
		if not _saved_raiders.is_empty():
			_apply_saved_raiders()


var _solids: Array = []
## The Scour pack up and camp somewhere else: any place can be raided ("clear" jobs, V3JobRun). Only while nobody is near
## enough to see either camp. HOME puts them back by the wreck.
func pitch(at: Vector2) -> void:
	if at == CAMP and not cleared:
		return
	for r in _solids:
		main.scatter.solids.erase(r)
	_solids = []
	cover.clear()
	for pf in _fx:
		pf.queue_free()
	_fx.clear()
	main.pieces.drop_chunk("scour")
	CAMP = at
	cleared = false
	stash_taken = false
	_saved_raiders = {}
	_built = false
	_build()
	main._hf_added = true


func _spawn() -> void:
	for r in raiders:
		(r["node"] as Node3D).queue_free()
	raiders.clear()
	fought = false
	_gave_up_said = false
	for c in CREW:
		var n := Node3D.new()
		n.name = "Raider_" + c["name"]
		add_child(n)
		var cs := CaptainSprite.new()
		cs.ghost_on = false
		cs.camera = main.rig.camera
		n.add_child(cs)
		var names := ["look_skin", "look_hair", "look_jacket", "look_pants", "look_harness"]
		for i in 5:
			var col: Color = c["look"][i]
			cs._mat.set_shader_parameter(names[i], Vector4(col.r, col.g, col.b, 1.0))
		var r := {"id": c["id"], "name": c["name"], "job": c["job"], "seat": c["seat"], "node": n, "cs": cs, "hp": RAIDER_HP,
			"state": "calm", "notice": 0.0, "last": Vector3.ZERO, "fire_cd": 0.0, "cover": null, "up_t": 0.0, "goal": Vector2.ZERO,
			"beat_i": 0, "wait": _rng.randf_range(1.0, 5.0), "said_t": -99.0, "unseen": 0.0, "searched": false, "warned": 0.0}
		var at := _post(r)
		n.position = Vector3(at.x, _y(at.x, at.y), at.y)
		r["goal"] = at
		raiders.append(r)


## where each one spends calm time: the seat by the fire, the sentry beat, the wreck and back
func _seat(r: Dictionary) -> Vector2:
	return CAMP + Vector2(cos(float(r["seat"])), sin(float(r["seat"]))) * 2.3


func _night() -> bool:
	var h: float = main.hour
	return h >= 20.0 or h < 5.5


func _post(r: Dictionary) -> Vector2:
	match r["job"]:
		"beat":
			var a := float(r["beat_i"]) * TAU / 5.0 + 0.3
			return CAMP + Vector2(cos(a), sin(a)) * 15.0
		"haul":
			if not _night() and CAMP == HOME:
				return ValleyMap.WRECK + Vector2(14, 14) if int(r["beat_i"]) % 2 == 0 else CAMP + Vector2(3, -1)      # open ground by the loose wreck pieces
	return _seat(r)


func alive() -> Array:
	return raiders.filter(func(r): return r["state"] in ["calm", "warn", "alert"])


## the Scour's fire: small flames and a thin smoke column (a world trail: you see the smoke before the camp)
var _fx: Array = []
func _fire_fx() -> void:
	var cy := _y(CAMP.x, CAMP.y)
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for j in 16:
		for i in 16:
			var dd := Vector2(i - 7.5, j - 7.5).length() / 7.5
			img.set_pixel(i, j, Color(1, 1, 1, clampf(1.0 - dd, 0.0, 1.0) * 0.8))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	for kind in ["flame", "smoke"]:
		var pf := CPUParticles3D.new()
		pf.position = Vector3(CAMP.x, cy + (0.15 if kind == "flame" else 1.0), CAMP.y)
		pf.amount = 18 if kind == "flame" else 20
		pf.lifetime = 0.7 if kind == "flame" else 9.0
		pf.preprocess = pf.lifetime
		pf.direction = Vector3(0, 1, 0)
		pf.spread = 15.0
		pf.gravity = Vector3(0.35, 0.9, -0.15) if kind == "smoke" else Vector3(0, 1.5, 0)
		pf.initial_velocity_min = 0.6
		pf.initial_velocity_max = 1.2 if kind == "flame" else 1.0
		pf.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		pf.emission_sphere_radius = 0.18
		var pq := QuadMesh.new()
		pq.size = Vector2(0.45, 0.6) if kind == "flame" else Vector2(1.8, 1.8)
		pq.material = m
		pf.mesh = pq
		var pg := Gradient.new()
		if kind == "flame":
			pg.set_color(0, Color(1.0, 0.92, 0.55, 1.0))
			pg.add_point(0.4, Color(1.0, 0.55, 0.15, 0.9))
			pg.set_color(pg.get_point_count() - 1, Color(0.8, 0.2, 0.05, 0.0))
		else:
			pg.set_color(0, Color(0.42, 0.40, 0.38, 0.0))
			pg.add_point(0.15, Color(0.50, 0.48, 0.46, 0.4))
			pg.set_color(pg.get_point_count() - 1, Color(0.62, 0.60, 0.58, 0.0))
		pf.color_ramp = pg
		add_child(pf)
		_fx.append(pf)


# ------------------------------------------------------------------ being seen (Version 2's Cover.evaluate)
func range_k() -> float:
	var k := 1.0 - 0.45 * float(main.night)
	var stm = main.get("storm")
	return k * stm.sight_k() if stm != null else k      # a sandstorm: nobody sees far, either side


## m anyone shoots at right now
func fire_range() -> float:
	return RANGE * maxf(range_k(), RANGE_NIGHT)


## m a raider's eyes reach by day for someone in this stance
func sight_for(st: int) -> float:
	return [SIGHT, SIGHT_LOW, SIGHT_FLAT][clampi(st, 0, 2)]


func torch_on() -> bool:
	var l = main.get("lights")
	if l == null or l.torch == null:
		return false
	return bool(l.torch.on) and not bool(main.get("torch_off"))


func captain_stance() -> int:
	return int(play.stance())


var _cap_v := 0.0
var _cap_last := Vector3.ZERO


## how well an observer at `obs` sees someone at `pos` in stance `st` moving at `speed`: seen 0..1, hide, noise, sight
func evaluate(pos: Vector3, st: int, speed: float, obs: Vector3) -> Dictionary:
	var sh: float = STANCE_H[st]
	var to_obs := Vector2(obs.x - pos.x, obs.z - pos.z).normalized()
	var behind := 0.0
	for c in _cov(Vector2(pos.x, pos.z), 7.0):
		var rel: Vector2 = c["pos"] - Vector2(pos.x, pos.z)
		if rel.length() > 6.0:
			continue
		var along := rel.dot(to_obs)
		if along <= 0.0 or along > float(c["r"]) + 3.0:
			continue
		var side := absf(rel.x * to_obs.y - rel.y * to_obs.x)
		if side < float(c["r"]):
			behind = maxf(behind, clampf(float(c["h"]) / sh, 0.0, 1.0) * 0.97)
	var k: Color = main.ground.kinds_at(pos.x, pos.z)
	var c_in := clampf(k.r, 0.0, 1.0) * (0.75 if st > 0 else 0.45)
	if play.props != null:
		c_in = maxf(c_in, play.props.brush_hide(Vector2(pos.x, pos.z), st))      # crouched in a bush
	var hide := 1.0 - (1.0 - c_in) * (1.0 - behind)
	var sight := range_k()
	if torch_on() and pos.distance_to(main.captain.global_position) < 0.5:
		sight = maxf(sight, 1.0)            # his own torch shows him at night
	var seen: float = STANCE_SEEN[st] * (1.0 - hide) * sight
	if k.g > 0.45:
		seen *= 0.5                          # swimming: a head and shoulders
	seen = clampf(seen, 0.03, 1.0)
	var noise: float = clampf(speed / 4.2, 0.0, 1.0) * STANCE_NOISE[st]
	if k.g > 0.06:
		noise = maxf(noise, clampf(speed / 1.2, 0.0, 1.0) * 0.6)
	return {"seen": seen, "hide": hide, "behind": behind, "noise": noise, "sight": sight}


func in_view(from: Vector3, fwd: Vector2, to: Vector3, reach: float, half := VIEW_HALF) -> bool:
	var d := Vector2(to.x - from.x, to.z - from.z)
	if d.length() > reach or d.length() < 0.3:
		return false
	return absf(rad_to_deg(fwd.angle_to(d))) <= half


## is the line from an eye at `a` to a body of stance height `th` at `b` cut by cover or by the land?
func blocked(a: Vector3, b: Vector3, th: float) -> bool:
	var bt := b + Vector3(0, th * 0.8, 0)
	var flat_ab := Vector2(b.x - a.x, b.z - a.z)
	var L := flat_ab.length()
	if L < 0.5:
		return false
	var line := cover.duplicate()
	if play.props != null:
		line.append_array(play.props.cover_along(Vector2(a.x, a.z), Vector2(b.x, b.z)))
	for c in line:
		var cp: Vector2 = c["pos"]
		var ap := cp - Vector2(a.x, a.z)
		var t := clampf(ap.dot(flat_ab) / (L * L), 0.0, 1.0)
		if t <= 0.02 or t >= 0.98:
			continue
		var closest := Vector2(a.x, a.z) + flat_ab * t
		if closest.distance_to(cp) < float(c["r"]) * 0.85:
			var line_h: float = lerpf(a.y, bt.y, t) - _y(cp.x, cp.y)
			if line_h < float(c["h"]):
				return true
	for i in range(1, 8):
		var t := float(i) / 8.0
		var q := a.lerp(bt, t)
		if _y(q.x, q.z) > q.y + 0.2:
			return true
	return false


func _fwd(r: Dictionary) -> Vector2:
	return (r["cs"] as CaptainSprite).facing


func _stance_of(r: Dictionary) -> int:
	if r["state"] == "yield":
		return 1
	if r["state"] == "alert" and r["cover"] != null and r["up_t"] <= 0.0:
		var cv: Vector2 = r["cover"]
		if Vector2(r["node"].position.x, r["node"].position.z).distance_to(cv) < (moves.LOW_IN if float(r.get("spd", 0.0)) > 0.0 and float(r["spd"]) < 3.0 else 0.9):
			return 1
	if r["job"] == "sit" and r["state"] == "calm":
		var p: Vector2 = Vector2(r["node"].position.x, r["node"].position.z)
		if p.distance_to(_seat(r)) < 0.8:
			return 1
	return 0


# ------------------------------------------------------------------ the frame
## Far from the camp with nothing going on it rests: four looks a second are plenty, and a flight over the forest gets the
## time back (12-24). Anything near or in the air wakes it in the same frame.
const NAP_R := AWAKE_R + 100.0
const NAP_S := 0.25
var _nap := 0.0                     ## s slept since the last look

func _process(delta: float) -> void:
	if main == null or not _built:
		return
	if _quiet():
		_nap += delta
		if _nap >= NAP_S:
			var d := _nap
			_nap = 0.0
			_frame(d, d)
		return
	var slept := _nap + delta
	_nap = 0.0
	_frame(delta, slept)


func _quiet() -> bool:
	if plan != null or _reload > 0.0 or _cap_cd > 0.0 or _popup > 0.0 or not (shots.is_empty() and trails.is_empty() and _flash.is_empty() and supp.is_empty()):
		return false
	var cap: Node3D = main.captain
	if cap.visible and (status == "combat" or _off_camp(cap) < NAP_R):
		return false
	var eye: Node3D = main.rig.target                 # in the ship or the rover: what the view follows
	if eye != null and _off_camp(eye) < NAP_R:
		return false
	if fx != null and fx.busy():
		return false
	if fought:                                        # (before the first shot, nobody at the camp moves when he is this far off)
		for r in raiders:
			if r["state"] == "warn" or r["state"] == "alert":
				return false
	return true


## is he (or what he rides in) within r of the camp
func near_camp(r: float) -> bool:
	return _off_camp(main.captain if main.captain.visible else main.rig.target) < r


func _off_camp(n: Node3D) -> float:
	var p := n.global_position
	return Vector2(p.x - CAMP.x, p.z - CAMP.y).length()


## delta: how far things move on; since: how long ago the last look was (longer on waking up)
func _frame(delta: float, since: float) -> void:
	_clock += since
	var cp: Vector3 = main.captain.global_position
	_cap_v = Vector2(cp.x - _cap_last.x, cp.z - _cap_last.z).length() / maxf(since, 0.001)
	_cap_last = cp
	_cap_cd = maxf(0.0, _cap_cd - delta)
	_popup = maxf(0.0, _popup - delta)
	for k in supp.keys():
		supp[k] = float(supp[k]) - delta
		if float(supp[k]) <= 0.0:
			supp.erase(k)
	_tgt_t -= delta
	if _tgt_t <= 0.0:
		_tgt_t = 0.25
		_pick_target()
	if _reload > 0.0:
		_reload -= delta
		if _reload <= 0.0:
			mag = MAG
			play.note("Fresh magazine.")
	for i in range(trails.size() - 1, -1, -1):
		trails[i]["fade"] -= delta
		if trails[i]["fade"] <= 0.0:
			trails.remove_at(i)
	for i in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[i]
		s["t"] -= delta
		if s["t"] <= 0.0:
			shots.remove_at(i)
			_lands(s)
	for i in range(_flash.size() - 1, -1, -1):
		_flash[i][1] -= delta
		if _flash[i][1] <= 0.0:
			_flash.remove_at(i)
	if fx != null:
		fx.frame(delta, shots, trails, float(WeaponBook.KINDS[SIDEARM]["flash"]))
	_arm(delta)
	_fight_view(delta)
	var body = play.get("body")
	var dead: bool = body != null and body.dead
	if dead and not _was_dead:
		_reset_after_death()
	_was_dead = dead
	for pf in _fx:
		(pf as CPUParticles3D).emitting = not cleared
	if cleared:
		if hours() - cleared_h > BACK_AFTER_H:
			if CAMP != HOME:
				if not near_camp(NAP_R):
					pitch(HOME)
				return
			cleared = false
			stash_taken = false
			_spawn()
		return
	var near := Vector2(cp.x, cp.z).distance_to(CAMP) < AWAKE_R or fought
	for r in raiders:
		(r["node"] as Node3D).visible = Vector2(cp.x, cp.z).distance_to(CAMP) < AWAKE_R + 80.0 and r["state"] != "gone"
		if near and r["state"] != "gone":
			_raider(r, delta)
	if near:
		_auto_fire()
		moves.frame(delta)
		moves.shoot(delta)
		_morale()
	_crew_down_tick()


# ------------------------------------------------------------------ the fight view
## Grigor 12-24: "When the phone is on vertical, it's hard to see to the side where the enemy is." In a fight the view leans
## so he and the ones shooting at them are both on screen, as far as it takes and no further (sideways the screen is wide:
## it barely moves), and widens a little when they are on both sides. No arrows. His own two-finger look always wins.
const VIEW_R := 24.0                ## m: an enemy further off than this does not pull the view
const EDGE := 3.2                   ## m kept free between a person and the screen's edge
const WIDEST := 1.3                 ## x the normal view at most
var _view_t := 0.0
var _view_off := 0.0                ## s since the last enemy worth looking at

func _fight_view(delta: float) -> void:
	var rig = main.rig
	_view_t -= delta
	if _view_t > 0.0:
		return
	_view_t = 0.2
	var on: bool = status == "combat" and main.captain.visible and not play.body.dead and rig.target == main.captain and in_fight()
	var x: Vector3 = rig.camera.global_basis.x
	var across := Vector2(x.x, x.z).normalized()
	var ahead := Vector2(across.y, -across.x)                     # up the screen, on the ground
	var vp: Vector2 = main.get_viewport().get_visible_rect().size
	var half: float = rig.size * vp.x / maxf(vp.y, 1.0) * 0.5
	var lo := 0.0
	var hi := 0.0
	var up := 0.0
	var n := 0
	if on:
		for r in alive():
			var d: Vector2 = Vector2((r["node"] as Node3D).position.x, (r["node"] as Node3D).position.z) - _cap2()
			if r["state"] != "alert" or d.length() > VIEW_R:
				continue
			lo = minf(lo, d.dot(across))
			hi = maxf(hi, d.dot(across))
			up += d.dot(ahead)
			n += 1
	if n == 0:
		_view_off += 0.2
		if _view_off > 1.6:
			rig.fight_lean = Vector3.ZERO
			rig.fight_wide = 1.0
		return
	_view_off = 0.0
	# then his own people who are in it, as far as there is room left without losing an enemy
	var spare := maxf(0.0, 2.0 * (half * WIDEST - EDGE) - (hi - lo))
	var cl := lo
	var ch := hi
	for nm in _crew_out():
		if foe_of(nm) != "" and not moves.medic(nm):
			var cd: float = (Vector2(play.crew.node_of(nm).global_position.x, play.crew.node_of(nm).global_position.z) - _cap2()).dot(across)
			cl = minf(cl, cd)
			ch = maxf(ch, cd)
	var ask := (lo - cl) + (ch - hi)
	if ask > 0.01:
		var k := minf(1.0, spare / ask)
		lo -= (lo - cl) * k
		hi += (ch - hi) * k
	var need := (hi - lo) * 0.5 + EDGE
	var wide := clampf(need / maxf(half, 0.1), 1.0, WIDEST)
	var mid := (lo + hi) * 0.5
	var room := maxf(half * wide - EDGE, 0.0)
	mid = clampf(mid, -room, room)                                # he never leaves the screen
	mid *= clampf(maxf(-lo, hi) * 1.5 / maxf(half, 0.1), 0.0, 1.0)
	var go := across * mid + ahead * clampf(up / n * 0.35, -5.0, 5.0)
	var was := Vector2(rig.fight_lean.x, rig.fight_lean.z)
	if was.distance_to(go) > 1.0 or was == Vector2.ZERO:          # small shifts of theirs don't move the picture
		rig.fight_lean = Vector3(go.x, 0.0, go.y) if go.length() > 0.02 else Vector3(0.02, 0.0, 0.0)
	if absf(rig.fight_wide - wide) > 0.04:
		rig.fight_wide = wide


func _reset_after_death() -> void:
	for r in raiders:
		if r["state"] in ["warn", "alert"]:
			r["state"] = "calm"
			r["notice"] = 0.0
			r["cover"] = null
			r["hp"] = RAIDER_HP
			r.erase("spot")
	fought = false
	shots.clear()
	trails.clear()


func _say(r: Dictionary, key: String, force := false) -> void:
	if not force and _clock - float(r["said_t"]) < 5.0:
		return
	var ls: Array = LINES[key]
	r_line(r, ls[_rng.randi() % ls.size()])


func r_line(r: Dictionary, t: String) -> void:
	r["said_t"] = _clock
	var ppl = play.get("people")
	if ppl != null:
		ppl.log.append([r["name"], t])
	play.said.emit(r["node"], r["name"], t)


func _raider(r: Dictionary, delta: float) -> void:
	var n: Node3D = r["node"]
	var cs: CaptainSprite = r["cs"]
	var cap: Node3D = main.captain
	var p2 := Vector2(n.position.x, n.position.z)
	var st: String = r["state"]
	r["fire_cd"] = float(r["fire_cd"]) - delta
	r["up_t"] = maxf(0.0, float(r["up_t"]) - delta)
	var speed := 0.0
	var stance := 0
	if play.on("moves") and play.moves.holds(cs):
		n.position.y = _y(n.position.x, n.position.z)
		cs.drive(delta, 0.0, 0)          # knocked down, or sliding: up again first
		return
	if st == "yield":
		cs.drive(delta, 0.0, 1)
		var dcap := p2.distance_to(_cap2())
		if dcap > 45.0 or not cap.visible:
			r["wait"] = float(r["wait"]) - delta
			if float(r["wait"]) <= 0.0:
				r["state"] = "leave"
		return
	if st == "leave":
		var d := (CAMP + LEAVE_WAY) - p2
		if d.length() < 3.0 or p2.distance_to(CAMP) > 110.0:
			r["state"] = "gone"
			n.visible = false
			_check_cleared()
			return
		_move(r, d.normalized(), 1.7, delta, (CAMP + LEAVE_WAY))
		cs.drive(delta, _pace(r, 1.7), 0)
		return
	# --- noticing him (Version 2's Watcher): only the captain on foot, never the ship or the rover
	var cp: Vector3 = cap.global_position
	var to := Vector2(cp.x - p2.x, cp.z - p2.y)
	var dist := to.length()
	var fwd := _fwd(r)
	var rate := 0.0
	var seen_now := false
	if cap.visible and not (play.get("body") != null and play.body.dead):
		var c := evaluate(cp, captain_stance(), _cap_v, n.position)
		var range_now: float = sight_for(captain_stance()) * float(c["sight"]) * (1.15 if torch_on() and main.night > 0.3 else 1.0)
		if fwd.dot(to.normalized()) > 0.5 and dist < range_now and not blocked(n.position + Vector3(0, 1.6, 0), cp, STANCE_H[captain_stance()]):
			var sig: float = float(c["seen"]) * (1.0 - dist / range_now)
			if sig > 0.06:
				rate += sig * 1.8
				seen_now = true
		if dist < float(c["noise"]) * EARS * (float(main.storm.ears_k()) if main.get("storm") != null else 1.0):      # rain covers his steps
			rate += 0.6
			seen_now = true
		if status == "combat" and dist < DRAWN_R and seen_now:
			rate += 0.8                     # a drawn gun is noticed fast
	if rate < 0.02 and plan != null:
		var spy := _plan_noticed(r)
		if not spy.is_empty():
			rate = float(spy["rate"])
			cp = spy["at"]
			if float(r["notice"]) + rate * delta >= 1.0 and r["state"] in ["calm", "warn"]:
				r["last"] = cp
				_alert(r)                       # armed people closing in on the camp: no warning for those
	# what he and Ruk settled in town (V3Story): an arrangement holds until he draws; a bad bluff costs the warning
	var mood := String(play.story.scour()) if play.get("story") != null and not fought else ""
	if mood == "pact" and status != "combat":
		rate = 0.0
	elif mood == "wary":
		rate *= 0.7
	if rate > 0.02:
		r["notice"] = minf(1.3, float(r["notice"]) + rate * delta)
		r["last"] = cp
		r["unseen"] = 0.0
	else:
		r["notice"] = maxf(0.0, float(r["notice"]) - delta * 0.1)
		r["unseen"] = float(r["unseen"]) + delta
	# --- state
	if st == "calm" and float(r["notice"]) >= 1.0:
		if fought or status == "combat" or mood == "angry":
			_alert(r)
		else:
			r["state"] = "warn"
			r["warned"] = 0.0
			_say(r, "warn", true)
	elif st == "warn":
		r["warned"] = float(r["warned"]) + delta
		if status == "combat" or dist < WARN_R or fought:
			_alert(r)
		elif dist > WARN_END or not cap.visible:
			r["state"] = "calm"
			r["notice"] = 0.4
			_say(r, "calm", true)
		elif float(r["warned"]) > 7.0 and dist < 16.0:
			r["warned"] = -6.0
			_say(r, "warn2", true)
	elif st == "alert" and float(r["unseen"]) > 40.0:
		r["state"] = "calm"
		r["notice"] = 0.0
		r["cover"] = null
		_say(r, "lost", true)
	st = r["state"]
	match st:
		"calm":
			var goal := _post(r)
			if r.has("look"):                    # he heard a scan (V3Scan): over there, a look round, and back
				r["look"]["left"] = float(r["look"]["left"]) - delta
				if p2.distance_to(r["look"]["at"]) < 4.0:
					r["look"]["t"] = float(r["look"]["t"]) - delta
					cs.facing = cs.facing.rotated(sin(float(r["look"]["t"]) * 1.3) * delta * 1.2)
					goal = p2
				else:
					goal = r["look"]["at"]
				if float(r["look"]["t"]) <= 0.0 or float(r["look"]["left"]) <= 0.0:
					r.erase("look")
			var d := goal - p2
			if d.length() > 0.6:
				speed = 1.5
				_move(r, d.normalized(), speed, delta, goal)
			else:
				r["wait"] = float(r["wait"]) - delta
				if r.has("look"):
					pass
				elif r["job"] == "sit":
					cs.facing = (CAMP - p2).normalized() if p2.distance_to(CAMP) > 0.3 else cs.facing
				elif r["job"] == "haul" and not _night() and p2.distance_to(ValleyMap.WRECK) < 40.0:
					stance = 1                   # stripping the wreck
				if float(r["wait"]) <= 0.0:
					r["beat_i"] = int(r["beat_i"]) + 1
					r["wait"] = _rng.randf_range(4.0, 9.0) if r["job"] == "beat" else _rng.randf_range(10.0, 18.0)
					if r["job"] == "beat":
						var a := float(r["beat_i"]) * TAU / 5.0 + 0.3
						cs.facing = Vector2(cos(a), sin(a))
			stance = maxi(stance, _stance_of(r))
			if float(r["notice"]) > 0.35 and dist > 0.5:
				cs.facing = cs.facing.slerp(to.normalized(), minf(1.0, 2.0 * delta))     # suspicious: looks his way
		"warn":
			if dist > 0.5:
				cs.facing = to.normalized()
		"alert":
			_fight(r, delta)
			speed = float(r.get("spd", 0.0))
			stance = _stance_of(r)
	if play.on("surface"):
		n.position = play.surface.swept(n.position, speed > 0.05, delta)        # the current takes them too
	n.position.y = _y(n.position.x, n.position.z)
	if main.get("plants") != null:              # raiders brush through grass and bushes like everybody (12-30)
		main.plants.walker("raider_" + str(r.get("id", n.get_instance_id())), Vector2(n.position.x, n.position.z))
	cs.drive(delta, _pace(r, speed), stance)


## what water, mud, a bank or a wound leaves of a raider's speed (the captain's own rules)
func _pace(r: Dictionary, v: float) -> float:
	if play.on("surface"):
		v = play.surface.slowed((r["node"] as Node3D).position, v)
	return play.moves.slowed(r["cs"], v) if play.on("moves") else v


func _move(r: Dictionary, dir: Vector2, spd: float, delta: float, to := Vector2.INF) -> bool:
	var n: Node3D = r["node"]
	var swims := false
	spd = _pace(r, spd)
	if play.on("surface"):
		# after him into deep water while they are on to him, and out of it again wherever they are
		swims = swimming(r["cs"]) or r["state"] == "alert" and play.surface.swam_t < 20.0
	main.walker().swim = swims
	if to != Vector2.INF and Vector2(n.position.x, n.position.z).distance_to(to) > 1.5:
		# the shared way-finder (pixel/play/v3_walk.gd, Grigor 12-25 20:18Z): round rocks and walls, planned ahead
		var aim: Vector3 = main.walker().steer("raider_" + str(r.get("id", n.get_instance_id())), n.position, Vector3(to.x, n.position.y, to.y), delta)
		var ad := Vector2(aim.x - n.position.x, aim.z - n.position.z)
		if ad.length() > 0.05:
			dir = ad.normalized()
	main.walker().swim = false
	for turn in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var dd := dir.rotated(turn)
		var np := n.position + Vector3(dd.x, 0, dd.y) * spd * delta
		if not main._solid(np) and (swims or main.ground.kinds_at(np.x, np.z).g < V3Surface.DEEP_G):
			n.position = np
			if main.get("trail") != null:                # raiders leave prints and kick up dust like anyone
				main.trail.feet("raider_" + str(n.get_instance_id()), np, np.y, n.visible)
			(r["cs"] as CaptainSprite).facing = dd
			return true
	return false


func _alert(r: Dictionary) -> void:
	if r["state"] != "alert":
		r["state"] = "alert"
		r["notice"] = maxf(float(r["notice"]), 1.0)
		r["unseen"] = 0.0
		_say(r, "alert", true)
	if not fought:
		fought = true
		fight_started.emit()
		play.note("The Scour are shooting.")
	# a shout carries round the camp
	for o in raiders:
		if o != r and o["state"] in ["calm", "warn"] and (o["node"] as Node3D).position.distance_to((r["node"] as Node3D).position) < 45.0:
			o["state"] = "alert"
			o["notice"] = 1.0
			o["last"] = r["last"]
			o["unseen"] = 0.0


## alert: shift from cover to cover and shoot bursts at whoever is nearest (V3 fight moves)
func _fight(r: Dictionary, delta: float) -> void:
	moves.raider(r, delta)


## nobody shoots while they swim: both hands are busy
func swimming(cs) -> bool:
	return cs is CaptainSprite and play.on("surface") and bool(play.surface.of(cs)["swim"])


## one round from a raider at m (Moves.mark: who, node, k = chance)
func raider_shot(r: Dictionary, m: Dictionary) -> void:
	var cs: CaptainSprite = r["cs"]
	var node: Node3D = m["node"]
	if not is_instance_valid(node) or swimming(cs):
		return
	_draw_on_fire()
	r["fired_t"] = _clock
	var nm: String = m["who"]
	crew_shot_t[nm] = _clock
	var hit := _rng.randf() < float(m["k"])
	if nm == "_cap" and hit:              # a burst never lands twice on him: he gets a moment to move
		hit = _clock - _cap_hit_t > MERCY
		if hit:
			_cap_hit_t = _clock
	var s := _shot(_barrel(cs, float(r["spd"]) == 0.0), node, hit, true, moves.men.get(nm, {}).get("cov", Vector2.INF) if crew_kneel.has(nm) else Vector2.INF)
	s["who"] = nm
	cs.gun_fire()


const MERCY := 1.5                  ## s after a hit on him in which nothing else hits him
var _cap_hit_t := -99.0
func _cap_hit(dir: Vector3) -> void:
	if play.body.dead:
		return
	play.body.damage(0.3, "shot by the Scour", &"bleed")
	main.cs.jolt(Vector2(dir.x, dir.z))
	if main.cs.has_move("flinch"):
		main.cs.flinch()
	play.note("You're hit.")


func _crew_hit(nm: String, dir: Vector3) -> void:
	if crew_down.has(nm):
		return
	var cs = play.crew.members()[nm].get("cs")
	if cs is CaptainSprite:
		cs.jolt(Vector2(dir.x, dir.z))
		cs.flinch()
		if play.on("moves"):
			play.moves.hit(cs)            # they limp or hold the arm until someone patches it, as he does
	crew_hits[nm] = int(crew_hits.get(nm, 0)) + 1
	if int(crew_hits[nm]) >= CREW_HP:
		_crew_goes_down(nm)
	else:
		play.crew._say(nm, "I'm hit!")


## a round gets there: what it does is decided when it leaves, it counts when it lands
func _lands(s: Dictionary) -> void:
	var a: Vector3 = s["a"]
	var b: Vector3 = s["b"]
	var dir := (b - a).normalized()
	trails.append({"a": a, "b": b, "fade": ShotFx.TRAIL_S})
	if fx != null:
		fx.landed(b, dir, s["what"])
	if s["hostile"]:
		if s["hit"] and s["who"] == "_cap":
			_cap_hit(dir)
		elif s["hit"]:
			_crew_hit(s["who"], dir)
		return
	var r := _raider_by(s["who"])
	if r.is_empty() or not (r["state"] in ["calm", "warn", "alert"]):
		return
	supp[r["id"]] = maxf(float(supp.get(r["id"], 0.0)), float(s["pin"]))
	r["last"] = s["from"]
	r["hurt_by"] = s["by"]
	_alert(r)
	if s["hit"]:
		_hit_raider(r, dir)
		if s["by"] != "_cap":
			moves.hit_call(s["by"])


func _cover_spot(from: Vector2, foe: Vector2) -> Variant:
	var best: Variant = null
	var bd := 12.0
	for c in _cov(from, 12.0):
		var cp: Vector2 = c["pos"]
		var away := (cp - foe).normalized()
		var spot := cp + away * (float(c["r"]) + 0.6)
		var d := spot.distance_to(from)
		if d < bd and float(c["h"]) >= 1.1:
			bd = d
			best = spot
	return best


## a round leaves a for the person at `node`. A miss goes past them into the ground, or into the cover they are behind
func _shot(a: Vector3, node: Node3D, hit: bool, hostile: bool, cov := Vector2.INF) -> Dictionary:
	var b := node.global_position + Vector3(0, 1.0, 0)
	var what := "body"
	if not hit:
		what = "ground"
		var flat := Vector2(b.x - a.x, b.z - a.z)
		if cov != Vector2.INF and _rng.randf() < 0.6 and Moves.shields(Vector2(b.x, b.z), cov, Vector2(a.x, a.z)):
			var e := _cover_at(cov)
			var face: Vector2 = cov - flat.normalized() * float(e.get("r", 0.6)) * 0.8 + flat.normalized().orthogonal() * _rng.randf_range(-0.4, 0.4)
			b = Vector3(face.x, _y(face.x, face.y) + _rng.randf_range(0.35, maxf(0.5, float(e.get("h", 1.0)) * 0.8)), face.y)
			what = {"crates": "wood", "logs": "wood", "trees": "wood", "sheets": "metal", "barrels": "metal", "tank": "metal", "wreck": "metal"}.get(
				moves._word(String(e.get("fkey", e.get("id", "")))), "rock")
		else:
			var past := flat.normalized()
			var q := Vector2(b.x, b.z) + past.orthogonal() * _rng.randf_range(0.4, 1.4) * (1.0 if _rng.randf() < 0.5 else -1.0) + past * _rng.randf_range(0.6, 4.0)
			b = Vector3(q.x, _y(q.x, q.y) + 0.05, q.y)
	var fly: float = ShotFx.fly_time(a, b)
	var s := {"a": a, "b": b, "t": fly, "fly": fly, "hit": hit, "hostile": hostile, "seed": randf(), "what": what, "who": "", "by": "", "pin": 0.0,
		"from": Vector3.ZERO}
	shots.append(s)
	if main.get("fauna") != null:
		main.fauna.scare(Vector2(a.x, a.z), 75.0)       # (a shot clears the land round it)
	_flash.append([a, 0.1])
	if fx != null:
		fx.fired(a, (b - a).normalized())
	return s


## a round from the rover's turret (pixel/rover/outrider.gd), along dir: at the raider nearest that line within reach, or
## into the land out there
func rover_shot(a: Vector3, dir: Vector2, reach: float, half: float) -> Dictionary:
	var best: Dictionary = {}
	var ba := half
	for r in alive():
		if not (r["state"] in ["calm", "warn", "alert"]):
			continue
		var n: Node3D = r["node"]
		var flat := Vector2(n.position.x - a.x, n.position.z - a.z)
		if flat.length() > reach or flat.length() < 2.0 or blocked(a, n.position, STANCE_H[_stance_of(r)]):
			continue
		var ang := absf(rad_to_deg(dir.angle_to(flat)))
		if ang < ba:
			ba = ang
			best = r
	if not best.is_empty():
		var low := _stance_of(best) == 1
		var s := _shot(a, best["node"], _rng.randf() < 0.34 * _hard_to_hit(best, low), false, best["cov"] if low and best.has("cov") else Vector2.INF)
		s["who"] = best["id"]
		s["by"] = "_cap"
		s["from"] = Vector3(a.x, _y(a.x, a.z), a.z)
		s["pin"] = 2.0
		return s
	# nobody there: the round comes down on the land, or on the rising ground before it
	var side := dir.orthogonal() * _rng.randf_range(-0.9, 0.9)
	var b := a
	for i in range(1, 25):
		var k := float(i) / 24.0
		var q := Vector2(a.x, a.z) + dir * reach * k + side * k
		b = Vector3(q.x, lerpf(a.y, _y(q.x, q.y), k), q.y)
		if b.y <= _y(q.x, q.y) + 0.05:
			b.y = _y(q.x, q.y) + 0.05
			break
	var fly: float = ShotFx.fly_time(a, b)
	var m := {"a": a, "b": b, "t": fly, "fly": fly, "hit": false, "hostile": false, "seed": randf(), "what": "ground", "who": "", "by": "_cap", "pin": 0.0, "from": Vector3.ZERO}
	shots.append(m)
	_flash.append([a, 0.1])
	if fx != null:
		fx.fired(a, (b - a).normalized())
	return m


func _cover_at(p: Vector2) -> Dictionary:
	for e in _cov(p, 1.5):
		if (e["pos"] as Vector2).distance_to(p) < 0.05:
			return e
	return {}


# ------------------------------------------------------------------ weapons in people's hands and holsters
const SIDEARM := "kestrel"           ## what the crew and the Scour carry today (WeaponBook)
var _near_t := 0.0

## who carries what, who has it out: CaptainSprite draws the holster, the draw, the hold, the kick and the reload
func _arm(delta: float) -> void:
	var cs: CaptainSprite = main.cs
	cs.weapon = SIDEARM if has_gun() else ""
	cs.drawn = gun_ready()
	cs.aiming = cs.drawn and (target_id != "" or _cap_cd > 0.0)
	if str(main.opts.get("gun", "")) == "aim":     # link gun=aim: drawn and aimed (web pack check)
		cs.weapon = SIDEARM
		cs.drawn = true
		cs.aiming = true
	cs.reload_k = 1.0 - _reload / RELOAD_S if _reload > 0.0 else -1.0
	_near_t -= delta
	var fetch := _near_t <= 0.0
	if fetch:
		_near_t = 1.0
		if status != "relaxed" or _clock > 8.0:
			cs.gun_fetch()                       # on the phone: fetched before he needs it
	var fight := in_fight()
	for nm in play.crew.members():
		var ccs = play.crew.members()[nm].get("cs")
		if not (ccs is CaptainSprite):
			continue
		var down := crew_down.has(nm)
		ccs.weapon = SIDEARM
		ccs.drawn = not down and (fight or play.crew.weapons_free(nm) and status == "combat")
		ccs.aiming = fight and not down
		if fetch and (fight or status == "combat" or _cap2().distance_to(CAMP) < AWAKE_R):
			ccs.gun_fetch()
	for r in raiders:
		var rs: CaptainSprite = r["cs"]
		var st: String = r["state"]
		rs.weapon = SIDEARM if st in ["calm", "warn", "alert"] else ""      # giving up: it is on the ground
		rs.drawn = st in ["warn", "alert"]
		rs.aiming = st == "alert"


## where a shot leaves: the end of the barrel in the picture. up = he rises over his cover for it
func _barrel(cs: CaptainSprite, up := false) -> Vector3:
	if not cs.gun_out():
		return cs.muzzle()
	var walking: bool = cs.move in [WeaponBook.move(cs.weapon, "walk"), WeaponBook.move(cs.weapon, "run"), WeaponBook.move(cs.weapon, "crouch"), WeaponBook.move(cs.weapon, "lowrun")]
	if up and not walking:
		return cs.muzzle(WeaponBook.move(cs.weapon, "aim"), true)
	if cs.move == WeaponBook.move(cs.weapon, "walk_aim"):
		return cs.muzzle()
	if cs.move == WeaponBook.move(cs.weapon, "kneel"):
		return cs.muzzle(cs.move, true)
	return cs.muzzle(WeaponBook.move(cs.weapon, "walk_aim" if walking else "aim"), true)


# ------------------------------------------------------------------ his gun
func has_gun() -> bool:
	return play.kit.pack.count("sidearm") > 0


func gun_ready() -> bool:
	return status == "combat" and main.captain.visible and has_gun() and not play.body.dead and not swimming(main.cs)


func aimable(r: Dictionary) -> bool:
	if not (r["state"] in ["calm", "warn", "alert"]):
		return false
	var cap: Node3D = main.captain
	var n: Node3D = r["node"]
	var reach := maxf(fire_range(), RANGE * 0.85 if torch_on() else 0.0)
	return in_view(cap.global_position, cap.facing, n.position, reach) \
		and not blocked(cap.global_position + Vector3(0, 1.4 if captain_stance() == 0 or status == "combat" else 0.9, 0), n.position, STANCE_H[_stance_of(r)])


func _auto_fire() -> void:
	if not gun_ready() or _cap_cd > 0.0 or _reload > 0.0 or main.cs.gun_busy():
		return
	if mag <= 0:                            # empty: he changes it straight away, not when the next one shows up
		if play.kit.pack.take("ammo", 1) > 0:
			_reload = RELOAD_S
			play.note("Reloading.")
			return
	var cap: Node3D = main.captain
	var best: Dictionary = {}
	var ba := 1e9
	for r in alive():
		var n: Node3D = r["node"]
		var flat := Vector2(n.position.x - cap.global_position.x, n.position.z - cap.global_position.z)
		if flat.length() < 0.5 or not aimable(r):
			continue
		var ang := absf(rad_to_deg(cap.facing.angle_to(flat))) - (5.0 if r["id"] == target_id else 0.0)
		if ang <= aim_half and ang < ba:
			ba = ang
			best = r
	if best.is_empty():
		return
	if mag <= 0:
		_cap_cd = 2.0
		play.note("Out of ammo.")
		return
	mag -= 1
	_cap_cd = CAP_CD
	if stance() == 1:
		_popup = 0.7                        # up over the cover for the shot
	var moving := _cap_v > 0.3
	var in_cover := _stance_of(best) == 1
	var hit := _rng.randf() < CAP_HIT * aim_k * (0.6 if moving else 1.0) * _hard_to_hit(best, in_cover)
	var bn: Node3D = best["node"]
	var s := _shot(_barrel(main.cs, _popup >= 0.7), bn, hit, false, best["cov"] if in_cover and best.has("cov") else Vector2.INF)
	s["who"] = best["id"]
	s["by"] = "_cap"
	s["from"] = cap.global_position
	s["pin"] = 0.8
	main.cs.gun_fire()


## x the chance to hit a raider: down behind cover, or running for the next one
func _hard_to_hit(r: Dictionary, covered: bool) -> float:
	return 0.45 if covered else 0.65 if bool(r.get("running", false)) else 1.0


## hit: rocked back a step the way the round went, out of the fight for a moment, then away to other cover
func _hit_raider(r: Dictionary, dir := Vector3.ZERO) -> void:
	r["hp"] = int(r["hp"]) - 1
	var cs: CaptainSprite = r["cs"]
	r["stag"] = 0.75
	r["stag_v"] = Vector2(dir.x, dir.z).normalized()
	r["left"] = 0
	r["back"] = true
	cs.jolt(Vector2(dir.x, dir.z))
	if cs.has_move("flinch"):
		cs.flinch()
	if play.on("moves"):
		play.moves.hit(cs)
	if int(r["hp"]) <= 0:
		_yield(r)
		if play.on("moves"):
			play.moves.knock(cs, 2.2)      # the last one puts them on their back; they get up onto their knees
	elif _rng.randf() < 0.5:
		_say(r, "hit")


func _yield(r: Dictionary) -> void:
	r["state"] = "yield"
	r["cover"] = null
	r["wait"] = 6.0
	_say(r, "yield", true)


## when more than half have given up, the rest do too (Lili: fights end, they don't drag; 12-24: half was over in 10 s,
## before anyone had moved twice)
func _morale() -> void:
	if raiders.is_empty() or not fought:
		return
	var out := 0
	for r in raiders:
		if not (r["state"] in ["calm", "warn", "alert"]):
			out += 1
	if out * 2 > raiders.size() and not _gave_up_said:
		var left := alive()
		if left.is_empty():
			return
		_gave_up_said = true
		_say(left[0], "give_up", true)
		for r in left:
			r["state"] = "yield"
			r["cover"] = null
			r["wait"] = 6.0


func _check_cleared() -> void:
	for r in raiders:
		if r["state"] != "gone":
			return
	if cleared:
		return
	cleared = true
	cleared_h = hours()
	play.note("The Scour crew has left the wreck." if CAMP == HOME else "The Scour crew has packed up and gone.")
	if play.jobs != null:
		play.jobs.standing = minf(100.0, play.jobs.standing + 6.0)
	if play.get("factions") != null:
		play.factions.act("outlaws", -20.0)
		if CAMP == HOME:                        # (a job's camp is told with the job)
			play.factions.tell("halden", 12.0, V3Factions.TOLD["scour"]["good"])
	play.flags["scour_cleared"] = int(play.flags.get("scour_cleared", 0)) + 1


# ------------------------------------------------------------------ crew in a fight
func _crew_out() -> Array:
	var out := []
	if play.crew == null:
		return out
	for nm in play.crew.orders:
		if crew_down.has(nm):
			continue
		var nd: Node3D = play.crew.node_of(nm)
		if nd != null and nd.visible:
			out.append(nm)
	return out


## one round from a crew member at raider r. pin = loose fire to keep heads down, into_cover = no clear line, on purpose
func crew_shot(nm: String, r: Dictionary, pin: bool, into_cover: bool) -> void:
	var cn: Node3D = play.crew.node_of(nm)
	var tn: Node3D = r["node"]
	var cs = play.crew.members()[nm].get("cs")
	if swimming(cs):
		return
	var rl = play.get("roles")
	var me := Vector2(cn.global_position.x, cn.global_position.z)
	# cover only helps against fire from the front: from the side (a flank) it is open ground
	var side := _flanked(r, cn.global_position)
	var covered := _stance_of(r) == 1 and not side
	var hit: bool = not into_cover and _rng.randf() < HIT_RAIDER * _hard_to_hit(r, covered) * (1.4 if side else 1.0) * (0.5 if pin else 1.0) * (rl.aim_k(nm) if rl != null else 1.0)
	if cs is CaptainSprite:
		cs.facing = (Vector2(tn.position.x, tn.position.z) - me).normalized()
	var s := _shot(_barrel(cs, not moves.low(nm)) if cs is CaptainSprite else cn.global_position + Vector3(0, 1.4, 0), tn, hit, false, r["cov"] if covered and r.has("cov") else Vector2.INF)
	s["who"] = r["id"]
	s["by"] = nm
	s["from"] = cn.global_position
	s["pin"] = 3.0 if pin else 0.9
	if cs is CaptainSprite:
		cs.gun_fire()


## may they shoot now: their fire rule. RETURN FIRE = once the Scour have shot at any of us (the last 20 s)
func crew_may_fire(nm: String) -> bool:
	var act := plan_act(nm)
	if act != "":
		if plan.has_method("may_fire") and not plan.may_fire(nm):
			return false
		if act == "watch":
			return _clock - float(crew_shot_t.get(nm, -99.0)) < 8.0
		if act != "cover":
			return true
	if moves.medic(nm):              # only when one of them is right on top of the medic, whatever mode the squad is in
		return moves._near_foe(Vector2(play.crew.node_of(nm).global_position.x, play.crew.node_of(nm).global_position.z)) < 6.0
	if tactic != "" or play.crew.weapons_free(nm):
		return true
	if crew_fire == "hold":
		return false
	if crew_fire == "will":
		return true
	for k in crew_shot_t:
		if _clock - float(crew_shot_t[k]) < 20.0:
			return true
	return false


# ------------------------------------------------------------------ the plan map's people
func plan_has(nm: String) -> bool:
	return plan != null and (plan.goal(nm) != null or String(plan.act(nm)) != "")


func plan_act(nm: String) -> String:
	return String(plan.act(nm)) if plan != null else ""


func plan_target(nm: String) -> String:
	return String(plan.target(nm)) if plan != null else ""


## who in the squad makes out this raider right now ("_cap" = the captain): a clear line, 45 m by day
func sees(id: String) -> Array:
	var r := _raider_by(id)
	var out := []
	if r.is_empty() or r["state"] == "gone":
		return out
	var n: Node3D = r["node"]
	var far := SEE_CREW * range_k()
	var scout := SEE_SCOUT * range_k()
	if main.captain.visible and main.captain.global_position.distance_to(n.position) < far and not blocked(main.captain.global_position + Vector3(0, 1.6, 0), n.position, STANCE_H[_stance_of(r)]):
		out.append("_cap")
	for nm in _crew_out():
		var cn: Node3D = play.crew.node_of(nm)
		if cn.global_position.distance_to(n.position) < (scout if nm == "Kaia" else far) and not blocked(cn.global_position + Vector3(0, 1.6, 0), n.position, STANCE_H[_stance_of(r)]):
			out.append(nm)
	return out


## the raider this crew member is fighting ("" = nobody)
func foe_of(nm: String) -> String:
	return moves.foe_of(nm)


## a raider notices someone the plan has sent out. The plan map shows these same rules (Grigor 12-24: "how would sneaking
## work ... what stuff on the map obstructs field of view and provide cover"): inside their 110 degree view, upright people
## are noticed within 28 m, crouched ones within 14 m (x the night), cover and land in between hide them, brush hides the
## crouched; behind their back they hear someone running within 12 m and someone crouched within 3 m. About 0.9 s.
const SPOT_UP := SIGHT
const SPOT_LOW := SIGHT_LOW
const HEAR_RUN := 12.0
const HEAR_LOW := 3.0
func _plan_noticed(r: Dictionary) -> Dictionary:
	# looked up four times a second per raider, held in between
	if _clock - float(r.get("spy_t", -9.0)) < 0.25:
		return r["spy"]
	r["spy_t"] = _clock + _rng.randf_range(0.0, 0.04)
	r["spy"] = _plan_spot(r)
	return r["spy"]


func _plan_spot(r: Dictionary) -> Dictionary:
	var n: Node3D = r["node"]
	var eyes = plan.get("sight")                 # the plan map's own check, so the map and the fight agree
	if not (eyes is Object and eyes.has_method("sees")):
		eyes = null
	var best := {}
	for nm in _crew_out():
		if not plan_has(nm):
			continue
		var cn: Node3D = play.crew.node_of(nm)
		var to := Vector2(cn.global_position.x - n.position.x, cn.global_position.z - n.position.z)
		var d := to.length()
		var st := 1 if crew_kneel.has(nm) or crew_pace(nm) == "sneak" else 0
		if eyes != null:
			if d < float(best.get("d", 1e9)) and eyes.sees(r["id"], Vector2(n.position.x, n.position.z), _fwd(r), Vector2(cn.global_position.x, cn.global_position.z), st == 1):
				best = {"rate": 1.1, "at": cn.global_position, "d": d}
			continue
		var far: float = (SPOT_LOW if st == 1 else SPOT_UP) * range_k()
		var got: bool = d < (HEAR_LOW if st == 1 else HEAR_RUN if float(play.crew._mv.get(nm, 0.0)) > 2.6 else HEAR_LOW * 2.0)
		if not got and in_view(n.position, _fwd(r), cn.global_position, far) and not blocked(n.position + Vector3(0, 1.6, 0), cn.global_position, STANCE_H[st]):
			got = st == 0 or d < 4.0 or play.props == null or play.props.brush_hide(Vector2(cn.global_position.x, cn.global_position.z), 1) < 0.25
		if got and d < float(best.get("d", 1e9)):
			best = {"rate": 1.1, "at": cn.global_position, "d": d}
	return best


## how they cover ground: run | walk | sneak (V3Crew._step asks)
func crew_pace(nm: String) -> String:
	if plan != null and plan.has_method("pace") and plan_has(nm):      # (also for the last steps to their cover)
		var p := String(plan.pace(nm))
		return "sneak" if p == "low" else p
	return "run"


## on their way through the plan and shot at: down, a few rounds back, then on along the drawn way
const DUCK_S := 1.7
const DUCK_AGAIN := 4.0
var _duck := {}                     ## name -> [where, until, not again before]
func _ducks(nm: String) -> Variant:
	var d: Array = _duck.get(nm, [Vector3.ZERO, -1.0, -1.0])
	if _clock < float(d[1]):
		return d[0]
	if _clock > float(d[2]) and _clock - float(crew_shot_t.get(nm, -99.0)) < 0.5 and plan_act(nm) != "rush":
		var at: Vector3 = play.crew.node_of(nm).global_position
		_duck[nm] = [at, _clock + DUCK_S, _clock + DUCK_S + DUCK_AGAIN]
		return at
	return null


## up for a burst, or down between them (V3Crew._step asks once they stand still)
func crew_low(nm: String) -> bool:
	return moves.low(nm)


## the way to the enemy they are fighting (Vector2.ZERO: nobody). They keep facing it the whole fight.
func crew_face(nm: String) -> Vector2:
	return Vector2.ZERO if crew_down.has(nm) else moves.face(nm)


func _crew_goes_down(nm: String) -> void:
	crew_down[nm] = true
	play.crew.orders[nm] = "hold"
	play.crew._hold_at[nm] = play.crew.node_of(nm).global_position
	play.crew._say(nm, "I'm down... Captain!")
	if play.get("roles") != null:
		play.roles.on_crew_down(nm)


func _crew_down_tick() -> void:
	for nm in crew_down:
		var c: Dictionary = play.crew.members().get(nm, {})
		if c.is_empty():
			continue
		play.crew.orders[nm] = "hold"


func help_up(nm: String) -> String:
	if not crew_down.has(nm):
		return ""
	var r: String = play.kit.start_job("lift", "help:" + nm, func():
		crew_down.erase(nm)
		crew_hits[nm] = 0
		play.crew._say(nm, "Thanks. I'm with you."))
	return r


# ------------------------------------------------------------------ sneaking / combat (his status) and the hooks
func set_status(s: String) -> String:
	if not (s in ["relaxed", "sneak", "combat"]):
		return ""
	status = s
	match s:
		"sneak":
			return "Sneaking. Low and slow%s." % (", torch off helps at night" if torch_on() and main.night > 0.3 else "")
		"combat":
			if not has_gun():
				return "Combat. No sidearm in your pack."
			return "Combat. He fires at anyone hostile he faces."
	return "Relaxed."


## (sneaking is slower too: how much goes by how far he drags, valley_main.low_pace)
func speed_factor() -> float:
	return 1.0


func can_run() -> bool:
	return true


func stance() -> int:
	if status == "sneak":
		return 0 if main.get("low_up") == true else 1      # up on his feet for a run
	if status == "combat" and _cap_v < 0.2 and _near_cover(_cap2()) and _popup <= 0.0:
		return 1                            # standing still by cover in a fight: down behind it (up for each shot)
	return 0


## the camp's own cover plus the rocks and trunks of the land round a point
func _cov(p: Vector2, reach: float) -> Array:
	if play.props == null:
		return cover
	return cover + play.props.cover_near(p, reach)


func _near_cover(p: Vector2) -> bool:
	for c in _cov(p, 3.5):
		if p.distance_to(c["pos"]) < float(c["r"]) + 1.3:
			return true
	return false


func lamps() -> Array:
	var out := []
	if not _built:
		return out
	# the Scour's fire (stays lit while they're there)
	if not cleared:
		var flick := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.010 + 1.3) * sin(Time.get_ticks_msec() * 0.0041)
		out.append([Vector3(CAMP.x, _y(CAMP.x, CAMP.y) + 0.6, CAMP.y), Color(1.0, 0.52, 0.2) * 1.4 * flick, 11.0, 0.35])
	var lit := 0
	for f in _flash:
		if lit < 3:                                   # the phone's lamp list is short: the newest three
			lit += 1
			out.append([(f[0] as Vector3), Color(1.0, 0.78, 0.46) * 1.9, 5.0, 0.0])
	return out


## for the thin view cones (Grigor 12-15: shown in SNEAK and COMBAT, fading with distance as their sight weakens)
func cones() -> Array:
	var out := []
	for r in raiders:
		if not (r["state"] in ["calm", "warn", "alert"]) or not (r["node"] as Node3D).visible:
			continue
		out.append({"pos": (r["node"] as Node3D).position, "facing": _fwd(r), "half": VIEW_HALF, "reach": sight_for(captain_stance()) * range_k(),      # (they shorten when he goes low: what he sees is what counts)
			"fire": fire_range(), "state": r["state"], "notice": clampf(float(r["notice"]), 0.0, 1.0)})
	return out


## who is hostile and where (tap one -> press aim:<id>)
func hostiles() -> Array:
	var out := []
	for r in raiders:
		if r["state"] == "gone":
			continue
		out.append({"id": r["id"], "name": r["name"], "node": r["node"], "pos": (r["node"] as Node3D).position, "state": r["state"], "hp": r["hp"]})
	return out


func fight() -> Dictionary:
	return {"status": status, "fighting": fought and not alive().filter(func(r): return r["state"] == "alert").is_empty(),
		"mag": mag, "mags": play.kit.pack.count("ammo"), "gun": has_gun(), "reloading": _reload > 0.0, "crew_fire": crew_fire,
		"crew_down": crew_down.keys(), "camp": "cleared" if cleared else ("fighting" if fought else "there")}


func aim(id: String) -> String:
	for r in raiders:
		if r["id"] == id and r["state"] in ["calm", "warn", "alert"]:
			var n: Node3D = r["node"]
			var d := Vector2(n.position.x - main.captain.global_position.x, n.position.z - main.captain.global_position.z)
			if d.length() > 0.2:
				main.captain.facing = d.normalized()
				main.cs.facing = d.normalized()
			target_id = id
			if status != "combat":
				return set_status("combat")
			return "" if aimable(r) else "Can't see %s from here." % r["name"]
	return ""


# ------------------------------------------------------------------ floating icons + his ring
func markers() -> Array:
	var out := []
	if not main.captain.visible:
		return out
	var cp := _cap2()
	for r in raiders:
		if r["state"] != "yield":
			continue
		var n: Node3D = r["node"]
		if Vector2(n.position.x, n.position.z).distance_to(cp) > 4.0:
			continue
		var items := []
		if not r["searched"]:
			items.append(["SEARCH %s" % String(r["name"]).to_upper(), "search:" + r["id"], true])
		items.append(["LET THEM GO", "let_go", r["searched"]])
		out.append({"key": "raider_" + r["id"], "pos": n.position + Vector3(0, 1.6, 0), "icon": "talk", "r": 4.0, "items": items, "node": n, "name": r["name"]})
	if cleared and not stash_taken and cp.distance_to(CAMP) < 6.0:
		out.append({"title": "Scour stash", "key": "scour_stash", "pos": Vector3(CAMP.x + 5.4, _y(CAMP.x + 5.4, CAMP.y - 3.2) + 2.0, CAMP.y - 3.2), "icon": "box", "r": 6.0,
			"items": [["SEARCH THE CAMP", "stash", true]]})
	for nm in crew_down:
		var nd: Node3D = play.crew.node_of(nm)
		if nd != null and Vector2(nd.global_position.x, nd.global_position.z).distance_to(cp) < 4.0:
			out.append({"key": "help_" + nm, "pos": nd.global_position + Vector3(0, 1.6, 0), "icon": "medkit", "r": 4.0,
				"items": [["HELP %s UP" % nm.to_upper(), "help_up:" + nm, true]], "node": nd, "name": nm})
	return out


func self_items() -> Array:
	var out := []
	if in_fight() and main.captain.visible:
		if not _near_cover(_cap2()):
			out.append(["TAKE COVER", "cover_me", true])
		if not _crew_out().is_empty():
			for t in [["attack", "SQUAD: ATTACK"], ["flank", "SQUAD: FLANK"], ["suppress", "SQUAD: SUPPRESS"], ["", "SQUAD: ON ME"]]:
				if t[0] != tactic:
					out.append([t[1], "tactic:" + t[0], false])
	for s in ["relaxed", "sneak", "combat"]:
		if s != status:
			out.append([s.to_upper(), "status:" + s, false])
	if not _crew_out().is_empty():
		var nxt: String = {"hold": "return", "return": "will", "will": "hold"}[crew_fire]
		out.append(["CREW: %s" % {"hold": "RETURN FIRE", "return": "FIRE AT WILL", "will": "HOLD FIRE"}[crew_fire], "fire_rule:" + nxt, false])
	return out


func search(id: String) -> String:
	for r in raiders:
		if r["id"] == id and r["state"] == "yield" and not r["searched"]:
			r["searched"] = true
			r["wait"] = 2.0
			looted += 1
			var got: int = play.kit.pack.add("ammo", 1)
			play.jobs.credits += 25
			return "%s hands over %s and 25 credits." % [r["name"], "a magazine" if got > 0 else "nothing you can carry"]
	return ""


func let_go() -> String:
	var any := false
	for r in raiders:
		if r["state"] == "yield":
			r["state"] = "leave"
			any = true
	return "They pick themselves up and go." if any else ""


func take_stash() -> String:
	if stash_taken or not cleared:
		return ""
	stash_taken = true
	var parts := []
	for e in [["medkit", 1], ["ammo", 2], ["scrap", 3]]:
		if play.kit.pack.add(e[0], e[1]) > 0:
			parts.append(Items.name_of(e[0]).to_lower())
	play.jobs.credits += 120
	return "The Scour left in a hurry: %s and 120 credits in a tin." % ", ".join(parts)


func press(id: String) -> String:
	var a := id.split(":")
	var arg: String = a[1] if a.size() > 1 else ""
	match a[0]:
		"status": return set_status(arg)
		"fire_rule":
			if arg in ["hold", "return", "will"]:
				crew_fire = arg
				return {"hold": "Crew: hold fire.", "return": "Crew: return fire.", "will": "Crew: fire at will."}[arg]
		"aim": return aim(arg)
		"cover_me": return take_cover()
		"reload": return reload()
		"tactic": return set_tactic(arg)
		"search": return search(arg)
		"let_go": return let_go()
		"stash": return take_stash()
		"help_up": return help_up(arg)
	return ""


# ------------------------------------------------------------------ round G9: fighting back (12-21)
## Grigor 12-21: "I got shot, but I can't shoot back". The rules were there (COMBAT status, the 20 degree cone) but
## nothing put the gun in his hand and walking turned him off the target. Team (Lili play, Sam numbers, Gale hooks,
## Pip checks):
##   - the gun comes out by itself the first time the Scour shoot at him or his crew (he has the Kestrel)
##   - AIM LOCK: in COMBAT his aim holds the nearest raider he can see (or the one he tapped); while he walks or stands
##     he keeps facing it and fires by the cone rule (x0.6 moving: stopping is steadier); a hard push on the stick (a
##     sprint) frees him to run where he wants; the lock lets go past 1.3 x range or when they yield
##   - TAKE COVER: he sprints to the nearest cover away from them; down behind it he rises for each shot (seen
##     standing for 0.7 s) and ducks again
##   - SQUAD orders in a fight (V2's tactics board, as one tap each): ON ME (the default: each finds cover near
##     him), ATTACK (close to 12 m from his target, from cover where there is any), FLANK (swing wide, 13 m out to the
##     side: from there the raider's cover doesn't cover), SUPPRESS (fast, loose fire that keeps their heads down:
##     a suppressed raider mostly doesn't shoot back, so he can move). Any of the three means weapons free.
func in_fight() -> bool:
	if not fought or cleared:
		return false
	for r in alive():
		if r["state"] != "alert":
			continue
		var p := Vector2((r["node"] as Node3D).position.x, (r["node"] as Node3D).position.z)
		if p.distance_to(_cap2()) < 45.0:
			return true
		if plan != null:                     # he stays back and watches: it is still his fight
			for nm in _crew_out():
				var q: Vector3 = play.crew.node_of(nm).global_position
				if p.distance_to(Vector2(q.x, q.z)) < 40.0:
					return true
	return false


func _draw_on_fire() -> void:
	if status == "combat" or not main.captain.visible or play.body.dead:
		return
	if has_gun():
		status = "combat"
		play.note("Gun out.")
	elif not _no_gun_said:
		_no_gun_said = true
		play.note("No sidearm. Find cover.")
var _no_gun_said := false


func _raider_by(id: String) -> Dictionary:
	for r in raiders:
		if r["id"] == id:
			return r
	return {}


func _pick_target() -> void:
	if status != "combat" or not main.captain.visible:
		target_id = ""
		return
	var cur := _raider_by(target_id)
	var reach := fire_range() * 1.3
	if not cur.is_empty() and cur["state"] in ["calm", "warn", "alert"]:
		var cn: Node3D = cur["node"]
		if Vector2(cn.position.x, cn.position.z).distance_to(_cap2()) < reach:
			return
	target_id = ""
	var bd := reach
	for r in alive():
		if not (r["state"] == "alert" or (fought and r["state"] == "warn")):
			continue
		var n: Node3D = r["node"]
		var d := Vector2(n.position.x, n.position.z).distance_to(_cap2())
		if d < bd and in_view(main.captain.global_position, main.captain.facing, n.position, reach):
			bd = d
			target_id = r["id"]


## the way he faces while his aim is locked (Vector2.ZERO: free); the valley asks every frame on foot
func face_lock() -> Vector2:
	if target_id == "" or status != "combat" or _cap_v > 3.2 or not main.captain.visible:
		return Vector2.ZERO
	var r := _raider_by(target_id)
	if r.is_empty():
		return Vector2.ZERO
	var n: Node3D = r["node"]
	var d := Vector2(n.position.x, n.position.z) - _cap2()
	return d.normalized() if d.length() > 0.3 else Vector2.ZERO


## the HUD's target: {id, name, node, pos, in_cover, suppressed} or {}
func target() -> Dictionary:
	var r := _raider_by(target_id)
	if r.is_empty():
		return {}
	var n: Node3D = r["node"]
	return {"id": r["id"], "name": r["name"], "node": n, "pos": n.position, "in_cover": _stance_of(r) == 1, "suppressed": supp.has(r["id"]), "hp": int(r["hp"])}


## the HUD's gun readout: rounds in the magazine, spare magazines, reloading, ready
func gun() -> Dictionary:
	return {"has": has_gun(), "mag": mag, "max": MAG, "spare": play.kit.pack.count("ammo"), "reloading": _reload > 0.0,
		"ready": gun_ready(), "locked": target_id != "", "popup": _popup > 0.0}


func take_cover() -> String:
	var foe: Variant = null
	var t := _raider_by(target_id)
	if not t.is_empty():
		foe = Vector2((t["node"] as Node3D).position.x, (t["node"] as Node3D).position.z)
	else:
		var bd := 1e9
		for r in alive():
			if r["state"] == "alert":
				var p := Vector2((r["node"] as Node3D).position.x, (r["node"] as Node3D).position.z)
				if p.distance_to(_cap2()) < bd:
					bd = p.distance_to(_cap2())
					foe = p
	if foe == null:
		return ""
	var sp = _cover_spot(_cap2(), foe)
	if sp == null:
		return "No cover close by."
	var to := Vector3(sp.x, _y(sp.x, sp.y), sp.y)
	main._auto = [{"k": "walk", "to": to, "spd": 4.6, "max": 6.0}]
	return "Into cover."


## RELOAD by hand (Grigor's combat tidy 12-26: hold TAKE COVER = his own fight moves): a fresh magazine now
func can_reload() -> bool:
	return has_gun() and _reload <= 0.0 and mag < MAG and play.kit.pack.count("ammo") > 0


func reload() -> String:
	if not can_reload():
		return "Magazine's full." if mag >= MAG else "No spare magazines."
	play.kit.pack.take("ammo", 1)
	_reload = RELOAD_S
	return "Reloading."


func set_tactic(t: String) -> String:
	if not (t in ["", "attack", "flank", "suppress"]):
		return ""
	tactic = t
	moves.reset()
	var out := _crew_out()
	if out.is_empty():
		return ""
	var line: String = {"": "On you, Captain.", "attack": "Moving up!", "flank": "Going wide. Keep them busy.", "suppress": "Keeping their heads down!"}[t]
	play.crew._say(out[0], line)
	for nm in out:
		if play.crew.orders.get(nm, "") in ["hold", "ship", "come"] and t != "":
			play.crew.orders[nm] = "follow"
	return line


## raider at r seen from p: is p round the side of what they hide behind (or, in the open, of the way they face)?
func _flanked(r: Dictionary, p: Vector3) -> bool:
	var n: Node3D = r["node"]
	var me := Vector2(n.position.x, n.position.z)
	if r["cover"] != null and r.get("cov", Vector2.INF) != Vector2.INF:
		return not Moves.shields(me, r["cov"], Vector2(p.x, p.z))
	var to := Vector2(p.x, p.z) - me
	return to.length() > 0.5 and absf(rad_to_deg((r["cs"] as CaptainSprite).facing.angle_to(to))) > 60.0


## where a crew member goes now (null: their own order): their place in the plan, else in the fight
func crew_goal(nm: String) -> Variant:
	if crew_down.has(nm):
		crew_kneel.erase(nm)
		return null
	if plan != null:
		var g: Variant = plan.goal(nm)
		if g != null:
			var dk: Variant = _ducks(nm)
			return dk if dk != null else g
		var act := plan_act(nm)
		if act != "":
			return moves.plan_goal(nm, act, plan_target(nm))
	if not in_fight():
		crew_kneel.erase(nm)
		return null
	return moves.goal(nm)


# ------------------------------------------------------------------ the save
func save_state() -> Dictionary:
	var rs := {}
	for r in raiders:
		var n: Node3D = r["node"]
		var st: String = r["state"]
		if st in ["warn", "alert"]:
			st = "calm"
		rs[r["id"]] = {"hp": r["hp"] if st == "calm" else 0, "state": st, "searched": r["searched"], "x": n.position.x, "z": n.position.z}
	return {"camp": [CAMP.x, CAMP.y], "status": status, "mag": mag, "crew_fire": crew_fire, "cleared": cleared, "cleared_h": cleared_h, "stash": stash_taken,
		"looted": looted, "raiders": rs, "crew_down": crew_down.keys()}


func load_state(d) -> void:
	if not (d is Dictionary):
		return
	status = String(d.get("status", "relaxed"))
	var at: Array = d.get("camp", [])
	if at.size() == 2 and not _built:
		CAMP = Vector2(float(at[0]), float(at[1]))
	mag = int(d.get("mag", MAG))
	crew_fire = String(d.get("crew_fire", "return"))
	cleared = bool(d.get("cleared", false))
	cleared_h = float(d.get("cleared_h", -1.0))
	stash_taken = bool(d.get("stash", false))
	looted = int(d.get("looted", 0))
	for nm in d.get("crew_down", []):
		crew_down[String(nm)] = true
	_saved_raiders = d.get("raiders", {})
	if _built:
		_apply_saved_raiders()


var _saved_raiders := {}
func _apply_saved_raiders() -> void:
	for r in raiders:
		var s: Dictionary = _saved_raiders.get(r["id"], {})
		if s.is_empty():
			continue
		var st: String = s.get("state", "calm")
		if st == "yield":
			st = "leave"
		r["state"] = st
		r["searched"] = bool(s.get("searched", false))
		if st == "gone":
			(r["node"] as Node3D).visible = false
		elif st == "calm":
			r["hp"] = RAIDER_HP
		var x := float(s.get("x", 0.0))
		var z := float(s.get("z", 0.0))
		if st != "gone" and Vector2(x, z).distance_to(CAMP) < 200.0:
			(r["node"] as Node3D).position = Vector3(x, _y(x, z), z)
