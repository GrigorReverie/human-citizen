class_name V3Combat
extends Node
## Fights, cover and sneaking, and who is on whose side (gameplay port round G7, 2026-12-20), with Version 2's rules
## (world/combat.gd, world/cover.gd, world/watcher.gd) in the pixel valley.
##
## THE SCOUR (Wren): a scavenger crew camped 150 m east of the crashed hauler, stripping it. Four of them: Vess runs
## the camp, Cobb walks the sentry beat, Tarn hauls salvage from the wreck by day, Ruk keeps the fire. They sit round
## the fire at night (looking in, so a quiet captain can get close), and only ever react to him on foot.
##
## Being seen (Version 2's Watcher + Cover): a 120 degree view, 75 m by day, shorter at night unless his torch is on;
## standing / kneeling are seen x1.0 / x0.62; cover between him and them (the camp's crates, sheets and rubble, the
## lie of the land, trees) hides him; noise from running reaches 16 m. Notice builds while he is seen and fades when not.
## When they have noticed him:
##   - gun away (RELAXED or SNEAK) and no shots fired yet: a WARNING ("That's close enough, spacer."); closer than
##     10 m, staying, or drawing on them turns it into a fight; walking off (32 m) ends it
##   - COMBAT, or once shooting has started: they take cover behind the nearest crate and fire (Version 2: inside their
##     view and 16 m x night x how well they see him, every 1.4 s, 0.38 x seen to hit, cover blocks the line)
## His gun (Grigor 12-15: "the character shoots automatically when I aim within a 20 degree cone at an enemy"): in
## COMBAT he fires by himself at the nearest raider inside a 20 degree cone of where he faces, 16 m, every 0.9 s,
## 0.5 to hit (x0.6 moving, x0.6 when they're in cover); needs the Kestrel sidearm in his pack, 12 rounds a
## magazine, a new magazine from the pack takes 1.5 s. Standing still in COMBAT next to cover he crouches behind it.
## Three hits and a raider YIELDS (kneels, drops the gun: no death animations in this look, and Lili wanted them to
## give up); when half have yielded the rest give up too. SEARCH a yielded raider (ammo, credits) or LET THEM GO; they
## walk off north-east. With the camp empty, SEARCH THE CAMP once (med kit, ammo, scrap, credits) and Halden hears of
## it (standing +6). A new crew moves in three days later.
## Crew (V3Crew followers) fire by their FIRE RULE: hold fire / return fire (default) / fire at will; four hits put one
## down (kneels, stops following) until he HELPS THEM UP.
## Factions: Halden Flats (jobs.standing) and the Scour (hostile).
##
## Interface hooks: status ("relaxed" | "sneak" | "combat", press status:<name>), cones() for the thin view cones,
## hostiles() (tap a raider -> press aim:<id>), fight() summary, factions(); shots[] for tracers + sound.

signal fight_started

