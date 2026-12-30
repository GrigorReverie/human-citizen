class_name V3Sound
extends Node
## Version 3's own sounds on top of Version 2's kit (12-29): the buttons and the wrist device ("Worn mechanical
## clicks", Grigor 12-24), Halden, the open valley, the forest, the river, the rover, the Brask's switches, the cave,
## wet and muddy boots, the crew's steps, the camp and what he takes in his hand.
##
## PixelSound owns it (snd) and calls tick(); the game itself is only watched, so almost nothing calls in here:
##   touch(role, down, moved)   from the HUD's touches (pixel/ui/v3_hud.gd _click)
##   one("rover_horn")          from the horn
## The sounds are made by tools/sound/make_v3_sounds.py and baked by tools/bake_v3_sounds.gd into pixel/sound/v3/.
##
## His rules, still standing: calm and low, no animal sounds, no suit sounds, no ships passing far off, his music keeps
## playing. The Brask's engine stays silent (12-18, "too intrusive"); only her ramp, legs and switches are heard.
##
## Left and right: a sound with a place plays through an AudioStreamPlayer2D set beside the screen's middle. That works
## on the Master bus in the web build, which bus effects do not (see GameSound's web lesson).

const DIR := "res://pixel/sound/v3/"
## name: [variants, volume]. Volumes come from measured loudness (as a phone speaker plays them), set beside
## Version 2's steps and wind.
const KIT := {
	"awning": [2, 0.07], "bench": [2, 0.05], "boot_wet": [2, 0.13], "breakers_off": [1, 0.38],
	"breakers_on": [1, 0.40], "brush": [3, 0.08], "cave_drip": [3, 0.11], "cave_stone": [2, 0.16],
	"chalk": [1, 0.15], "drink": [1, 0.18], "drip_off": [1, 0.09], "fill": [1, 0.12], "house_door": [2, 0.35],
	"item": [3, 0.20], "mud_pull": [2, 0.11], "mud_step": [3, 0.20], "pack": [2, 0.12], "pods": [1, 0.36],
	"rope": [2, 0.16], "rover_bump": [3, 0.39], "rover_climb": [2, 0.34], "rover_horn": [1, 0.30],
	"rover_off": [1, 0.41], "rover_on": [1, 0.49], "scan": [1, 0.18], "sign": [2, 0.05], "splash_in": [1, 0.23],
	"splash_step": [3, 0.18], "step_cave": [3, 0.20], "straps": [2, 0.08], "swim": [2, 0.17], "tent": [1, 0.12],
	"torch": [1, 0.20], "tree_creak": [2, 0.09], "twig": [2, 0.13], "ui_close": [1, 0.29], "ui_confirm": [1, 0.45],
	"ui_open": [1, 0.35], "ui_press": [3, 0.33], "ui_release": [2, 0.17],
	"ui_ring": [1, 0.33], "ui_tab": [2, 0.35], "ui_tick": [1, 0.13], "wade": [3, 0.16],
}
const LOOPS := {
	"cave_deep": 0.05, "fire": 0.27, "grit": 0.09, "leaves": 0.14, "murmur": 0.06,
	"rain_ground": 0.23, "rain_roof": 0.16, "river": 0.11, "room": 0.09, "rover_drive": 0.13, "rover_idle": 0.14,
	"tyres_hard": 0.13, "tyres_soft": 0.10, "tyres_wet": 0.17,
}
const PAN := 0.55                ## how far a sound may sit to one side (1 = one ear only)
const PAN_AT := 16.0             ## m to the side where that is reached
const POOL := 10
const FEET_R := 26.0             ## m: the crew's and raiders' steps are heard this far
const BUTTONS := ["btn", "sqbtn", "hbtn", "foot", "chip", "phase", "cmdui", "ring"]
const LIGHT := ["mark", "device", "close"]

var snd: PixelSound
var main: Node3D
var ui_level := 1.0              ## the buttons' own level (for a settings row)
var wind := 0.0                  ## 0..1, set by PixelSound's wind
var loops := {}                  ## name -> {p, v, t, pitch, pos}
var _pool: Array[AudioStreamPlayer2D] = []
var _was := {}                   ## last seen states, to hear them change
var _at := {}                    ## name -> when it may sound again
var _slow := 0.0
var _duck := 1.0
var _far := 1.0                  ## fog dampens what is far
var _last_ui := -1.0
var _dry := 0.0                  ## 1 = open sand round him, 0 = forest, water, town
var _storm_ok := false
var _bump_v := 0.0


