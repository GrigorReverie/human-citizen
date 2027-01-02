class_name V3Sound
extends Node
## Version 3's own sounds on top of Version 2's kit (12-29): the buttons and the wrist device ("Worn mechanical
## clicks", Grigor 12-24), Halden, the open valley, the forest, the river, the rover, the Brask's switches, the cave,
## wet and muddy boots, the crew's steps, the camp and what he takes in his hand.
##
## PixelSound owns it (snd) and calls tick(); the game itself is only watched, so almost nothing calls in here:
##   touch(role, down, moved)   from the HUD's touches (pixel/ui/v3_hud.gd _click)
##   one("rover_horn")          from the horn
## Two sets of files. pixel/sound/v3/: made from maths (tools/sound/make_v3_sounds.py), the buttons and small things.
## pixel/sound/rich/: real recordings, free to use, cut and layered (tools/sound/make_v3_rich.py, 12-30, Grigor: "a bit
## too simple for the game ... should be a bit more evolved"): wind, water, leaves, town, rain, cave, steps, rover. On the
## phone they ride in their own small pack (outfit_sound.pck) and come in a few seconds after the start.
##
## How a place is built (12-30): never one loop. A low body and a bright part that fade apart with distance (the river),
## the same long recording heard twice from two sides (WIDE), things that sit somewhere and are heard from there (SPOTS),
## and gusts that travel over him and move the grass, the leaves and the awnings as they pass. The hour, the weather, how
## high and how deep he is change the mix.
##
## His rules, still standing: calm and low, no animal sounds, no suit sounds, no ships passing far off, his music keeps
## playing. The Brask's engine stays silent (12-18, "too intrusive"); only her ramp, legs and switches are heard.
##
## Left and right: a sound with a place plays through an AudioStreamPlayer2D set beside the screen's middle. That works
## on the Master bus in the web build, which bus effects do not (see GameSound's web lesson).

const DIR := "res://pixel/sound/v3/"
const DIR_RICH := "res://pixel/sound/rich/"
## name: [variants, volume]. Volumes come from measured loudness (as a phone speaker plays them), set beside
## Version 2's steps and wind.
const KIT := {
	"boot_wet": [2, 0.13], "breakers_off": [1, 0.38], "breakers_on": [1, 0.40], "brush": [3, 0.08],
	"chalk": [1, 0.15], "drink": [1, 0.18], "drip_off": [1, 0.09], "fill": [1, 0.12],
	"item": [3, 0.20], "mud_pull": [2, 0.11], "pack": [2, 0.12], "pods": [1, 0.36],
	"rope": [2, 0.16], "rover_climb": [2, 0.34], "rover_horn": [1, 0.30],
	"rover_off": [1, 0.41], "rover_on": [1, 0.49], "scan": [1, 0.18],
	"straps": [2, 0.08], "tent": [1, 0.12], "torch": [1, 0.20], "twig": [2, 0.13], "ui_close": [1, 0.29],
	"ui_confirm": [1, 0.45], "ui_open": [1, 0.35], "ui_press": [3, 0.33], "ui_release": [2, 0.17],
	"ui_ring": [1, 0.33], "ui_tab": [2, 0.35], "ui_tick": [1, 0.13],
	# real recordings: all equally loud as files, so these numbers are how loud a thing is
	"branch": [3, 0.10], "cave_drip": [6, 0.15], "cave_stone": [3, 0.15], "crate": [3, 0.10], "dishes": [3, 0.08],
	"drop": [4, 0.10], "gurgle": [4, 0.10], "gust": [3, 0.24], "hinge": [2, 0.08], "house_door": [2, 0.28],
	"inside": [3, 0.10], "mud_step": [4, 0.26], "rover_bump": [4, 0.36], "rustle": [3, 0.17], "ship_tick": [3, 0.08],
	"shot_tail": [2, 0.16], "splash_in": [1, 0.36], "splash_step": [4, 0.26], "st_deck": [6, 0.23], "st_dust": [6, 0.16],
	"st_floor": [6, 0.27], "st_gravel": [6, 0.25], "st_hard": [6, 0.22], "st_grass": [6, 0.13], "st_litter": [6, 0.16], "step_cave": [4, 0.20],
	"step_deep": [4, 0.20], "stone": [4, 0.12], "swim": [2, 0.25], "thunder": [3, 0.42], "timber": [3, 0.11],
	"wade": [3, 0.22], "work": [6, 0.10],
}
const LOOPS := {
	"grit": 0.09,
	"cave_deep": 0.12, "cave_water": 0.16, "fire": 0.24, "flap": 0.11, "genset": 0.13, "grass": 0.17, "hum_box": 0.09,
	"leaves": 0.22, "murmur": 0.13, "rain_ground": 0.21, "rain_leaves": 0.22, "rain_roof": 0.22, "rattle": 0.10,
	"river": 0.30, "river_far": 0.20, "room": 0.13, "rover_drive": 0.26, "rover_idle": 0.22, "rover_pull": 0.30,
	"ship_air": 0.08, "sizzle": 0.10, "trickle": 0.12, "tyres_hard": 0.24, "tyres_soft": 0.26, "tyres_wet": 0.24,
	"wind_body": 0.21,
}
## the files that are recordings (pixel/sound/rich/)
const RICH := ["branch", "cave_drip", "cave_stone", "crate", "dishes", "drop", "gurgle", "gust", "hinge", "house_door", "inside",
	"mud_step", "rover_bump", "rustle", "ship_tick", "shot_tail", "splash_in", "splash_step", "st_deck", "st_dust", "st_floor",
	"st_grass", "st_gravel", "st_hard", "st_litter", "step_cave", "step_deep", "stone", "swim", "thunder", "timber", "wade", "work",
	"cave_deep", "cave_water", "fire", "flap", "genset", "grass", "hum_box", "leaves", "murmur", "rain_ground", "rain_leaves",
	"rain_roof", "rattle", "river", "river_far", "room", "rover_drive", "rover_idle", "rover_pull", "ship_air", "sizzle",
	"trickle", "tyres_hard", "tyres_soft", "tyres_wet", "wind_body"]