const CAMP := Vector2(1185, -150)
const LEAVE_TO := Vector2(1420, -430)
const RANGE := 16.0
const SIGHT := 75.0
const VIEW_HALF := 55.0
const HIT_CAPTAIN := 0.38
const HIT_RAIDER := 0.40            ## a crew member's chance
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
const WARN_R := 10.0
const WARN_END := 32.0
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
var shots: Array = []               ## [{a, b, t, hit, hostile}] (tracers; PixelSound hears them)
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
var _line: MeshInstance3D
var _im: ImmediateMesh
var _gave_up_said := false
var _was_dead := false
var _rng := RandomNumberGenerator.new()
## round G9 (12-21, Grigor: "I got shot, but I can't shoot back"): fighting back
var target_id := ""                 ## the raider his aim is locked on
var tactic := ""                    ## the away team's fight order: "" (cover by him) | attack | flank | suppress
var supp := {}                      ## raider id -> seconds they keep their heads down
var crew_kneel := {}                ## name -> true while a crew member kneels in cover
var _crew_spot := {}                ## name -> [Vector3 goal, clock when picked]
var _tgt_t := 0.0
var _popup := 0.0                   ## he rose out of cover to fire: seen standing a moment
var aim_half := CONE_HALF           ## the interface's aim (Solo, Grigor 12-22): held steady the cone tightens to 4 deg
var aim_k := 1.0                    ## ... and the shot is truer (x0.7 just moved .. x1.4 steady)


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "Combat"
	_rng.seed = 7203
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
	main.pieces.begin_chunk("scour")
	main.pieces.add("camp_fire", Vector3(CAMP.x, _y(CAMP.x, CAMP.y), CAMP.y), 0.8)
	for pr in CAMP_PROPS:
		var at := CAMP + Vector2(pr[1], pr[2])
		main.pieces.add(pr[0], Vector3(at.x, _y(at.x, at.y), at.y), pr[3], pr[4])
		cover.append({"pos": at, "r": float(pr[5]), "h": float(pr[6])})
		var r: float = float(pr[5]) * 0.8
		main.scatter.solids.append(Rect2(at.x - r, at.y - r * 0.6, r * 2.0, r * 1.2))
	main.pieces.end_chunk()
	_im = ImmediateMesh.new()
	_line = MeshInstance3D.new()
	_line.mesh = _im
	_line.top_level = true
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.render_priority = 100
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.no_depth_test = false
	_line.material_override = mt
	add_child(_line)
	_fire_fx()
	if cleared and hours() - cleared_h > BACK_AFTER_H:
		cleared = false
		stash_taken = false
	if not cleared:
		_spawn()
		if not _saved_raiders.is_empty():
			_apply_saved_raiders()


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
			if not _night():
				return ValleyMap.WRECK + Vector2(14, 10) if int(r["beat_i"]) % 2 == 0 else CAMP + Vector2(3, -1)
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
	return 1.0 - 0.45 * float(main.night)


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
		if Vector2(r["node"].position.x, r["node"].position.z).distance_to(cv) < 0.9:
			return 1
	if r["job"] == "sit" and r["state"] == "calm":
		var p: Vector2 = Vector2(r["node"].position.x, r["node"].position.z)
		if p.distance_to(_seat(r)) < 0.8:
			return 1
	return 0


# ------------------------------------------------------------------ the frame
func _process(delta: float) -> void:
	if main == null or not _built:
		return
	_clock += delta
	var cp: Vector3 = main.captain.global_position
	_cap_v = Vector2(cp.x - _cap_last.x, cp.z - _cap_last.z).length() / maxf(delta, 0.001)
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
	for i in range(shots.size() - 1, -1, -1):
		shots[i]["t"] -= delta
		if shots[i]["t"] <= 0.0:
			shots.remove_at(i)
	for i in range(_flash.size() - 1, -1, -1):
		_flash[i][1] -= delta
		if _flash[i][1] <= 0.0:
			_flash.remove_at(i)
	_draw_shots()
	_arm(delta)
	var body = play.get("body")
	var dead: bool = body != null and body.dead
	if dead and not _was_dead:
		_reset_after_death()
	_was_dead = dead
	for pf in _fx:
		(pf as CPUParticles3D).emitting = not cleared
	if cleared:
		if hours() - cleared_h > BACK_AFTER_H:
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
		_crew_fire(delta)
		_morale()
	_crew_down_tick()


func _reset_after_death() -> void:
	for r in raiders:
		if r["state"] in ["warn", "alert"]:
			r["state"] = "calm"
			r["notice"] = 0.0
			r["cover"] = null
			r["hp"] = RAIDER_HP
	fought = false
	shots.clear()