func setup(s: PixelSound) -> void:
	snd = s
	main = s.main
	name = "V3Sound"
	for i in POOL:
		_pool.append(_player())
	for n in LOOPS:
		loops[n] = {"p": _player(), "v": 0.0, "t": 0.0, "pitch": 1.0, "pos": null}


func _player() -> AudioStreamPlayer2D:
	var p := AudioStreamPlayer2D.new()
	p.max_distance = 1.0e6
	p.panning_strength = 2.0       # times the engine's own 0.5: one full width from the middle = one ear
	add_child(p)
	return p


static func files() -> Array:
	var out := []
	for n in KIT:
		for v in int(KIT[n][0]):
			out.append([n, v])
	for n in LOOPS:
		out.append([n, 0])
	return out


func stop_all() -> void:
	for p in _pool:
		p.stop()
	for n in loops:
		(loops[n]["p"] as AudioStreamPlayer2D).stop()


# ------------------------------------------------------------------ playing
## where on the way from left (-1) to right (1) a place is heard
func pan_of(pos) -> float:
	if pos == null:
		return 0.0
	var cam := main.get_viewport().get_camera_3d()
	if cam == null:
		return 0.0
	return clampf(cam.global_transform.basis.x.dot((pos as Vector3) - snd.ear()) / PAN_AT, -1.0, 1.0) * PAN


func _place(p: AudioStreamPlayer2D, pan: float) -> void:
	var size := main.get_viewport().get_visible_rect().size
	p.position = p.get_viewport().get_canvas_transform().affine_inverse() * (size * 0.5 + Vector2(pan * 0.5 * size.x, 0.0))


## any one-shot, Version 2's or 3's, at a place (null = the middle). vol already holds how far away it is.
func at(n: String, pos, vol := 1.0, pitch := 1.0, v := -1) -> void:
	if snd.muted:
		return
	var nv: int = KIT[n][0] if KIT.has(n) else SoundKit.variants_of(n)
	var base: float = KIT[n][1] if KIT.has(n) else GameSound.VOL.get(n, GameSound.VOL["step"] if n.begins_with("step_") else 0.3)
	var lin := base * vol * snd.level * (ui_level if n.begins_with("ui_") else 1.0)
	if lin < 0.004:
		return
	var st := snd._stream(n, v if v >= 0 else snd._rng.randi() % nv)
	if st == null:
		return
	var p := _free()
	p.stream = st
	_place(p, pan_of(pos))
	p.volume_db = linear_to_db(lin * 2.0)       # the middle of a 2D player is half as loud as a plain one
	p.pitch_scale = pitch
	p.play()
	snd.heard[n] = int(snd.heard.get(n, 0)) + 1


## a one-shot with the small differences that keep it from sounding like a recording
func one(n: String, pos = null, vol := 1.0) -> void:
	at(n, pos, vol, 0.95 + snd._rng.randf() * 0.1)


func _free() -> AudioStreamPlayer2D:
	var oldest := _pool[0]
	for p in _pool:
		if not p.playing:
			return p
		if p.get_playback_position() > oldest.get_playback_position():
			oldest = p
	return oldest


func near(pos: Vector3, r: float) -> float:
	return snd._att(snd.ear().distance_to(pos), r)


func _bed(n: String, t: float, pitch := 1.0, pos = null) -> void:
	var b: Dictionary = loops[n]
	b["t"] = t
	b["pitch"] = pitch
	b["pos"] = pos


# ------------------------------------------------------------------ buttons and the wrist device
func ui(n: String, vol := 1.0) -> void:
	_last_ui = snd._t
	at(n, null, vol, 0.97 + snd._rng.randf() * 0.06)


## the HUD's finger: role = what it landed on (V3Hud._touch[i]["role"])
func touch(role: String, down: bool, moved := 0.0) -> void:
	if role in BUTTONS:
		ui("ui_press" if down else "ui_release")
	elif role in LIGHT and not down and moved < 12.0:
		ui("ui_tick")