## heard from both sides at once: the same long recording from two places in it, how far apart (0..1)
const WIDE := {"wind_body": 0.7, "grass": 0.9, "leaves": 0.85, "rain_ground": 0.8, "rain_leaves": 0.85, "murmur": 0.45, "cave_deep": 0.6}
## these are in there with him, so the hull does not dampen them
const INDOORS := ["room", "ship_air", "cave_deep", "cave_water", "rover_idle", "rover_drive", "rover_pull", "rattle"]
## things in the valley with a sound of their own: [loop, x, z, m where it is half as loud, how loud, from hour, to hour].
## Places as in pixel/valley_scatter.gd. One of each kind sounds at a time: the one heard best.
const SPOTS := [
	["genset", 124.0, 2.0, 7.0, 1.0, 0.0, 24.0], ["genset", 50.0, -27.5, 4.0, 0.6, 8.0, 21.0], ["genset", 13.0, 26.0, 6.0, 0.9, 6.0, 22.0],
	["genset", 176.0, -44.0, 6.0, 0.8, 7.0, 20.0],
	["hum_box", 128.0, -24.5, 5.0, 1.0, 0.0, 24.0], ["hum_box", 103.0, -3.0, 6.0, 0.9, 7.0, 18.5], ["hum_box", 90.0, -54.0, 6.0, 0.9, 0.0, 24.0],
	["hum_box", 106.0, -54.0, 6.0, 0.9, 0.0, 24.0], ["hum_box", 54.0, -20.0, 3.0, 0.7, 0.0, 24.0], ["hum_box", 70.0, -19.8, 3.0, 0.7, 0.0, 24.0],
	["hum_box", -150.0, -40.0, 7.0, 1.0, 0.0, 24.0], ["hum_box", 86.0, -19.1, 4.0, 0.6, 18.5, 6.0], ["hum_box", 106.0, -19.1, 4.0, 0.6, 18.5, 6.0],
	["hum_box", 126.0, -19.1, 4.0, 0.6, 18.5, 6.0], ["hum_box", 148.0, -19.1, 4.0, 0.6, 18.5, 6.0], ["hum_box", 62.0, -19.1, 4.0, 0.6, 18.5, 6.0],
	["trickle", 146.0, -10.0, 4.0, 1.0, 0.0, 24.0], ["trickle", 111.0, -27.0, 3.0, 0.5, 6.0, 21.0], ["trickle", 80.0, 15.7, 4.0, 0.9, 0.0, 24.0],
	["trickle", 112.5, 14.0, 4.0, 0.8, 0.0, 24.0], ["trickle", 49.4, -33.1, 3.0, 0.7, 7.0, 21.0],
	["sizzle", 46.0, -33.1, 4.5, 1.0, 10.0, 14.5], ["sizzle", 46.0, -33.1, 4.5, 1.0, 17.0, 22.5], ["sizzle", 144.0, -31.0, 5.0, 0.7, 17.0, 23.0],
	["flap", 39.1, -33.1, 5.0, 0.9, 0.0, 24.0], ["flap", 47.0, -37.5, 5.0, 1.0, 0.0, 24.0], ["flap", 103.0, -22.5, 6.0, 1.0, 0.0, 24.0],
	["flap", 121.5, -27.0, 5.0, 0.8, 0.0, 24.0], ["flap", 146.5, 6.5, 5.0, 1.0, 0.0, 24.0], ["flap", -37.0, 15.0, 6.0, 1.0, 0.0, 24.0], ["flap", 41.0, -41.0, 6.0, 1.0, 0.0, 24.0],
]
## what happens there now and then: [sound, x, z, m, how loud, from hour, to hour, seconds between, at least and at most]
const ACTS := [
	["work", 157.0, -34.0, 14.0, 1.0, 7.5, 19.0, 9.0, 26.0], ["work", 114.0, -36.0, 13.0, 0.9, 8.0, 18.0, 14.0, 40.0], ["work", 46.0, -25.5, 9.0, 0.7, 9.0, 18.0, 18.0, 45.0],
	["dishes", 143.0, -32.0, 11.0, 1.0, 11.0, 14.5, 7.0, 22.0], ["dishes", 143.0, -32.0, 11.0, 1.0, 17.0, 23.5, 6.0, 20.0], ["dishes", 46.5, -32.0, 8.0, 0.8, 10.0, 21.0, 12.0, 34.0],
	["crate", 126.0, -48.0, 12.0, 1.0, 7.0, 19.0, 16.0, 48.0], ["crate", 172.0, -36.0, 13.0, 1.0, 7.0, 19.0, 14.0, 40.0], ["crate", 40.0, -29.5, 9.0, 0.8, 8.0, 19.0, 18.0, 50.0],
	["hinge", 39.0, -11.5, 8.0, 1.0, 0.0, 24.0, 14.0, 40.0], ["hinge", 32.0, -46.0, 10.0, 0.9, 0.0, 24.0, 20.0, 60.0], ["hinge", 112.5, 14.0, 12.0, 1.0, 0.0, 24.0, 7.0, 18.0],
	["hinge", 25.0, -25.0, 9.0, 0.8, 0.0, 24.0, 22.0, 70.0], ["hinge", 146.0, -6.0, 9.0, 0.7, 0.0, 24.0, 24.0, 70.0],
]
const HOUSES := [Vector2(78, -33), Vector2(97, -40), Vector2(114, -37), Vector2(140, -38), Vector2(136, -2), Vector2(153, -3), Vector2(60, -33), Vector2(126, -54), Vector2(157, -38)]
const CANTINA := Vector2(140, -36)
const PAN := 0.55                ## how far a sound may sit to one side (1 = one ear only)
const PAN_AT := 16.0             ## m to the side where that is reached
const POOL := 12
const FEET_R := 26.0             ## m: the crew's and raiders' steps are heard this far
const BUTTONS := ["btn", "sqbtn", "hbtn", "foot", "chip", "phase", "cmdui", "ring"]
const LIGHT := ["mark", "device", "close"]