func _say(r: Dictionary, key: String, force := false) -> void:
	if not force and _clock - float(r["said_t"]) < 5.0:
		return
	r["said_t"] = _clock
	var ls: Array = LINES[key]
	var t: String = ls[_rng.randi() % ls.size()]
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
	if st == "yield":
		cs.drive(delta, 0.0, 1)
		var dcap := p2.distance_to(_cap2())
		if dcap > 45.0 or not cap.visible:
			r["wait"] = float(r["wait"]) - delta
			if float(r["wait"]) <= 0.0:
				r["state"] = "leave"
		return
	if st == "leave":
		var d := LEAVE_TO - p2
		if d.length() < 3.0 or p2.distance_to(CAMP) > 110.0:
			r["state"] = "gone"
			n.visible = false
			_check_cleared()
			return
		_move(r, d.normalized(), 1.7, delta)
		cs.drive(delta, 1.7, 0)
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
		var range_now: float = SIGHT * float(c["sight"]) * (1.15 if torch_on() and main.night > 0.3 else 1.0)
		if fwd.dot(to.normalized()) > 0.5 and dist < range_now and not blocked(n.position + Vector3(0, 1.6, 0), cp, STANCE_H[captain_stance()]):
			var sig: float = float(c["seen"]) * (1.0 - dist / range_now)
			if sig > 0.06:
				rate += sig * 1.8
				seen_now = true
		if dist < float(c["noise"]) * 16.0:
			rate += 0.6
			seen_now = true
		if status == "combat" and dist < 25.0 and seen_now:
			rate += 0.8                     # a drawn gun is noticed fast
	if rate > 0.02:
		r["notice"] = minf(1.3, float(r["notice"]) + rate * delta)
		r["last"] = cp
		r["unseen"] = 0.0
	else:
		r["notice"] = maxf(0.0, float(r["notice"]) - delta * 0.1)
		r["unseen"] = float(r["unseen"]) + delta
	# --- state
	if st == "calm" and float(r["notice"]) >= 1.0:
		if fought or status == "combat":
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
		elif float(r["warned"]) > 7.0 and dist < 18.0:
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
			var d := goal - p2
			if d.length() > 0.6:
				speed = 1.5
				_move(r, d.normalized(), speed, delta)
			else:
				r["wait"] = float(r["wait"]) - delta
				if r["job"] == "sit":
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
	n.position.y = _y(n.position.x, n.position.z)
	cs.drive(delta, speed, stance)


func _move(r: Dictionary, dir: Vector2, spd: float, delta: float) -> bool:
	var n: Node3D = r["node"]
	for turn in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var dd := dir.rotated(turn)
		var np := n.position + Vector3(dd.x, 0, dd.y) * spd * delta
		if not main._solid(np) and main.ground.kinds_at(np.x, np.z).g < 0.45:
			n.position = np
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


## alert: into cover from him (re-picked every 1.5 s), pop up to fire (Version 2's hostile turn)
func _fight(r: Dictionary, delta: float) -> void:
	var n: Node3D = r["node"]
	var cs: CaptainSprite = r["cs"]
	var p2 := Vector2(n.position.x, n.position.z)
	var foe: Vector3 = r["last"]
	r["cover_t"] = float(r.get("cover_t", 0.0)) - delta
	if float(r["cover_t"]) <= 0.0:
		r["cover_t"] = 1.5
		r["cover"] = _cover_spot(p2, Vector2(foe.x, foe.z))
	r["spd"] = 0.0
	if r["cover"] != null:
		var cv: Vector2 = r["cover"]
		var d := cv - p2
		if d.length() > 0.5:
			r["spd"] = 4.0
			_move(r, d.normalized(), 4.0, delta)
	var to := Vector2(foe.x - n.position.x, foe.z - n.position.z)
	if to.length() > 0.3 and float(r["spd"]) == 0.0:
		cs.facing = to.normalized()
	if float(r["fire_cd"]) > 0.0 or cs.gun_busy():
		return
	# pick a target: the captain or a crew member in view, line clear
	var k := range_k()
	var eye := n.position + Vector3(0, 1.5, 0)
	var fwd := cs.facing
	var best: Variant = null
	var bd := 1e9
	var chance := HIT_CAPTAIN
	var cap: Node3D = main.captain
	if cap.visible and not play.body.dead:
		var c := evaluate(cap.global_position, captain_stance(), _cap_v, n.position)
		var reach := RANGE * k * (0.4 + 0.6 * float(c["seen"]))
		if torch_on():
			reach = maxf(reach, RANGE * 0.9)
		if in_view(n.position, fwd, cap.global_position, reach) and not blocked(eye, cap.global_position, STANCE_H[captain_stance()]):
			best = cap
			bd = Vector2(cap.global_position.x - n.position.x, cap.global_position.z - n.position.z).length()
			chance = HIT_CAPTAIN * clampf(float(c["seen"]), 0.15, 1.0)
	for nm in _crew_out():
		var cn: Node3D = play.crew.node_of(nm)
		var pd := Vector2(cn.global_position.x - n.position.x, cn.global_position.z - n.position.z).length()
		if pd < bd and in_view(n.position, fwd, cn.global_position, RANGE * k) and not blocked(eye, cn.global_position, STANCE_H[1] if crew_kneel.has(nm) else 1.8):
			best = nm
			bd = pd
			chance = HIT_RAIDER * (play.roles.hit_k(nm) if play.get("roles") != null else 1.0)     # Rook, Kaia: military
	if best == null:
		return
	if float(supp.get(r["id"], 0.0)) > 0.0 and _rng.randf() < 0.7:
		r["fire_cd"] = 0.8                 # suppressed: heads down, most shots never come
		return
	r["fire_cd"] = COSTS + _rng.randf_range(-0.2, 0.3)
	r["up_t"] = 0.6
	_draw_on_fire()
	var tpos: Vector3 = (cap.global_position if best is Node3D else (play.crew.node_of(best) as Node3D).global_position) + Vector3(0, 1.0, 0)
	var hit := _rng.randf() < chance
	_shot(_barrel(cs, float(r["spd"]) == 0.0), tpos, hit, true)
	cs.gun_fire()
	if best is Node3D:
		crew_shot_t["_cap"] = _clock
		if hit:
			play.body.damage(0.3, "shot by the Scour", &"bleed")
			if main.cs.has_move("flinch"):
				main.cs.flinch()
			play.note("You're hit.")
	else:
		var nm: String = best
		crew_shot_t[nm] = _clock
		if hit:
			crew_hits[nm] = int(crew_hits.get(nm, 0)) + 1
			if int(crew_hits[nm]) >= CREW_HP:
				_crew_goes_down(nm)
			else:
				play.crew._say(nm, "I'm hit!")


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