## things that open, close and turn: heard by what the screen does, whoever caused it
func _screens() -> void:
	var hud = main.get("hud")
	if hud == null:
		return
	if _flip("ring", hud.ring_open) and hud.ring_open:
		ui("ui_ring")
	var dev = hud.get("device")
	if dev != null:
		if _flip("dev", dev._open):
			ui("ui_open" if dev._open else "ui_close")
			_was["tab"] = dev.tab
			if dev._open and dev.tab == "kit":
				one("pack")
		elif _flip("tab", dev.tab) and dev._open:
			ui("ui_tab")
			if dev.tab == "kit":
				one("pack")
	var sq = hud.get("squad")
	if sq != null:
		if _flip("cmd", sq.cmd):
			ui("ui_open" if sq.cmd else "ui_close", 0.8)
		if _flip("shout", sq.shout) and sq.shout:
			ui("ui_ring")
		if _flip("shout_pick", sq.shout_pick) and sq.shout_pick != "":
			ui("ui_tick")
		if _flip("staged", sq.staged.is_empty()) and sq.staged.is_empty() and sq.cmd:
			ui("ui_confirm")
	var ho = hud.get("holds")
	if ho != null:
		if _flip("fan", ho.fan_id) and ho.fan_id != "":
			ui("ui_ring")
		if _flip("pick", ho.pick) and ho.pick != "":
			ui("ui_tick")
	var plan = main.get_node_or_null("V3Plan")
	if plan != null:
		if _flip("plan", plan.is_open):
			ui("ui_open" if plan.is_open else "ui_close")
		if _flip("plan_btn", plan._btn) and plan.is_open:
			ui("ui_press" if plan._btn != "" else "ui_release")


## has this state changed since it was last asked about? (the first look never counts)
func _flip(k: String, v) -> bool:
	var had := _was.has(k)
	var old = _was.get(k)
	_was[k] = v
	return had and (typeof(old) != typeof(v) or old != v)


func _due(k: String, lo: float, hi: float) -> bool:
	if not _at.has(k):
		_at[k] = snd._t + snd._rng.randf_range(lo * 0.3, hi)
		return false
	if snd._t < float(_at[k]):
		return false
	_at[k] = snd._t + snd._rng.randf_range(lo, hi)
	return true


# ------------------------------------------------------------------ the frame
func tick(dt: float) -> void:
	_screens()
	_slow -= dt
	if _slow <= 0.0:
		_slow = 0.4
		_places()
	_rover(dt)
	_brask()
	_things()
	_mix(dt)


func _mix(dt: float) -> void:
	for n in loops:
		var b: Dictionary = loops[n]
		var top: float = LOOPS[n]
		var tg: float = float(b["t"]) * top * snd.level * _duck
		if snd._muffle > 0.01:
			tg *= 1.0 - 0.6 * snd._muffle
		var fast := 3.0 if n.begins_with("rover") or n.begins_with("tyres") else 0.9
		b["v"] = move_toward(float(b["v"]), tg, dt * fast * maxf(top, 0.1))
		var p: AudioStreamPlayer2D = b["p"]
		if float(b["v"]) < 0.004 or snd.muted:
			if p.playing:
				p.stop()
			continue
		if not p.playing:
			var st := snd._stream(n, 0)
			if st == null:
				continue
			p.stream = st
			p.pitch_scale = clampf(b["pitch"], 0.5, 2.0)
			p.volume_db = linear_to_db(float(b["v"]) * 2.0)
			_place(p, pan_of(b["pos"]))
			p.play(snd._rng.randf() * st.get_length() * 0.8)
			continue
		p.volume_db = linear_to_db(float(b["v"]) * 2.0)
		p.pitch_scale = clampf(b["pitch"], 0.5, 2.0)
		_place(p, pan_of(b["pos"]))