var snd: PixelSound
var main: Node3D
var ui_level := 1.0              ## the buttons' own level (for a settings row)
var wind := 0.0                  ## 0..1, set by PixelSound's wind
var loops := {}                  ## name -> {ps: its players, v, t, pitch, pos, pan}
var rich := false                ## the recordings are here (at once on a computer, a little later on the phone)
var swell := 0.0                 ## 0..1: a gust is over him right now
var _pool: Array[AudioStreamPlayer2D] = []
var web: V3WebSound = null       ## the phone's own player (null = the engine plays)
var _was := {}                   ## last seen states, to hear them change
var _at := {}                    ## name -> when it may sound again
var _slow := 0.0
var _duck := 1.0
var _far := 1.0                  ## fog dampens what is far
var _last_ui := -1.0
var _dry := 0.0                  ## 1 = open sand round him, 0 = forest, water, town
var _storm_ok := false
var _bump_v := 0.0
var _lastv := {}                 ## name -> the variant played last, so none comes twice in a row
var _sweeps: Array = []          ## sounds that move: [player, from, to, seconds, length]
var _inv := Transform2D()
var _size := Vector2.ZERO
var _ask := 0.0
var _gust_t := 6.0
var _gust_at := -1.0             ## seconds into the gust that is passing, -1 = none
var _gust_side := 1.0
var _open := 1.0                 ## 1 = under the sky, 0 = in a room, the cave, the ship
var _wood := 0.0
var _load := 0.0
var _rough := 0.0
var _wet_g := 0.0
var _cave_pools: Array = []
var _pools_of := ""


func setup(s: PixelSound) -> void:
	snd = s
	main = s.main
	name = "V3Sound"
	if OS.has_feature("web"):
		web = V3WebSound.new()
		if web.js == null:
			web = null
	for i in POOL:
		_pool.append(_player())
	for n in LOOPS:
		var ps := [_player()]
		if WIDE.has(n):
			ps.append(_player())
		loops[n] = {"ps": ps, "v": 0.0, "t": 0.0, "pitch": 1.0, "pos": null, "pan": 0.0}


func _player() -> AudioStreamPlayer2D:
	var p := AudioStreamPlayer2D.new()
	p.max_distance = 1.0e6
	p.panning_strength = 2.0       # times the engine's own 0.5: one full width from the middle = one ear
	add_child(p)
	return p


static func files(only_rich := false) -> Array:
	var out := []
	for n in KIT:
		if (n in RICH) == only_rich:
			for v in int(KIT[n][0]):
				out.append([n, v])
	for n in LOOPS:
		if (n in RICH) == only_rich:
			out.append([n, 0])
	return out


static func path_of(n: String, v: int) -> String:
	return "%s%s_%d.res" % [DIR_RICH if n in RICH else DIR, n, v]


## on the phone the recordings are a small pack of their own, fetched once the game runs
func _fetch(dt: float) -> void:
	_ask -= dt
	if rich or _ask > 0.0:
		return
	_ask = 1.0
	if OutfitPack.fetch("sound", path_of("river", 0)):
		rich = true
		snd._queue.append_array(files(true))


func stop_all() -> void:
	for p in _pool:
		p.stop()
	for n in loops:
		for p in loops[n]["ps"]:
			p.stop()
	if web != null:
		web.hush()


# ------------------------------------------------------------------ playing
## where on the way from left (-1) to right (1) a place is heard
func pan_of(pos) -> float:
	if pos == null:
		return 0.0
	if pos is float:                                          # already a side
		return pos
	var cam := main.get_viewport().get_camera_3d()
	if cam == null:
		return 0.0
	return clampf(cam.global_transform.basis.x.dot((pos as Vector3) - snd.ear()) / PAN_AT, -1.0, 1.0) * PAN


func _place(p: AudioStreamPlayer2D, pan: float) -> void:
	p.position = _inv * (_size * 0.5 + Vector2(pan * 0.5 * _size.x, 0.0))


## any one-shot, Version 2's or 3's, at a place (null = the middle). vol already holds how far away it is.
func at(n: String, pos, vol := 1.0, pitch := 1.0, v := -1, to := NAN) -> AudioStreamPlayer2D:
	if snd.muted:
		return null
	var nv: int = KIT[n][0] if KIT.has(n) else SoundKit.variants_of(n)
	var base: float = KIT[n][1] if KIT.has(n) else GameSound.VOL.get(n, GameSound.VOL["step"] if n.begins_with("step_") else 0.3)
	var lin := base * vol * snd.level * (ui_level if n.begins_with("ui_") else 1.0)
	if lin < 0.004:
		return null
	if v < 0:
		v = snd._rng.randi() % nv
		if nv > 1 and v == int(_lastv.get(n, -1)):
			v = (v + 1 + snd._rng.randi() % (nv - 1)) % nv
		_lastv[n] = v
	var st := snd._stream(n, v)
	if st == null:
		return null
	snd.heard[n] = int(snd.heard.get(n, 0)) + 1
	if web != null and web.has("%s:%d" % [n, v]):
		web.shot("%s:%d" % [n, v], lin, pan_of(pos), pitch, to)
		return null
	var p := _free()
	p.stream = st
	_place(p, pan_of(pos))
	p.volume_db = linear_to_db(lin * 2.0)       # the middle of a 2D player is half as loud as a plain one
	p.pitch_scale = pitch
	p.play()
	return p