func _shot(a: Vector3, b: Vector3, hit: bool, hostile: bool) -> void:
	var miss := b
	if not hit:
		var side := Vector3(b.z - a.z, 0, a.x - b.x).normalized()
		miss = b + side * _rng.randf_range(-1.4, 1.4) + (b - a).normalized() * _rng.randf_range(1.0, 4.0)
		miss.y = _y(miss.x, miss.z) + 0.1
	shots.append({"a": a, "b": miss, "t": 0.16, "hit": hit, "hostile": hostile, "seed": randf()})
	_flash.append([a, 0.07])


func _draw_shots() -> void:
	if _im == null:
		return
	_im.clear_surfaces()
	if shots.is_empty():
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var cam: Vector3 = main.rig.camera.global_basis.z
	for s in shots:
		var a: Vector3 = s["a"]
		var b: Vector3 = s["b"]
		var k := clampf(float(s["t"]) / 0.16, 0.0, 1.0)
		var col := Color(1.0, 0.92, 0.62, 1.0) if not s["hostile"] else Color(1.0, 0.66, 0.42, 1.0)
		# a short bright streak running from the muzzle to where it lands, a hand's width wide
		var t1 := 1.0 - k
		var t0 := maxf(0.0, t1 - 0.45)
		var p0 := a.lerp(b, t0)
		var p1 := a.lerp(b, minf(1.0, t1 + 0.15))
		var side := (p1 - p0).cross(cam).normalized() * 0.05
		var c0 := Color(col.r, col.g, col.b, 0.0)
		for v in [[p0 - side, c0], [p0 + side, c0], [p1 + side, col], [p0 - side, c0], [p1 + side, col], [p1 - side, col]]:
			_im.surface_set_color(v[1])
			_im.surface_add_vertex(v[0])
		if float(s["t"]) > 0.16 - FLASH_S:
			_draw_flash(a, (b - a).normalized(), cam, float(s["seed"]), col)
	_im.surface_end()