# ------------------------------------------------------------------ places (every 0.4 s)
func _places() -> void:
	var c := snd.ear()
	var c2 := Vector2(c.x, c.z)
	var g: PixelGround = main.ground
	var up := c.y - g.height_at(c.x, c.z)
	var cave: bool = snd._in_cave
	var room: bool = snd.inside_room(c)
	var out := 0.0 if cave else (0.25 if room else 1.0)
	_duck = 1.0
	if snd.sys != null and snd.sys.get("combat") != null and bool(snd.sys.combat.fight()["fighting"]):
		_duck = 0.55                                    # a fight: the world steps back so the shots can be placed
	_weather(c, cave or room or snd._muffle > 0.5)
	# the river: heard from the nearest bend, louder where he stands at the bank
	var best := 9999.0
	var bank = null
	if up < 60.0:
		for i in range(-9, 10):
			var x := c.x + float(i) * 5.0
			if not ValleyMap.creek_on(x):
				continue
			var q := Vector2(x, ValleyMap.creek_z(x))
			var d := q.distance_to(c2)
			if d < best:
				best = d
				bank = Vector3(q.x, c.y, q.y)
	_bed("river", clampf(1.15 - best / 42.0, 0.0, 1.0) ** 1.6 * out * clampf(1.0 - up / 50.0, 0.0, 1.0), 1.0, bank)
	# the forest: leaves move with the wind, a trunk creaks now and then
	var wood := 0.0
	for i in 5:
		var a := TAU * float(i) / 4.0
		var r := 0.0 if i == 4 else 14.0
		wood += 0.2 if g.kinds_at(c.x + cos(a) * r, c.z + sin(a) * r).r > 0.4 else 0.0
	_dry = move_toward(_dry, 0.0 if wood > 0.1 or best < 14.0 or up > 12.0 or ValleyMap.OUTPOST.has_point(c2) else 1.0, 0.1)
	_bed("leaves", wood * (0.35 + 0.65 * wind) * out * _far * clampf(1.0 - up / 70.0, 0.0, 1.0), 0.94 + 0.12 * wind)
	if wood > 0.5 and out > 0.5 and up < 8.0 and _due("creak", 16.0, 50.0):
		one("tree_creak", _around(c, 12.0), 0.6 + 0.4 * wind)
	_town(c, c2, up, room, cave)
	# fires: his own camp, the clearing's, the raiders'
	var fire = null
	var fd := 26.0
	var spots := [ValleyScatter.camp_fire(), V3Combat.CAMP]
	var camp: Dictionary = snd.sys.body.camp if snd.sys != null and snd.sys.get("body") != null else {}
	if not camp.is_empty():
		spots.append(Vector2(camp["x"], camp["z"]))
	for s in spots:
		if s.distance_to(c2) < fd:
			fd = s.distance_to(c2)
			fire = Vector3(s.x, c.y, s.y)
	_bed("fire", (snd._att(fd, 7.0) if fire != null and up < 10.0 else 0.0) * out, 1.0, fire)
	# the cave: a low breath from below, drops in the pools, a stone that lets go somewhere
	_bed("cave_deep", 1.0 if cave else 0.0)
	if cave and _due("drip", 1.8, 6.5):
		one("cave_drip", _around(c, 14.0), snd._rng.randf_range(0.4, 1.0))
	if cave and _due("stone", 30.0, 90.0):
		one("cave_stone", _around(c, 16.0), 0.8)


func _around(c: Vector3, r: float) -> Vector3:
	var a := snd._rng.randf() * TAU
	return c + Vector3(cos(a) * r, 0.0, sin(a) * r)


func _town(c: Vector3, c2: Vector2, up: float, room: bool, cave: bool) -> void:
	var n := 0.0
	var folk = main.get("folk")
	if folk != null and folk.get("awake") and up < 10.0 and not cave:
		for f in folk.folk:
			var nd: Node3D = f["node"]
			if nd.visible:
				n += clampf(1.0 - nd.global_position.distance_to(c) / 18.0, 0.0, 1.0)
	_bed("murmur", clampf((n - 0.6) / 3.0, 0.0, 1.0))
	_bed("room", 1.0 if room else 0.0)
	var wi = main.get("walk_in")
	if wi != null:
		var old: int = _was.get("house", -1)
		if _flip("house", int(wi.cur)):
			var list: Array = main.scatter.inside
			var b := int(wi.cur) if int(wi.cur) >= 0 else old
			if b >= 0 and b < list.size() and not list[b].has("cave"):
				one("house_door")
	if up > 6.0 or room or cave or not ValleyMap.OUTPOST.has_point(c2):
		return
	if _due("sign", 14.0, 40.0):
		one("sign", _around(c, 9.0), 0.4 + 0.6 * wind)
	if _due("awning", 9.0, 28.0):
		one("awning", _around(c, 8.0), 0.35 + 0.65 * wind)
	if n > 0.5 and _due("bench", 18.0, 55.0):
		one("bench", _around(c, 10.0), 0.8)