## one that travels: from one side (pan -1..1) to the other while it plays
func sweep(n: String, from: float, to: float, vol := 1.0, pitch := 1.0) -> void:
	var p := at(n, from if web != null else null, vol, pitch, -1, to)
	if p != null:
		_place(p, from)
		_sweeps.append([p, from, to, 0.0, p.stream.get_length() / pitch, p.stream])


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
	_size = main.get_viewport().get_visible_rect().size
	_inv = get_viewport().get_canvas_transform().affine_inverse()
	_fetch(dt)
	if web != null:
		web.tick(dt)
	_screens()
	_slow -= dt
	if _slow <= 0.0:
		_slow = 0.4
		_places()
	_gusts(dt)
	_rover(dt)
	_brask()
	_things()
	if snd.sys != null and snd.sys.get("mine") != null:
		snd.sys.mine.hum(self)               # the mining beam
	_mix(dt)


## Wind comes in gusts that cross him: heard on one side first, then the grass, the leaves and the cloth answer, then it
## is gone on the other side. The stronger the wind, the sooner the next.
func _gusts(dt: float) -> void:
	var i := 0
	while i < _sweeps.size():
		var w: Array = _sweeps[i]
		w[3] += dt
		if w[3] >= w[4] or not w[0].playing or w[0].stream != w[5]:
			_sweeps.remove_at(i)
			continue
		_place(w[0], lerpf(w[1], w[2], smoothstep(0.1, 0.9, w[3] / w[4])))
		i += 1
	if _gust_at >= 0.0:
		var was := _gust_at
		_gust_at += dt
		swell = smoothstep(0.6, 2.4, _gust_at) * (1.0 - smoothstep(3.0, 6.5, _gust_at))
		if was < 1.7 and _gust_at >= 1.7 and _open > 0.5:
			var c := snd.ear() + Vector3(_gust_side * -4.0, 0.0, 0.0)
			if _wood > 0.3:
				one("rustle", _around(c, 6.0), 0.5 + 0.8 * wind)
				if snd._rng.randf() < 0.45:
					one("timber", _around(c, 12.0), 0.5 + 0.6 * wind)
		if _gust_at > 6.5:
			_gust_at = -1.0
			swell = 0.0
		return
	_gust_t -= dt * (0.6 + 2.2 * wind)
	if _gust_t <= 0.0:
		_gust_t = snd._rng.randf_range(7.0, 18.0)
		if _open > 0.5 and wind > 0.12:
			_gust_at = 0.0
			_gust_side = -1.0 if snd._rng.randf() < 0.8 else 1.0            # mostly from the same side: the valley has a wind
			sweep("gust", _gust_side * 0.8, -_gust_side * 0.8, 0.45 + 0.75 * wind, 0.88 + 0.24 * snd._rng.randf())


func _mix(dt: float) -> void:
	for n in loops:
		var b: Dictionary = loops[n]
		if float(b["t"]) <= 0.0 and float(b["v"]) <= 0.0:
			continue
		var top: float = LOOPS[n]
		var tg: float = float(b["t"]) * top * snd.level * _duck
		if snd._muffle > 0.01 and not n in INDOORS:
			tg *= 1.0 - 0.7 * snd._muffle
		var fast := 3.0 if n.begins_with("rover") or n.begins_with("tyres") else 0.9
		b["v"] = move_toward(float(b["v"]), tg, dt * fast * maxf(top, 0.1))
		if web != null and web.has(n + ":0"):
			if float(b["v"]) < 0.004 or snd.muted:
				web.loop(n + ":0", 0.0)
				if tg <= 0.0:
					b["v"] = 0.0
				continue
			b["pan"] = move_toward(float(b["pan"]), pan_of(b["pos"]), dt * 0.7)
			web.loop(n + ":0", b["v"], b["pan"], clampf(b["pitch"], 0.5, 2.0), float(WIDE.get(n, 0.0)))
			continue
		var ps: Array = b["ps"]
		if float(b["v"]) < 0.004 or snd.muted:
			if ps[0].playing:
				for p in ps:
					p.stop()
			if tg <= 0.0:
				b["v"] = 0.0
			continue
		var pan := pan_of(b["pos"])
		var fresh: bool = not ps[0].playing
		if fresh:
			var st := snd._stream(n, 0)
			if st == null:
				continue
			var from := snd._rng.randf()
			for i in ps.size():
				ps[i].stream = st
				ps[i].play(fposmod(from + 0.43 * i, 1.0) * st.get_length() * 0.98)
			b["pan"] = pan
		b["pan"] = move_toward(float(b["pan"]), pan, dt * 0.7)                # a new nearest one is not a jump
		var db := linear_to_db(float(b["v"]) * (2.0 if ps.size() == 1 else 1.42))
		var pitch := clampf(b["pitch"], 0.5, 2.0)
		for i in ps.size():
			var p: AudioStreamPlayer2D = ps[i]
			if absf(p.volume_db - db) > 0.05 or fresh:
				p.volume_db = db
			var k := pitch * (1.0 - 0.035 * i)
			if absf(p.pitch_scale - k) > 0.002:
				p.pitch_scale = k
			_place(p, b["pan"] if ps.size() == 1 else clampf(float(b["pan"]) + float(WIDE[n]) * (1.0 if i == 0 else -1.0), -1.0, 1.0))


# ------------------------------------------------------------------ places (every 0.4 s)
func hour_in(from: float, to: float) -> bool:
	var h: float = main.hour
	return h >= from and h < to if from <= to else h >= from or h < to