const FLASH_S := 0.075
## the muzzle flash: a hot tongue out of the barrel and two short side jets, a different length every shot
func _draw_flash(a: Vector3, dir: Vector3, cam: Vector3, sd: float, col: Color) -> void:
	var len := float(WeaponBook.KINDS[SIDEARM]["flash"]) * (0.8 + 0.4 * sd)
	var o := a + cam * (0.75 if dir.dot(cam) > -0.35 else 0.0)          # in front of the picture, unless he shoots away from us
	var up := dir.cross(cam).normalized()
	var flat := up.cross(cam).normalized()                              # the barrel's line as the camera sees it
	if flat.dot(dir) < 0.0:
		flat = -flat
	var fore := clampf(1.0 - absf(dir.dot(cam)), 0.45, 1.0)
	var hot := Color(1.0, 0.98, 0.86, 1.0)
	var edge := Color(col.r, col.g * 0.8, col.b * 0.45, 0.85)
	for t in [[flat * len * fore, up * 0.12, edge], [(flat * 0.5 + up).normalized() * len * 0.45, flat * 0.075, edge],
			[(flat * 0.5 - up).normalized() * len * 0.45, flat * 0.075, edge], [flat * len * 0.6 * fore, up * 0.075, hot]]:
		for v in [[o - t[1], t[2]], [o + t[1], t[2]], [o + t[0], t[2]]]:
			_im.surface_set_color(v[1])
			_im.surface_add_vertex(v[0])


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
	var walking: bool = cs.move in [WeaponBook.move(cs.weapon, "walk"), WeaponBook.move(cs.weapon, "run"), WeaponBook.move(cs.weapon, "crouch")]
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
	return status == "combat" and main.captain.visible and has_gun() and not play.body.dead


func aimable(r: Dictionary) -> bool:
	if not (r["state"] in ["calm", "warn", "alert"]):
		return false
	var cap: Node3D = main.captain
	var n: Node3D = r["node"]
	var reach := RANGE * (maxf(range_k(), 0.85) if torch_on() else range_k())
	return in_view(cap.global_position, cap.facing, n.position, reach) \
		and not blocked(cap.global_position + Vector3(0, 1.4 if captain_stance() == 0 or status == "combat" else 0.9, 0), n.position, STANCE_H[_stance_of(r)])


func _auto_fire() -> void:
	if not gun_ready() or _cap_cd > 0.0 or _reload > 0.0 or main.cs.gun_busy():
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
		if play.kit.pack.take("ammo", 1) > 0:
			_reload = RELOAD_S
			play.note("Reloading.")
		else:
			_cap_cd = 2.0
			play.note("Out of ammo.")
		return
	mag -= 1
	_cap_cd = CAP_CD
	if stance() == 1:
		_popup = 0.7                        # up over the cover for the shot
	var moving := _cap_v > 0.3
	var in_cover := _stance_of(best) == 1
	var hit := _rng.randf() < CAP_HIT * aim_k * (0.6 if moving else 1.0) * (0.6 if in_cover else 1.0)
	var bn: Node3D = best["node"]
	_shot(_barrel(main.cs, _popup >= 0.7), bn.position + Vector3(0, 1.0, 0), hit, false)
	main.cs.gun_fire()
	best["last"] = cap.global_position
	supp[best["id"]] = maxf(float(supp.get(best["id"], 0.0)), 0.8)
	_alert(best)
	if hit:
		_hit_raider(best)


func _hit_raider(r: Dictionary) -> void:
	r["hp"] = int(r["hp"]) - 1
	var cs: CaptainSprite = r["cs"]
	if cs.has_move("flinch"):
		cs.flinch()
	if int(r["hp"]) <= 0:
		_yield(r)
	elif _rng.randf() < 0.5:
		_say(r, "hit")


func _yield(r: Dictionary) -> void:
	r["state"] = "yield"
	r["cover"] = null
	r["wait"] = 6.0
	_say(r, "yield", true)


## when half have given up, the rest do too (Lili: fights end, they don't drag)
func _morale() -> void:
	if raiders.is_empty() or not fought:
		return
	var out := 0
	for r in raiders:
		if not (r["state"] in ["calm", "warn", "alert"]):
			out += 1
	if out * 2 >= raiders.size() and not _gave_up_said:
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
	play.note("The Scour crew has left the wreck.")
	if play.jobs != null:
		play.jobs.standing = minf(100.0, play.jobs.standing + 6.0)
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