## rain, fog and thunder come from the weather thread's V3Storm once it has them
func _weather(c: Vector3, roofed: bool) -> void:
	var stm = main.get("storm")
	var rain := 0.0
	var fog := 0.0
	var grit := 0.0
	if stm != null:
		if stm.on and stm.has_method("wind_here"):
			grit = pow(clampf(stm.wind_here(), 0.0, 1.0), 1.5)
		if stm.has_method("rain"):
			rain = clampf(stm.rain(), 0.0, 1.0)
		if stm.has_method("wet_at"):
			roofed = roofed or rain > 0.02 and float(stm.wet_at(c)) < 0.02
		if stm.has_method("fog"):
			fog = clampf(stm.fog(), 0.0, 1.0)
		if not _storm_ok and stm.has_signal("thunder"):
			_storm_ok = true
			stm.connect("thunder", _on_thunder)
	_far = 1.0 - 0.4 * fog
	# a clear day in the open: only the stronger gusts carry a little sand past him
	grit = maxf(grit, clampf(wind - 0.22, 0.0, 0.4) * 0.6 * _dry)
	_bed("grit", grit * (0.0 if roofed else 1.0), 0.95 + 0.1 * grit)
	_bed("rain_ground", rain * (0.0 if roofed else 1.0), 0.95 + 0.1 * rain)
	_bed("rain_roof", rain * (1.0 if roofed and not snd._in_cave else 0.0))


func _on_thunder(dist: float) -> void:
	var close := dist < 700.0
	snd.play("thunder_near" if close else "thunder_far", snd._att(dist, 900.0) * (0.35 if snd._in_cave or snd._muffle > 0.5 else 1.0), 1.0, clampf(dist / 343.0, 0.2, 7.0))


# ------------------------------------------------------------------ the rover
func _rover(dt: float) -> void:
	var rv = main.get("rover")
	if rv == null or not rv.visible:
		for n in ["rover_idle", "rover_drive", "tyres_soft", "tyres_hard", "tyres_wet"]:
			_bed(n, 0.0)
		return
	var p: Vector3 = rv.global_position
	var a := near(p, 16.0)
	var spd := absf(float(rv.speed))
	var on: bool = rv.driving or rv.auto_to != null or spd > 0.3
	if _flip("rover_on", on):
		one("rover_on" if on else "rover_off", p, a)
	var k := clampf(spd / 14.0, 0.0, 1.0)
	_bed("rover_idle", a * (1.0 - 0.6 * k) if on else 0.0, 1.0 + 0.25 * k, p)
	_bed("rover_drive", a * sqrt(k) if on else 0.0, 0.72 + 0.62 * k, p)
	var kd: Color = main.ground.kinds_at(p.x, p.z)
	var roll := a * clampf(spd / 9.0, 0.0, 1.0)
	var wet := kd.g > 0.03
	var hard := not wet and (kd.b > 0.5 or kd.a > 0.5 or Vector2(p.x, p.z).distance_to(ValleyMap.PAD) < ValleyMap.PAD_R)
	var tp := 0.85 + 0.35 * k
	_bed("tyres_wet", roll if wet else 0.0, tp, p)
	_bed("tyres_hard", roll if hard else 0.0, tp, p)
	_bed("tyres_soft", roll if not wet and not hard else 0.0, tp, p)
	# the springs: a knock when the body is thrown, not at every ripple
	var v: float = rv._vy
	if absf(v - _bump_v) > 1.1 and spd > 1.0 and snd._t > float(_at.get("bump", 0.0)):
		_at["bump"] = snd._t + 0.35
		one("rover_bump", p, a * clampf(absf(v - _bump_v) / 2.5, 0.4, 1.0))
	_bump_v = lerpf(_bump_v, v, minf(dt * 8.0, 1.0))
	if _flip("rover_seats", rv.seats.filter(func(s): return s != "").size()):
		one("rover_climb", p, a)
	if _flip("rover_ping", rv._ping_t >= 0.0) and rv._ping_t >= 0.0:
		one("scan", p, a)


# ------------------------------------------------------------------ the Brask: ramp, legs, switches (never her engine)
func _brask() -> void:
	var p: Vector3 = main._ship_at if main._parked else snd.ear()
	var a := near(p, 30.0) if main._parked else 1.0
	if _flip("ramp", main._ramp_move > 0.0) and main._ramp_move > 0.0:
		at("ramp_down" if main._ramp_want else "ramp_up", p, a * 1.3)
	if _flip("engines", main.engines_on) and main.aboard_parked:
		one("breakers_on" if main.engines_on else "breakers_off")
	var sh = main.get("ship")
	if sh != null and sh.get("gear") != null:
		var gr: float = sh.gear
		var moving: bool = absf(gr - float(_was.get("gear_v", gr))) > 0.0004
		_was["gear_v"] = gr
		if moving and snd._t > float(_at.get("gear", 0.0)):
			at("gear", null, 1.0)
		if moving:
			_at["gear"] = snd._t + 0.5
	else:
		_was.erase("gear_v")
	var core = main.get("core")
	if core != null and _flip("pods", int(core.ho_dir)) and int(core.ho_dir) != 0:
		one("pods")