func _places() -> void:
	var c := snd.ear()
	var c2 := Vector2(c.x, c.z)
	var g: PixelGround = main.ground
	var up := c.y - g.height_at(c.x, c.z)
	var cave: bool = snd._in_cave
	var room: bool = snd.inside_room(c)
	var hull := snd._muffle > 0.5
	var out := 0.0 if cave else (0.22 if room else 1.0)
	_open = 0.0 if cave or room or hull else 1.0
	var low := clampf(1.0 - up / 50.0, 0.0, 1.0)              # 1 on the ground, 0 from 50 m up
	var night := 1.0 if hour_in(20.5, 5.5) else 0.0
	_duck = 1.0
	if snd.sys != null and snd.sys.get("combat") != null and bool(snd.sys.combat.fight()["fighting"]):
		_duck = 0.55                                    # a fight: the world steps back so the shots can be placed
	# the forest round him
	var wood := 0.0
	for i in 5:
		var a := TAU * float(i) / 4.0
		var r := 0.0 if i == 4 else 14.0
		wood += 0.2 if g.kinds_at(c.x + cos(a) * r, c.z + sin(a) * r).r > 0.4 else 0.0
	_wood = wood if up < 40.0 and not cave else 0.0
	var town: bool = ValleyMap.OUTPOST.has_point(c2)
	_weather(c, cave or room or hull)
	# the river: the bubbling of it close by, and a low rush that carries much further, from further down its bed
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
	var stm = main.get("storm")
	var high: float = clampf(stm.creek_up(), 0.0, 1.0) if stm != null and stm.has_method("creek_up") else 0.0
	_bed("river", clampf(1.12 - best / 26.0, 0.0, 1.0) ** 2.0 * out * low * (1.0 + 0.25 * high), 1.0 - 0.06 * high, bank)
	var down = null
	if bank != null:
		var fx: float = bank.x + (16.0 if ValleyMap.creek_on(bank.x + 16.0) else -16.0)
		down = Vector3(fx, c.y, ValleyMap.creek_z(fx))
	_bed("river_far", clampf(1.1 - best / 58.0, 0.0, 1.0) ** 1.5 * out * low * (1.0 + 0.5 * high), 0.97, down)
	if best < 11.0 and _open > 0.5 and up < 5.0 and _due("gurgle", 1.6, 6.0):
		one("gurgle", bank + Vector3(snd._rng.randf_range(-7, 7), 0, 0), clampf(1.2 - best / 11.0, 0.3, 1.0))
	# wind, in three parts: the body of it, grass and scrub, and the crowns of the trees
	_dry = move_toward(_dry, 0.0 if wood > 0.1 or best < 14.0 or up > 12.0 or town else 1.0, 0.1)
	var open := 1.0 - 0.45 * wood - (0.3 if town else 0.0)
	_bed("wind_body", (0.13 + 0.87 * pow(wind, 1.2)) * open * out * (1.0 - 0.15 * night), 0.86 + 0.26 * wind + 0.05 * swell)
	_bed("grass", (0.14 + 0.62 * wind + 0.5 * swell * (0.4 + wind)) * (1.0 - 0.75 * wood) * (0.45 if town else 1.0) * out * low * _far * (1.0 - 0.25 * night) if _open > 0.5 else 0.0, 0.94 + 0.1 * wind)
	_bed("leaves", _wood * (0.28 + 0.6 * wind + 0.55 * swell * (0.4 + wind)) * out * _far * clampf(1.0 - up / 70.0, 0.0, 1.0), 0.93 + 0.1 * wind)
	if wood > 0.5 and _open > 0.5 and up < 8.0:
		if _due("creak", 14.0, 40.0):
			one("timber", _around(c, 12.0), 0.5 + 0.5 * wind)
		if _due("branch", 22.0, 75.0):
			one("branch", _around(c, 15.0), 0.8)
		if _due("rustle", 7.0, 20.0):
			one("rustle", _around(c, 9.0), 0.25 + 0.5 * wind)
	_spots(c, c2, up, room or cave or hull)
	_town(c, c2, up, room, cave)
	# fires: his own camp, the clearing's, the raiders'
	var fire = null
	var fd := 26.0
	var spots := [ValleyScatter.camp_fire(), V3Combat.CAMP]
	var camp: Dictionary = snd.sys.body.camp if snd.sys != null and snd.sys.get("body") != null else {}
	if not camp.is_empty():
		spots.append(Vector2(camp["x"], camp["z"]))
	var cs = snd.sys.get("camp") if snd.sys != null else null
	if cs != null and cs.has_method("lit") and cs.lit():
		spots.append(cs.fire)
	for s in spots:
		if s.distance_to(c2) < fd:
			fd = s.distance_to(c2)
			fire = Vector3(s.x, c.y, s.y)
	_bed("fire", (snd._att(fd, 6.0) if fire != null and up < 10.0 else 0.0) * out, 1.0, fire)
	_cave(c, c2, cave)
	# inside the ship: air in the vents, a panel that ticks as it cools. Dead batteries, no air.
	var aboard := 0.0
	if hull:
		aboard = 1.0
	elif main.captain.visible and main.in_ship(c) in ["hold", "cabin"]:
		aboard = 0.6
	var sh = snd.sys.get("wear") if snd.sys != null else null
	if sh != null and sh.get("batt") != null and float(sh.batt) < 0.02:
		aboard = 0.0
	_bed("ship_air", aboard)
	if aboard > 0.0 and _due("ship_tick", 9.0, 34.0):
		one("ship_tick", _around(c, 6.0), 0.9)