func _crew_fire(delta: float) -> void:
	var hs := alive().filter(func(r): return r["state"] == "alert")
	if hs.is_empty():
		return
	for nm in _crew_out():
		var free: bool = tactic != "" or play.crew.weapons_free(nm)     # a fight order or a HUNT / combat stance
		if crew_fire == "hold" and not free:
			continue
		var cd: float = float(crew_shot_t.get("cd_" + nm, 0.0)) - delta
		crew_shot_t["cd_" + nm] = cd
		if cd > 0.0:
			continue
		if not free and crew_fire == "return" and _clock - float(crew_shot_t.get(nm, -99.0)) > 8.0 and _clock - float(crew_shot_t.get("_cap", -99.0)) > 8.0:
			continue
		var cn: Node3D = play.crew.node_of(nm)
		var gcs = play.crew.members()[nm].get("cs")
		if gcs is CaptainSprite and gcs.gun_busy():
			continue
		var eye := cn.global_position + Vector3(0, 1.4, 0)
		var tgt: Dictionary = {}
		var bd := RANGE * range_k()
		var into_cover := false
		for r in hs:
			var rn: Node3D = r["node"]
			var d := Vector2(rn.position.x - cn.global_position.x, rn.position.z - cn.global_position.z).length()
			if d >= bd:
				continue
			var bl := blocked(eye, rn.position, STANCE_H[_stance_of(r)])
			if not bl or tactic == "suppress":       # suppressing fire goes into their cover on purpose
				bd = d
				tgt = r
				into_cover = bl
		if tgt.is_empty():
			continue
		var rl = play.get("roles")
		crew_shot_t["cd_" + nm] = COSTS * (0.55 if tactic == "suppress" else 0.9) * (rl.fire_k(nm) if rl != null else 1.0)
		var tn: Node3D = tgt["node"]
		var ccs = play.crew.members()[nm].get("cs")
		if ccs != null:
			ccs.facing = Vector2(tn.position.x - cn.global_position.x, tn.position.z - cn.global_position.z).normalized()
			_crew_face[nm] = [ccs.facing, _clock + 0.6]
		# cover only helps against fire from the front: from the side (a flank) it is open ground
		var covered := _stance_of(tgt) == 1 and not _flanked(tgt, cn.global_position)
		var hit: bool = not into_cover and _rng.randf() < HIT_RAIDER * (0.6 if covered else 1.0) * (0.5 if tactic == "suppress" else 1.0) * (rl.aim_k(nm) if rl != null else 1.0)
		supp[tgt["id"]] = maxf(float(supp.get(tgt["id"], 0.0)), 3.0 if tactic == "suppress" else 0.6)
		_shot(_barrel(ccs) if ccs is CaptainSprite else eye, tn.position + Vector3(0, 1.0, 0), hit, false)
		if ccs is CaptainSprite:
			ccs.gun_fire()
		if hit:
			_hit_raider(tgt)


var _crew_face := {}                ## name -> [the way to their target, until when they keep facing it]
func crew_face(nm: String) -> Vector2:
	var cf: Array = _crew_face.get(nm, [Vector2.ZERO, 0.0])
	return cf[0] if _clock < float(cf[1]) and not crew_down.has(nm) else Vector2.ZERO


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


func speed_factor() -> float:
	return 0.55 if status == "sneak" else 1.0


func can_run() -> bool:
	return status != "sneak"


func stance() -> int:
	if status == "sneak":
		return 1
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
	for f in _flash:
		out.append([(f[0] as Vector3), Color(1.0, 0.8, 0.5) * 0.9, 3.0, 0.0])
	return out


## for the thin view cones (Grigor 12-15: shown in SNEAK and COMBAT, fading with distance as their sight weakens)
func cones() -> Array:
	var out := []
	for r in raiders:
		if not (r["state"] in ["calm", "warn", "alert"]) or not (r["node"] as Node3D).visible:
			continue
		out.append({"pos": (r["node"] as Node3D).position, "facing": _fwd(r), "half": VIEW_HALF, "reach": SIGHT * range_k(),
			"fire": RANGE * range_k(), "state": r["state"], "notice": clampf(float(r["notice"]), 0.0, 1.0)})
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