# ------------------------------------------------------------------ what he does with his hands
func _things() -> void:
	var play = snd.sys
	if play == null or snd._t < 3.0:                # the save is still being read in
		return
	if _flip("torch", main.torch_off):
		one("torch")
	var body = play.get("body")
	if body != null:
		var was: int = _was.get("canteen", body.canteen)
		if _flip("canteen", int(body.canteen)):
			one("drink" if int(body.canteen) < was else "fill")
		var fed: float = _was.get("food", body.food)
		_was["food"] = body.food
		if body.food > fed + 0.1:
			one("item")
		if _flip("camp", body.camp.is_empty()):
			one("tent")
	var world = play.get("world")
	if world != null and world.get("last_scan") is Dictionary and _flip("scan", world.last_scan.get("t", -1.0)):
		one("scan")
	var kit = play.get("kit")
	if kit != null:
		var n: int = kit.pack.count("chalk")
		var had: int = _was.get("chalk", n)
		if _flip("chalk", n) and n < had:
			one("chalk")
		var load: float = kit.carried_kg()
		if _flip("load", snappedf(load, 0.05)) and snd._t > float(_at.get("load", 0.0)):
			_at["load"] = snd._t + 0.4
			one("item")
	# hand over hand on a rope
	var cv = play.get("cave")
	var gr = play.get("ground")
	var roped: bool = cv != null and (cv.doing != "" or cv.deep != null and cv.deep.on_rope) or gr != null and gr.on_rope
	if roped and snd._t > float(_at.get("rope", 0.0)):
		_at["rope"] = snd._t + snd._rng.randf_range(0.9, 1.4)
		one("rope")


# ------------------------------------------------------------------ feet: what Version 2's steps do not know
## surf = the water thread's V3Surface.of(cs) ({} without it). Returns true when the step is all done here.
func step(cs, p: Vector3, own: bool, run: bool, k: Color, surf: Dictionary) -> bool:
	var pos = null if own else p
	var d := p.distance_to(snd.ear())
	var vol := (1.0 if own else 0.55 * clampf(1.0 - d / FEET_R, 0.0, 1.0)) * (1.15 if run else 0.9)
	if vol < 0.03:
		return true
	if int(main.get("stance_pick")) == 1 and own:
		vol *= 0.6
	if bool(surf.get("swim", false)) or String(cs.move) in ["swim", "tread"]:
		one("swim", pos, vol)
		return true
	var deep: float = maxf(float(surf.get("depth", 0.0)), 0.0) if surf.has("depth") else k.g * 2.0
	if deep > 0.45:
		one("wade", pos, vol)
		return true
	if deep > 0.05:
		one("splash_step", pos, vol)
		return true
	if float(surf.get("mud", 0.0)) > 0.4:
		one("mud_step", pos, vol)
		if snd._rng.randf() < 0.4:
			one("mud_pull", pos, vol)
		return true
	if float(surf.get("wet", 0.0)) > 0.3 and float(surf.get("line", 0.0)) > 0.1:
		one("boot_wet", pos, vol)                       # over the dry step
	if own and run and snd._rng.randf() < 0.5:
		one("straps", null, 1.0)
	if snd._in_cave:
		one("step_cave", pos, vol)
		return true
	if k.r > 0.4:
		if snd._rng.randf() < 0.12:
			one("twig", pos, vol)
	if own and _in_brush(p):
		one("brush", null, vol)
	return false


func _in_brush(p: Vector3) -> bool:
	if main != null and main.get("grass") != null and main.grass.tall_at(Vector2(p.x, p.z)) > 0.3:
		return true
	var pr = snd.sys.get("props") if snd.sys != null else null
	if pr == null:
		return false
	for e in pr.near(Vector2(p.x, p.z), 1.0):
		if e is Dictionary and String(e.get("cls", "")) == "brush" and (e["pos"] as Vector2).distance_to(Vector2(p.x, p.z)) < maxf(float(e.get("r", 0.5)), 0.5):
			return true
	return false


## in and out of deep water
func swim_edge(now: bool, pos) -> void:
	one("splash_in" if now else "drip_off", pos)