## the cave: a low breath out of its mouth and from below, water running somewhere, drops in the pools, a stone that
## lets go. The deeper he is, the longer everything rings.
func _cave(c: Vector3, c2: Vector2, cave: bool) -> void:
	var mouth := CaveSite.mouth()
	var cn: float = snd._cave_near * snd._cave_near
	_bed("cave_deep", 1.0 if cave else 0.7 * cn, 1.0 - 0.12 * _deep(), null if cave else Vector3(mouth.x, c.y, mouth.y))
	if not cave:
		_bed("cave_water", 0.0)
		return
	if _pools_of != CaveSite.id:
		_pools_of = CaveSite.id
		_cave_pools.clear()
		for sh in main.scatter.cave.get("spec", {}).get("water", []):
			_cave_pools.append(V3Cave.pt((sh[1] + sh[3]) * 0.5, (sh[2] + sh[4]) * 0.5) if sh[0] == "s" else V3Cave.pt(sh[1], sh[2]))
	var pool = null
	var pd := 60.0
	for q in _cave_pools:
		if q.distance_to(c2) < pd:
			pd = q.distance_to(c2)
			pool = Vector3(q.x, c.y, q.y)
	_bed("cave_water", snd._att(pd, 9.0) if pool != null else 0.0, 1.0, pool)
	if _due("drip", 1.4, 5.5):
		var near_pool: bool = pool != null and pd < 14.0 and snd._rng.randf() < 0.6
		one("cave_drip", _around(pool if near_pool else c, 4.0 if near_pool else 14.0), snd._rng.randf_range(0.35, 1.0))
	if _due("stone", 26.0, 80.0):
		one("cave_stone", _around(c, 16.0), 0.8)


func _deep() -> float:
	var wi = main.get("walk_in")
	return float(wi.deep) if wi != null and wi.get("deep") != null else 0.0


## the things of SPOTS and ACTS he is close enough to hear
func _spots(c: Vector3, c2: Vector2, up: float, shut: bool) -> void:
	var now := {}
	if up < 14.0 and not shut:
		for i in SPOTS.size():
			var e: Array = SPOTS[i]
			var d := c2.distance_to(Vector2(e[1], e[2]))
			if d > float(e[3]) * 6.0 or not hour_in(e[5], e[6]):
				continue
			var a: float = snd._att(d, e[3]) * float(e[4]) * (1.0 - d / (float(e[3]) * 6.0))
			if i == int(_was.get("spot_" + e[0], -1)):
				a *= 1.25                                     # stay with the one he hears already
			if a > float(now.get(e[0], [0.0])[0]):
				now[e[0]] = [a, i]
	for n in ["genset", "hum_box", "trickle", "sizzle", "flap"]:
		if not now.has(n):
			_bed(n, 0.0, 1.0, loops[n]["pos"])
			_was.erase("spot_" + n)
			continue
		var e: Array = SPOTS[now[n][1]]
		_was["spot_" + n] = now[n][1]
		var k := minf(now[n][0], 1.0)
		if n == "flap":
			k *= clampf(0.1 + 1.1 * wind + 0.9 * swell, 0.0, 1.3)
		_bed(n, k, 0.92 + 0.16 * wind if n == "flap" else 1.0, Vector3(e[1], c.y, e[2]))
	if up > 8.0 or shut:
		return
	for i in ACTS.size():
		var e: Array = ACTS[i]
		var d := c2.distance_to(Vector2(e[1], e[2]))
		if d < float(e[3]) * 3.0 and hour_in(e[5], e[6]) and _due("act%d" % i, e[7], e[8]):
			one(e[0], Vector3(e[1], c.y, e[2]), snd._att(d, e[3]) * float(e[4]) * (0.5 + 0.7 * wind if e[0] == "hinge" else 1.0))


func _around(c: Vector3, r: float) -> Vector3:
	var a := snd._rng.randf() * TAU
	return c + Vector3(cos(a) * r, 0.0, sin(a) * r)


func _town(c: Vector3, c2: Vector2, up: float, room: bool, cave: bool) -> void:
	var n := 0.0
	var mid := Vector3.ZERO
	var folk = main.get("folk")
	if folk != null and folk.any_awake() and up < 10.0 and not cave:
		for f in folk.folk:
			var nd: Node3D = f["node"]
			if nd.visible:
				var k := clampf(1.0 - nd.global_position.distance_to(c) / 18.0, 0.0, 1.0)
				n += k
				mid += nd.global_position * k
	var talk := clampf((n - 0.6) / 3.0, 0.0, 1.0)
	if talk > 0.0:
		mid /= n
	# the cantina fills up in the evening: loud inside, through the wall outside
	if up < 10.0 and not cave and hour_in(16.5, 24.0):
		var d := c2.distance_to(CANTINA)
		var bar: float = 0.9 if room and d < 8.0 else snd._att(d, 9.0) * 0.55 * clampf(1.0 - d / 40.0, 0.0, 1.0)
		if bar > talk:
			talk = bar
			mid = c if room and d < 8.0 else Vector3(CANTINA.x, c.y, CANTINA.y)
	_bed("murmur", talk, 1.0, mid if talk > 0.0 else loops["murmur"]["pos"])
	_bed("room", 1.0 if room else 0.0)
	if room and _due("inside", 8.0, 26.0):
		one("inside", _around(c, 5.0), 0.9)
	var wi = main.get("walk_in")
	if wi != null:
		var old: int = _was.get("house", -1)
		if _flip("house", int(wi.cur)):
			var list: Array = main.scatter.inside
			var b := int(wi.cur) if int(wi.cur) >= 0 else old
			if b >= 0 and b < list.size() and not list[b].has("cave"):
				one("house_door")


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
	var fall := rain * (0.0 if roofed else 1.0)
	_bed("rain_ground", fall * (1.0 - 0.7 * _wood), 0.95 + 0.08 * rain)
	_bed("rain_leaves", fall * _wood, 0.95 + 0.08 * rain)                # under the trees it falls twice: on the crowns, then in big drops
	_wet_g = clampf(stm.wet_ground(), 0.0, 1.0) if stm != null and stm.has_method("wet_ground") else 0.0
	if _open > 0.5 and _wet_g > 0.25 and rain < 0.3 and _due("drop", 0.35, 1.9):       # and afterwards it runs off for a while
		if _wood > 0.3:
			one("drop", _around(c, 7.0), snd._rng.randf_range(0.3, 1.0) * _wet_g)
		else:
			for h in HOUSES:
				var d: float = h.distance_to(Vector2(c.x, c.z))
				if d < 16.0:
					one("drop", Vector3(h.x, c.y, h.y), snd._rng.randf_range(0.4, 1.0) * _wet_g * snd._att(maxf(d - 4.0, 0.0), 6.0))
					break
	_bed("rain_roof", rain * (1.0 if roofed and not snd._in_cave else 0.0))