func factions() -> Array:
	var st: float = play.jobs.standing if play.jobs != null else 0.0
	return [
		{"id": "halden", "name": "Halden Flats", "standing": st, "view": "friendly" if st >= 20.0 else "neutral", "text": "The town and its Watch."},
		{"id": "scour", "name": "The Scour", "standing": -60.0, "view": "hostile", "text": "Scavenger crews who strip wrecks and shoot at lights."},
	]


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
		if r["state"] == "alert" and Vector2((r["node"] as Node3D).position.x, (r["node"] as Node3D).position.z).distance_to(_cap2()) < 60.0:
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
	var reach := RANGE * maxf(range_k(), 0.7) * 1.3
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


func set_tactic(t: String) -> String:
	if not (t in ["", "attack", "flank", "suppress"]):
		return ""
	tactic = t
	_crew_spot.clear()
	var out := _crew_out()
	if out.is_empty():
		return ""
	var line: String = {"": "On you, Captain.", "attack": "Moving up!", "flank": "Going wide. Keep them busy.", "suppress": "Keeping their heads down!"}[t]
	play.crew._say(out[0], line)
	for nm in out:
		if play.crew.orders.get(nm, "") in ["hold", "ship", "come"] and t != "":
			play.crew.orders[nm] = "follow"
	return line


## raider at r seen from p: is p off to the side of their cover (more than 60 degrees from the way they face it)?
func _flanked(r: Dictionary, p: Vector3) -> bool:
	var n: Node3D = r["node"]
	var face: Vector2 = (r["cs"] as CaptainSprite).facing
	var to := Vector2(p.x - n.position.x, p.z - n.position.z)
	return to.length() > 0.5 and absf(rad_to_deg(face.angle_to(to))) > 60.0


## where a crew member goes in a fight (null: their own order). Re-picked every 2 s.
func crew_goal(nm: String) -> Variant:
	if not in_fight() or crew_down.has(nm):
		crew_kneel.erase(nm)
		return null
	var nd: Node3D = play.crew.node_of(nm)
	if nd == null:
		return null
	var have: Array = _crew_spot.get(nm, [])
	if not have.is_empty() and _clock - float(have[1]) < 2.0:
		return have[0]
	var me := Vector2(nd.global_position.x, nd.global_position.z)
	# the raider the squad works on: his target, else the nearest alert one
	var foe: Variant = null
	var t := _raider_by(target_id)
	if t.is_empty():
		var bd := 1e9
		for r in alive():
			if r["state"] == "alert":
				var p := Vector2((r["node"] as Node3D).position.x, (r["node"] as Node3D).position.z)
				if p.distance_to(me) < bd:
					bd = p.distance_to(me)
					t = r
	if t.is_empty():
		return null
	foe = Vector2((t["node"] as Node3D).position.x, (t["node"] as Node3D).position.z)
	var at: Vector2 = me
	match tactic:
		"attack":
			at = foe + (me - foe).normalized() * 12.0
		"flank":
			var side := 1.0 if float(play.crew.SLOT.get(nm, 0.0)) >= 0.0 else -1.0
			var axis: Vector2 = (_cap2() - foe).normalized()
			at = foe + axis.rotated(side * PI * 0.5) * 13.0
		_:
			at = _cap2() + (me - _cap2()).limit_length(5.0) if tactic == "" else me
	var sp = _cover_spot(at, foe)
	var goal := at if sp == null or (sp as Vector2).distance_to(at) > 7.0 else (sp as Vector2)
	var g3 := Vector3(goal.x, _y(goal.x, goal.y), goal.y)
	_crew_spot[nm] = [g3, _clock]
	return g3


# ------------------------------------------------------------------ the save
func save_state() -> Dictionary:
	var rs := {}
	for r in raiders:
		var n: Node3D = r["node"]
		var st: String = r["state"]
		if st in ["warn", "alert"]:
			st = "calm"
		rs[r["id"]] = {"hp": r["hp"] if st == "calm" else 0, "state": st, "searched": r["searched"], "x": n.position.x, "z": n.position.z}
	return {"status": status, "mag": mag, "crew_fire": crew_fire, "cleared": cleared, "cleared_h": cleared_h, "stash": stash_taken,
		"looted": looted, "raiders": rs, "crew_down": crew_down.keys()}


func load_state(d) -> void:
	if not (d is Dictionary):
		return
	status = String(d.get("status", "relaxed"))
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