func _on_thunder(dist: float) -> void:
	var k: float = snd._att(dist, 900.0) * (0.35 if snd._in_cave or snd._muffle > 0.5 else 1.0)
	var late := clampf(dist / 343.0, 0.2, 7.0)
	if dist < 700.0:
		snd.play("thunder_near", 0.6 * k, 1.0, late)               # the crack, only when it is close
	snd.play("thunder", clampf(k * 1.5, 0.0, 1.0), 0.85 + 0.25 * snd._rng.randf(), late + 0.15, 2 if dist < 900.0 else snd._rng.randi() % 2)


## a shot under the open sky rolls away along the mesas
func shot_tail(from: Vector3) -> void:
	if _open < 0.5 or snd._t < float(_at.get("tail", 0.0)):
		return
	_at["tail"] = snd._t + 0.45
	at("shot_tail", null, snd._att(from.distance_to(snd.ear()), 60.0) * (1.0 - 0.5 * _wood), 0.94 + 0.12 * snd._rng.randf())


# ------------------------------------------------------------------ the rover
func _rover(dt: float) -> void:
	var rv = main.get("rover")
	if main.riding() != null and DriveVehicle.now == null:   # he rides along with a driver, or sits in one that does not run
		_truck(main.riding())
		return
	if DriveVehicle.now != null:                  # (or whatever else he drives)
		rv = DriveVehicle.now
	if rv == null or not rv.visible:
		for n in ["rover_idle", "rover_drive", "rover_pull", "tyres_soft", "tyres_hard", "tyres_wet", "rattle"]:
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
	# the motors work when he asks for more and hum when she rolls
	var push := absf(float(rv.lever)) if rv.get("lever") != null and rv.driving else (0.5 if on else 0.0)
	_load = move_toward(_load, clampf(push * (1.15 - 0.6 * k), 0.0, 1.0) if on else 0.0, dt * 1.6)
	var turn := 0.72 + 0.62 * k
	_bed("rover_drive", a * sqrt(k) * (1.0 - 0.45 * _load) if on else 0.0, turn, p)
	_bed("rover_pull", a * _load * (0.35 + 0.65 * sqrt(k)) if on else 0.0, turn * 0.97, p)
	var kd: Color = main.ground.kinds_at(p.x, p.z)
	var roll := a * clampf(spd / 9.0, 0.0, 1.0)
	var wet := kd.g > 0.03
	var hard := not wet and (kd.b > 0.5 or kd.a > 0.5 or PixelSound.on_pad(Vector2(p.x, p.z)))
	var tp := 0.85 + 0.35 * k
	_bed("tyres_wet", roll if wet else 0.0, tp, p)
	_bed("tyres_hard", roll if hard else 0.0, tp, p)
	_bed("tyres_soft", roll if not wet and not hard else 0.0, tp, p)
	# what is strapped on behind talks on rough ground, and stones fly up under her
	_rough = lerpf(_rough, clampf(absf(float(rv._vy)) / 1.6, 0.0, 1.0), minf(dt * 2.0, 1.0))
	_bed("rattle", roll * clampf(0.22 + _rough, 0.0, 1.0) * (0.25 if wet or PixelSound.on_pad(Vector2(p.x, p.z)) else 1.0), 0.92 + 0.2 * k, p)
	if spd > 3.0 and (hard or kd.r < 0.3) and not wet and _due("stone_up", 0.5, 4.5 - 3.0 * k):
		one("stone", p + Vector3(snd._rng.randf_range(-3, 3), 0, 0), a * snd._rng.randf_range(0.3, 1.0))
	# the springs: a knock when the body is thrown, not at every ripple
	var v: float = rv._vy
	if absf(v - _bump_v) > 1.1 and spd > 1.0 and snd._t > float(_at.get("bump", 0.0)):
		_at["bump"] = snd._t + 0.35
		one("rover_bump", p, a * clampf(absf(v - _bump_v) / 2.5, 0.4, 1.0))
	_bump_v = lerpf(_bump_v, v, minf(dt * 8.0, 1.0))
	if rv.get("ride") != null and _flip("rover_in", rv.ride.splashes) and rv.ride.splashes > 0:
		one("splash_in", p, a)
	if _flip("rover_seats", rv.seats.filter(func(s): return s != "").size()):
		one("rover_climb", p, a)
	if _flip("rover_ping", rv._ping_t >= 0.0) and rv._ping_t >= 0.0:
		one("scan", p, a)


## a truck or pickup he rides in (V3Rides): the same engine beds, lower for the big ones, and no rattle of the rover's own
func _truck(t: Node3D) -> void:
	var rd = main.play.rides
	var p := t.global_position
	var runs: bool = rd.lift.get("in", false)
	var spd := absf(float(t.speed))
	var k := clampf(spd / 16.0, 0.0, 1.0)
	var low := 0.78 if VehicleKind.of(t.id)["frame"] != "truck" else 0.6
	var push := 0.4 * k
	_load = lerpf(_load, push, 0.06)
	_bed("rover_idle", 1.0 - 0.5 * k if runs else 0.0, low * (1.0 + 0.3 * k), p)
	_bed("rover_drive", sqrt(k) * (1.0 - 0.45 * _load) if runs else 0.0, low + 0.55 * k, p)
	_bed("rover_pull", _load * (0.4 + 0.6 * sqrt(k)) if runs else 0.0, low + 0.5 * k, p)
	var kd: Color = main.ground.kinds_at(p.x, p.z)
	var wet := kd.g > 0.03
	var hard := not wet and (kd.b > 0.5 or kd.a > 0.5)
	var roll := clampf(spd / 9.0, 0.0, 1.0)
	_bed("tyres_wet", roll if wet else 0.0, 0.85 + 0.3 * k, p)
	_bed("tyres_hard", roll if hard else 0.0, 0.85 + 0.3 * k, p)
	_bed("tyres_soft", roll if not wet and not hard else 0.0, 0.85 + 0.3 * k, p)
	_bed("rattle", roll * (0.3 if hard else 0.5), 0.8 + 0.2 * k, p)


# ------------------------------------------------------------------ the Brask: ramp, legs, switches (never her engine)
func _brask() -> void:
	var p: Vector3 = main._ship_at if main._parked else snd.ear()
	var a := near(p, 30.0) if main._parked else 1.0
	if _flip("ramp", main._ramp_move > 0.0) and main._ramp_move > 0.0:
		at("ramp_down" if main._ramp_want else "ramp_up", p, a * 1.3)
	if _flip("engines", main.engines_on) and main.aboard_parked:
		one("breakers_on" if main.engines_on else "breakers_off")
	var sh = main.hull() if main.in_air() else null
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
	if world != null and world.get("last_scan") is Dictionary and _flip("scan", world.last_scan.get("t", -1.0)) and world.last_scan.get("way", "foot") in ["foot", "ship"]:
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
	if int(main.get("stance_pick")) == 1 and main.get("low_up") != true and own:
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
	elif _wet_g > 0.4 and _open > 0.5 and not snd.inside_room(p):
		one("boot_wet", pos, vol * _wet_g)
	if snd._in_cave:
		one("step_deep" if _deep() > 0.5 else "step_cave", pos, vol)
		return true
	if k.r > 0.4:
		if snd._rng.randf() < 0.12:
			one("twig", pos, vol)
	if own and not (rich and _in_grass(p)) and _in_brush(p):          # long grass has a step of its own
		one("brush", null, vol)
	return false


func _in_grass(p: Vector3) -> bool:
	return main != null and main.get("grass") != null and main.grass.tall_at(Vector2(p.x, p.z)) > 0.3


func _in_brush(p: Vector3) -> bool:
	if _in_grass(p):
		return true
	var pr = snd.sys.get("props") if snd.sys != null else null
	if pr == null:
		return false
	for e in pr.near(Vector2(p.x, p.z), 1.0):
		if e is Dictionary and String(e.get("cls", "")) == "brush" and (e["pos"] as Vector2).distance_to(Vector2(p.x, p.z)) < maxf(float(e.get("r", 0.5)), 0.5):
			return true
	return false


## the plain step on what is under him: recordings, heel and ball, six of each, and never the same twice in a row
const GROUND := {&"hard": "st_hard", &"gravel": "st_gravel", &"dust": "st_dust", &"sand": "st_dust", &"litter": "st_litter", &"deck": "st_deck", &"grass": "st_grass"}
## 01-01 ("the effect of walking ... more distinguishable ... between different surfaces"): the other grounds are the same
## recordings played lower or higher and laid over each other: [recording, loudness, pitch], ...
const MIXED := {&"ash": [["st_dust", 0.95, 0.74], ["st_gravel", 0.16, 1.42]],                  # a dull soft sink, cinders ticking under it
		&"salt": [["st_gravel", 0.50, 1.38], ["st_hard", 0.34, 1.22]],                            # a thin crust that cracks
		&"rock": [["st_hard", 0.85, 0.94], ["st_gravel", 0.14, 1.20]],
		&"red": [["st_hard", 0.42, 0.90], ["st_dust", 0.62, 1.10]],                               # grit on stone
		&"dune": [["st_dust", 1.0, 0.86]]}
func ground_step(cs, p: Vector3, key: StringName, indoor: bool, run: bool, own: bool) -> bool:
	var n: String = "st_floor" if indoor else GROUND.get(key, "")
	if (n == "st_dust" or n == "st_litter") and _in_grass(p):
		n = "st_grass"
	var mix: Array = [] if indoor else MIXED.get(key, [])
	if not mix.is_empty():
		n = mix[0][0]
	if not rich or n == "" or snd._stream(n, 0) == null:
		return false
	var vol := 1.35 if run else 0.9
	var pitch := 0.95 + snd._rng.randf() * 0.09 + (0.02 if int(cs.foot_side) > 0 else -0.02)
	if own:
		if int(main.get("stance_pick")) == 1 and main.get("low_up") != true:
			vol *= 0.55
		var kit = snd.sys.get("kit") if snd.sys != null else null
		if kit != null:
			pitch -= clampf(kit.carried_kg() / 25.0, 0.0, 1.0) * 0.06          # a loaded man steps heavier
	else:
		vol *= 0.55 * clampf(1.0 - p.distance_to(snd.ear()) / FEET_R, 0.0, 1.0)
	if mix.is_empty():
		at(n, null if own else p, vol, pitch)
	for m in mix.slice(0, 2 if own else 1):                  # (the others' steps: the first layer is enough)
		at(m[0], null if own else p, vol * float(m[1]), pitch * float(m[2]))
	return true


## in and out of deep water
func swim_edge(now: bool, pos) -> void:
	one("splash_in" if now else "drip_off", pos)
