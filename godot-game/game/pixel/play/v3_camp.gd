class_name V3Camp
extends Node
## Camp (round 12-29). Grigor: "when I say to setup camp with the rover, I want the crew to dismount and to start
## deploying camp stuff like tent and stuff and for the rover to raise its mast ... should take some time and should
## have the squad mates do stuff"; "I want there to be able to deploy solar panels so I can charge my lamps and lanterns
## ... a one-place station to charge like a generator"; cooking "just taking the ingredients that I already have,
## automatically mixing them up".
##
##   ROVER CAMP   the ground round the rover is read, a layout is fitted on it, and the crew carry the kit off the rover
##                piece by piece (about half a minute). Then they sit round the fire, one keeps watch. BREAK CAMP is
##                the same backwards; MOUNT UP packs first. Driving off lowers the mast; whoever is out packs the rest
##   ON FOOT      his own small tent, the same way: he kneels at each piece, followers near him help. Moving stops him
##                (KEEP SETTING UP at the fire)
##   POWER        the solar wing charges the rover's battery by day, the camp's lamps drain it by night; the charging
##                station by the rover (CHARGE GEAR) fills his torch, hand lamps and spent cells
##   COOK         one press at the fire: whatever roots, rations and water he carries becomes one dish
##
## Crew here are in the rover's own "camp" state with "v3" set (burro_rover._crew_step leaves them to this node). Any
## order takes them out of it again, and somebody else picks up their piece. Mates he PLACED somewhere stay there.
## Art: pixel/camp (blender/pixel_town/campkit.py), its own small pack on the phone (outfit_camp); until it is here the
## older cmp_* pieces stand in.
## For others: heat_at(pos) 0..1 warmth of the fire; is_up(); lamp_k() how bright a set-down hand lamp burns.

const PACK := "res://pixel/camp/camp_col.png"
const LIB := "res://pixel/camp/camp_pieces.json"
const OLD := {"rc_tent2": "cmp_tent", "rc_bivy2": "cmp_tent", "rc_lantern": "cmp_lantern", "rc_stool": "cmp_chair", "rc_case": "cmp_case"}

## the kits: key, pictures by stage, place from the fire in screen metres (right, up), clear radius, solid half size
const KIT_ROVER := [
	["fire", ["camp_fire"], Vector2(0, 0), 2.5, Vector2(0.4, 0.4)],
	["tent", ["rc_tent0", "rc_tent1", "rc_tent2"], Vector2(-5.1, 2.4), 2.7, Vector2(1.9, 1.2)],
	["solar", ["rc_solar0", "rc_solar1", "rc_solar2"], Vector2(5.1, -0.1), 2.1, Vector2(1.8, 0.8)],
	["bank", ["rc_bank"], Vector2(4.0, 3.2), 0.9, Vector2(0.6, 0.4)],
	["boxes", ["rc_boxes"], Vector2(-2.4, 3.6), 0.9, Vector2(0.6, 0.4)],
	["case", ["rc_case"], Vector2(1.4, 3.6), 0.7, Vector2(0.4, 0.4)],
	["lamp1", ["rc_lantern"], Vector2(-3.4, -1.6), 0.45, Vector2(0.15, 0.15)],
	["lamp2", ["rc_lantern"], Vector2(2.9, -2.9), 0.45, Vector2(0.15, 0.15)],
]
const KIT_FOOT := [
	["fire", ["camp_fire"], Vector2(0, 0), 1.5, Vector2(0.4, 0.4)],
	["tent", ["rc_bivy0", "rc_bivy1", "rc_bivy2"], Vector2(-2.2, 3.0), 1.7, Vector2(1.0, 0.6)],
	["lamp1", ["rc_lantern"], Vector2(2.3, 1.7), 0.4, Vector2(0.15, 0.15)],
	["stool1", ["rc_stool"], Vector2(1.6, -0.5), 0.4, Vector2.ZERO],
]
const SEATS := [Vector2(-1.75, 0.55), Vector2(1.75, 0.55), Vector2(-1.45, -1.1), Vector2(1.45, -1.1)]
## who sets up what: [who, key, to stage, seconds, carried from the rover]
const TASKS_ROVER := [
	["Rook", "mast", 3, 5.0, false], ["Rook", "solar", 2, 6.0, true], ["Rook", "bank", 0, 3.0, true],
	["Mira", "fire", 0, 3.5, false], ["Mira", "cook", 0, 2.5, true], ["Mira", "seat0", 0, 0.9, true], ["Mira", "seat1", 0, 0.9, false],
	["Odile", "tent", 0, 2.0, true], ["Odile", "tent", 2, 4.0, false],
	["Sefu", "boxes", 0, 1.5, true], ["Sefu", "tent", 1, 4.0, false], ["Sefu", "case", 0, 1.5, true],
	["Kaia", "lamp1", 0, 1.6, true], ["Kaia", "lamp2", 0, 1.6, false], ["Kaia", "seat2", 0, 0.9, true], ["Kaia", "seat3", 0, 0.9, false],
]
const TASKS_FOOT := [
	["", "fire", 0, 3.0, false], ["", "tent", 0, 1.2, false], ["", "tent", 1, 2.4, false], ["", "tent", 2, 2.4, false],
	["", "lamp1", 0, 1.2, false], ["", "stool1", 0, 0.8, false],
]
const DOWN_S := {"tent": 3.0, "solar": 3.0, "mast": 3.0, "fire": 1.5}
const SIT_Y := -0.42                 ## the seated picture hangs from its hips: this puts them on the stool
const BULKY := ["tent", "solar", "bank", "boxes"]      ## carried back to the rover; small things go under an arm
const GRID := 16                     ## the ground read: this many metres each way, one point a metre
const WALK := 2.3
const CARRY := 1.9
const HELP_R := 30.0                 ## m: followers this near lend a hand
const REST_R := 16.0                 ## m: on foot, the helpers come along again once he is this far off

## power (Sam): hours are game hours (45 s each)
const DRAIN_H := 1.0 / 30.0          ## the work light and lanterns over a night: about a third of the battery
const SUN_H := 1.0 / 6.0             ## full sun
const DRIVE_H := 1.0 / 40.0          ## a trickle from the engine
const CHARGE_S := 20.0               ## real seconds near the station to fill what he carries
const CHARGE_COST := 0.08
const CHARGE_R := 12.0
const LAMP_S := 1500.0               ## a set-down hand lamp's light on one charge, like the torch's cell
## cooking (Lili): simple; hot food is worth more than the same things raw
const COOK_S := 6.0
const BOWL := 0.5
const FED_H := 6.0

var main: Node3D
var play: Node
var phase := ""                      ## "" none, "look" reading the ground, "up", "set", "down"
var kind := ""                       ## "rover" / "foot"
var fire := Vector2.ZERO
var flip := false
var things := {}                     ## key -> {st, at, r, half, stage}
var batt := 0.7
var lamp := 1.0
var charge_t := -1.0
var cook_t := -1.0
var fed_until := -1.0
var dish := {}
var quick := false                   ## tests and old saves: everything in place at once
var _tasks: Array = []
var _w := {}                         ## worker name ("" = the captain) -> {task, step, t, from}
var _prev := {}                      ## follower -> the order they had
var _seat := {}                      ## settled mate -> {at, face, sit, t}
var _then_mount = null
var _grid := PackedByteArray()
var _gh := PackedFloat32Array()
var _gi := 0
var _gc := Vector2.ZERO
var _cand: Array = []
var _best := {}
var _wait := 0.0
var _dirty := false
var _solids := {}                    ## key -> Rect2 in scatter.solids
var _mast: Node3D
var _bundles := {}
var _fx: Array = []
var _cable: MeshInstance3D
var _last_h := -1.0
var _last_hour := -1.0
var _lib_in := false
var _age := 0.0
var _low_said := false
var _load := {}


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p


func rv():
	return main.get("rover")


func hours() -> float:
	return play.people.game_hours()


func _cap2() -> Vector2:
	return Vector2(main.captain.global_position.x, main.captain.global_position.z)


func _g(p: Vector2, up := 0.0) -> Vector3:
	return Vector3(p.x, main.ground.height_at(p.x, p.y) + up, p.y)


func is_up() -> bool:
	return phase in ["up", "set"]


func has(key: String) -> bool:
	return things.has(key) and int(things[key]["stage"]) >= 0


func lit() -> bool:
	return has("fire")


## how warm the camp fire makes a spot: 1 beside it, 0 from 6 m out (or no fire)
func heat_at(p: Vector3) -> float:
	if not lit():
		return 0.0
	return 1.0 - smoothstep(1.5, 6.0, Vector2(p.x, p.z).distance_to(fire))


## his torch goes down by the fire, and comes up again when he walks off or a fight starts
var _torch_down := false
func torch_rest() -> bool:
	if not lit() or not main.captain.visible or play.on("combat") and play.combat.in_fight():
		_torch_down = false
	else:
		_torch_down = _cap2().distance_to(fire) < (6.5 if _torch_down else 5.0)
	return _torch_down


func lamp_k() -> float:
	return lerpf(0.25, 1.0, clampf(lamp / 0.12, 0.0, 1.0))


## screen metres (right, up) -> ground
func _scr(o: Vector2) -> Vector2:
	var b: Basis = main.rig.camera.global_basis
	return Vector2(b.x.x, b.x.z).normalized() * o.x - Vector2(b.z.x, b.z.z).normalized() * o.y


# ------------------------------------------------------------------ the art
func _art() -> bool:
	if _lib_in:
		return true
	if not OutfitPack.fetch("camp", PACK):
		return false
	_lib_in = true
	var before: Array = main.pieces.materials()
	main.pieces.add_lib(LIB)
	for m in main.pieces.materials():
		if not before.has(m):
			main._pieces_mats.append(m)
	return true


func _pic(id: String) -> String:
	if main.pieces.has(id):
		return id
	return String(OLD.get(id, ""))


# ------------------------------------------------------------------ start
## the rover's CAMP button. False when it can't be (the reason is said)
func start_rover() -> bool:
	if phase != "":
		if _cap2().distance_to(fire) < 60.0 and phase != "look":
			play.note("There's a camp up already. Break it first.")
			return false
		_clear_all()
	kind = "rover"
	var r = rv()
	for n in r.crew:
		if r.crew[n]["state"] in ["in", "walk"]:
			_step_out(n)
	_begin(Vector2(r.position.x, r.position.z))
	_crew_say("Rook", "Setting up here. Mast first.")
	return true


## out of the seat, beside their door
func _step_out(n: String) -> void:
	var r = rv()
	var c: Dictionary = r.crew[n]
	var s: int = c["seat"]
	if s >= 0:
		r.seats[s] = ""
		r._rider(s, false)
		if c["state"] == "in":
			var d: Vector3 = r._door(s)
			d.y = main.ground.height_at(d.x, d.z)
			c["node"].global_position = d
	c["seat"] = -1
	c["state"] = "out"
	c["node"].visible = true


## PITCH CAMP on foot
func pitch() -> String:
	if phase != "":
		_clear_all()
	kind = "foot"
	_begin(_cap2())
	return "Making camp. Stay put, or walk off to stop." if not quick else "Camp pitched."


func _begin(c: Vector2) -> void:
	phase = "look"
	things = {}
	_tasks = []
	_then_mount = null
	_gc = c.round()
	_gi = 0
	_grid.resize((GRID * 2 + 1) * (GRID * 2 + 1))
	_gh.resize(_grid.size())
	_cand = []
	_best = {}
	_wait = 0.0
	_recruit()
	if quick:
		finish_now()


## who helps: the rover's crew on the loose and those following him; never the ones he placed
func _recruit() -> void:
	_w = {}
	_prev = {}
	var r = rv()
	var cb = play.combat if play.on("combat") else null
	if r != null:
		for n in r.crew:
			var c: Dictionary = r.crew[n]
			var ord: String = play.crew.orders.get(n, "")
			if not (c["state"] == "out" and kind == "rover" or c["state"] == "order" and (ord in ["follow", "come"] or kind == "rover" and (ord == "keep" or _rover_guard(n, ord))) or c["state"] == "camp" and c.get("v3", false)):
				continue
			if not c["node"].visible or play.crew.flown.has(n) or cb != null and cb.crew_down.has(n):
				continue
			var p: Vector3 = c["node"].global_position
			if Vector2(p.x, p.z).distance_to(_gc if phase == "look" else fire) > (60.0 if kind == "rover" else HELP_R):
				continue
			_prev[n] = ord
			c["state"] = "camp"
			c["v3"] = true
			_w[n] = {"task": -1, "step": "", "t": 0.0, "mv": 0.0}
	if kind == "foot" or _w.is_empty():
		_w[""] = {"task": -1, "step": "", "t": 0.0, "mv": 0.0}


## on the ring DISMOUNT puts round the rover (V3Crew.ring_rover): not a place he picked, so they come and help
func _rover_guard(n: String, ord: String) -> bool:
	if not (ord in ["goto", "station"]) or not play.crew._face_to.has(n):
		return false
	var h: Vector3 = play.crew._hold_at.get(n, Vector3.INF)
	return absf(Vector2(h.x - rv().position.x, h.z - rv().position.z).length() - V3Crew.ROVER_RING) < 1.5


# ------------------------------------------------------------------ reading the ground, fitting the camp on it
func _read(n: int) -> void:
	var side := GRID * 2 + 1
	for k in n:
		if _gi >= _grid.size():
			return
		var p := _gc + Vector2(_gi % side - GRID, _gi / side - GRID)
		var q := _g(p)
		_gh[_gi] = q.y
		_grid[_gi] = 1 if main.walk_open(q) and main.ground.kinds_at(p.x, p.y).g < 0.05 else 0
		_gi += 1


func _clear(p: Vector2, r: float, placed: Array) -> bool:
	for e in placed:
		if p.distance_to(e[0]) < r + float(e[1]) + 0.3:
			return false
	if kind == "rover" and _rover_gap(p) < r + 0.9:
		return false
	var side := GRID * 2 + 1
	var l := p - _gc
	var lo := 1e9
	var hi := -1e9
	for z in range(floori(l.y - r), ceili(l.y + r) + 1):
		for x in range(floori(l.x - r), ceili(l.x + r) + 1):
			if Vector2(x, z).distance_to(l) > r + 0.6:
				continue
			if absi(x) > GRID or absi(z) > GRID:
				return false
			var i := (z + GRID) * side + x + GRID
			if _grid[i] == 0:
				return false
			lo = minf(lo, _gh[i])
			hi = maxf(hi, _gh[i])
	return hi - lo < 0.35 + 0.22 * r


## metres of free ground between a point and the rover's body
func _rover_gap(p: Vector2) -> float:
	var r = rv()
	var l: Vector3 = r.to_local(Vector3(p.x, r.position.y, p.y))
	return Vector2(maxf(absf(l.x) - 3.8, 0.0), maxf(absf(l.z) - 1.4, 0.0)).length()


func _find(pref: Vector2, r: float, placed: Array, far: float) -> Vector2:
	if _clear(pref, r, placed):
		return pref
	var d := 0.8
	while d <= far:
		for i in 12:
			var q := pref + Vector2.from_angle(TAU * i / 12.0) * d
			if _clear(q, r, placed):
				return q
		d += 0.8
	return Vector2.INF


## places for the fire: round the rover on the camera's side first, or in front of him
func _candidates() -> Array:
	var out := []
	var up := _scr(Vector2(0, 1))
	if kind == "rover":
		for i in 16:
			var dir := Vector2.from_angle(TAU * i / 16.0)
			for d in [7.0, 9.0]:
				var p: Vector2 = _gc + dir * d
				if _rover_gap(p) > 3.2 and _clear(p, 2.5, []):
					out.append([p, maxf(0.0, dir.dot(up)) * 8.0 + maxf(0.0, _rover_gap(p) - 3.6)])
	else:
		var f: Vector2 = main.captain.facing.normalized()
		for d in [2.6, 3.6, 5.0, 7.0]:
			for a in [0.0, 0.6, -0.6, 1.3, -1.3, 2.1, -2.1, PI]:
				var p: Vector2 = _cap2() + f.rotated(a) * d
				if _clear(p, 1.5, []):
					out.append([p, absf(a) + d * 0.6])
	out.sort_custom(func(x, y): return x[1] < y[1])
	return out.slice(0, 8)


## one fire place, one way round: where everything would stand and how far from the wished layout
func _fit(p: Vector2, mirror: bool, base: float) -> Dictionary:
	var placed := []
	var at := {}
	var small := false
	var cost := base + (0.4 if mirror else 0.0)
	if kind == "foot":
		placed.append([_cap2(), 0.6])
	for e in (KIT_ROVER if kind == "rover" else KIT_FOOT):
		var o: Vector2 = e[2]
		if mirror:
			o.x = -o.x
		var want := p + _scr(o)
		var q := p if e[0] == "fire" else _find(want, e[3], placed, 7.0 if e[0] in ["solar", "bank"] else 4.0)
		if q == Vector2.INF and e[0] == "tent" and kind == "rover":
			q = _find(want, 1.7, placed, 5.0)        # among trees the big tent has no room: the small one goes up
			if q != Vector2.INF:
				small = true
				at["tent"] = q
				placed.append([q, 1.7])
				cost += 10.0
				continue
		if q == Vector2.INF:
			cost += 30.0 if e[0] == "tent" else 12.0
			continue
		cost += q.distance_to(want)
		at[e[0]] = q
		placed.append([q, e[3]])
	return {"cost": cost, "at": at, "flip": mirror, "small": small}


func _plan_step() -> bool:
	if _best.is_empty() and _cand.is_empty():
		_cand = _candidates()
		if _cand.is_empty():
			return true
		var two := []
		for c in _cand:
			two.append([c[0], c[1], false])
			two.append([c[0], c[1], true])
		_cand = two
	var c: Array = _cand.pop_front()
	var f := _fit(c[0], c[2], c[1])
	if _best.is_empty() or float(f["cost"]) < float(_best["cost"]):
		_best = f
	return _cand.is_empty() or float(_best["cost"]) < 1.5


func _settled_plan() -> void:
	if _best.is_empty():
		var why := "No room for a camp here. Find some open, level ground."
		var was := kind
		_release_all()
		_reset()
		if was == "rover":
			rv().camp = false
			_crew_say("Rook", why)
		else:
			play.note(why)
		return
	fire = _best["at"]["fire"]
	flip = _best["flip"]
	for e in (KIT_ROVER if kind == "rover" else KIT_FOOT):
		if _best["at"].has(e[0]):
			var k: Array = KIT_FOOT[1] if e[0] == "tent" and _best["small"] else e
			_thing(e[0], k[1], _best["at"][e[0]], k[3], k[4])
	if kind == "rover":
		_thing("mast", ["rc_mast1", "rc_mast2", "rc_mast3", "rc_mast4"], _mast_spot(), 0.5, Vector2.ZERO)
		_thing("cook", ["rc_cook"], fire, 0.5, Vector2.ZERO)
		for i in SEATS.size():
			_thing("seat%d" % i, ["rc_stool"], fire + _scr(SEATS[i]), 0.4, Vector2.ZERO)
	for t in (TASKS_ROVER if kind == "rover" else TASKS_FOOT):
		if things.has(t[1]):
			_tasks.append({"who": t[0], "key": t[1], "to": t[2], "s": t[3], "carry": t[4], "by": null, "done": false, "k": 0.0})
	phase = "up"
	play.body.camp = {"x": fire.x, "z": fire.y, "t": hours(), "s": -1.0 if flip else 1.0}


func _thing(key: String, st: Array, at: Vector2, r: float, half: Vector2) -> void:
	things[key] = {"st": st, "at": at, "r": r, "half": half, "stage": -1}


## the mast stands on the rover's rear deck
const MAST_AT := Vector3(-3.1, 1.3, -0.5)
func _mast_spot() -> Vector2:
	var r = rv()
	var p: Vector3 = r.to_global(Vector3(MAST_AT.x - 1.75, 0, MAST_AT.z))
	return Vector2(p.x, p.z)


# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	if main == null or play.people == null:
		return
	_age += delta
	if not _lib_in and (_age > 25.0 or phase != "" or not OS.has_feature("web")):
		_art()                              # the pictures come ahead of time, a little after the start
	_power(delta)
	if not main.time_run and phase == "":
		return
	match phase:
		"look":
			_wait += delta
			if _gi < _grid.size():
				_read(90)
			elif not _lib_in and _wait < 12.0 and OS.has_feature("web") and OutfitPack.state("camp") != "fail":
				pass
			elif _plan_step():
				_settled_plan()
		"up", "down":
			_hands()
			if _tasks.all(func(t): return t["done"]):
				if phase == "up":
					_all_up()
				else:
					_all_down()
		"set":
			_life()
	if phase != "":
		_people(delta)
	_solid_tick()
	if _dirty:
		_dirty = false
		_draw()
	_scene(delta)
	_cook(delta)
	_charge(delta)
	if kind == "foot" and phase in ["up", "set"] and _cap2().distance_to(fire) > REST_R:
		_release_all()


func _hands() -> void:
	# a fight drops the work: those helping are at his side again
	if play.on("combat") and play.combat.in_fight():
		for n in _w.keys() + _seat.keys():
			if n != "":
				_prev[n] = "follow"
				_release(n)
		_w = {}
		return
	for n in _w.keys():
		if n != "" and not _mine(n):
			_drop(n)                        # an order took them: someone else picks up the piece
	if _w.has(""):
		var st = main.get("_stick")
		if not main.captain.visible or st is Vector2 and (st as Vector2).length() > 0.2:
			_drop("")
			if _w.is_empty() and phase == "up":
				play.note("Camp half up. KEEP SETTING UP at the fire when you're ready.")


func _mine(n: String) -> bool:
	var c: Dictionary = rv().crew[n]
	return c["state"] == "camp" and c.get("v3", false)


func _drop(n: String) -> void:
	var t := int(_w[n]["task"])
	if t >= 0 and not _tasks[t]["done"]:
		_tasks[t]["by"] = null
	_w.erase(n)
	_seat.erase(n)
	_bundle(n, false)
	if n != "":
		rv().crew[n].erase("v3")


func _next(n: String) -> int:
	var spare := -1
	for i in _tasks.size():
		var t: Dictionary = _tasks[i]
		if t["done"] or t["by"] != null:
			continue
		var th: Dictionary = things[t["key"]]
		if phase == "up" and int(th["stage"]) < int(t["to"]) - 1 and th["st"].size() > 1 and t["key"] == "tent":
			continue                       # the tent goes up in order: laid out, poles, then tight
		if t["key"] == "cook" and phase == "up" and not has("fire"):
			continue
		if phase == "down" and t["key"] == "fire" and _tasks.any(func(o): return not o["done"] and o["key"] != "fire"):
			continue                       # the fire goes out last
		if t["who"] == n:
			return i
		if spare < 0 and (t["who"] == "" or not _w.has(t["who"]) or phase == "down"):
			spare = i
	if spare < 0:
		# their own are done: take one off whoever has most left
		for i in _tasks.size():
			var t: Dictionary = _tasks[i]
			if not t["done"] and t["by"] == null and t["key"] != "tent" and not (t["key"] == "cook" and not has("fire")) and t["key"] != "fire":
				if _tasks.filter(func(o): return not o["done"] and o["who"] == t["who"]).size() > 2:
					return i
	return spare


# ------------------------------------------------------------------ the people
func _people(delta: float) -> void:
	for n in _w.keys():
		_worker(n, _w[n], delta)
	for n in _seat.keys():
		if not _mine(n):
			_seat.erase(n)
			rv().crew[n].erase("v3")
			continue
		_rest(n, _seat[n], delta)


func _pos(n: String) -> Vector2:
	if n == "":
		return _cap2()
	var p: Vector3 = rv().crew[n]["node"].global_position
	return Vector2(p.x, p.z)


## where to kneel for a piece: on the fire's side of it, two at one tent a step apart
func _stand(n: String, key: String) -> Vector2:
	if key == "mast":
		return _mast_spot()
	var th: Dictionary = things[key]
	var at: Vector2 = th["at"]
	var dir := (fire - at).normalized() if at.distance_to(fire) > 1.0 else (_pos(n) - at).normalized()
	if key.begins_with("seat"):
		dir = (at - fire).normalized()
	if dir.length() < 0.5:
		dir = _scr(Vector2(0, -1))
	var half: Vector2 = th["half"]
	var r := maxf(half.x, half.y) + 0.75
	for a in [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2]:
		var q := at + dir.rotated(a) * r
		if not main.walk_open(_g(q)):
			continue
		if _w.keys().all(func(o): return o == n or (_w[o].get("spot", Vector2.INF) as Vector2).distance_to(q) > 1.15):
			return q
	return at + dir * r


const RACK := [Vector3(-4.75, 0, -1.0), Vector3(-4.75, 0, 0.7), Vector3(-3.2, 0, 2.35), Vector3(-3.2, 0, -2.35), Vector3(-1.4, 0, 2.35), Vector3(-1.4, 0, -2.35)]
func _rack_spot(n: String) -> Vector2:
	var best := Vector2.INF
	var bd := 1e9
	for l in RACK:
		var w3: Vector3 = rv().to_global(l)
		var q := Vector2(w3.x, w3.z)
		if not main.walk_open(_g(q)) or _w.keys().any(func(o): return o != n and (_w[o].get("spot", Vector2.INF) as Vector2).distance_to(q) < 1.15):
			continue
		var d := q.distance_to(_pos(n))
		if d < bd:
			bd = d
			best = q
	return best if best != Vector2.INF else _pos(n)


func _rover_by() -> bool:
	var r = rv()
	return r != null and absf(r.speed) < 0.5 and Vector2(r.position.x, r.position.z).distance_to(fire) < 24.0


func _worker(n: String, w: Dictionary, delta: float) -> void:
	if int(w["task"]) < 0:
		var i := _next(n) if phase in ["up", "down"] else -1
		if i < 0:
			w["spot"] = w.get("spot", _pos(n))
			if n != "" and _seat.is_empty():
				_stand_by(n, delta)
			return
		w["task"] = i
		_tasks[i]["by"] = n
		w["t"] = 0.0
		if phase == "up" and _tasks[i]["carry"] and n != "" and _rover_by():
			w["step"] = "fetch"
			w["spot"] = _rack_spot(n)
		else:
			w["step"] = "go"
			w["spot"] = _stand(n, _tasks[i]["key"])
	var t: Dictionary = _tasks[int(w["task"])]
	var key: String = t["key"]
	match String(w["step"]):
		"fetch":
			if _go(n, w, w["spot"], WALK, delta):
				w["t"] = float(w["t"]) + delta
				_kneel(n, Vector2(rv().position.x, rv().position.z), delta)
				if w["t"] > 0.9:
					_bundle(n, true)
					w["step"] = "go"
					w["t"] = 0.0
					w["spot"] = _stand(n, key)
		"go":
			if _go(n, w, w["spot"], CARRY if _bundles.has(n) else WALK, delta):
				_bundle(n, false)
				w["step"] = "work"
				w["t"] = 0.0
				w["s0"] = int(things[key]["stage"])
		"work":
			w["t"] = float(w["t"]) + delta
			var look: Vector2 = fire if key == "mast" and false else things[key]["at"]
			if key == "mast":
				look = Vector2(rv().position.x, rv().position.z)
			if key == "mast" and n != "":
				_stand_at(n, look, delta)        # he winds it up standing
			else:
				_kneel(n, look, delta)
			var k: float = clampf(float(w["t"]) / float(t["s"]), 0.0, 1.0)
			t["k"] = k
			var a := int(w["s0"])
			var b := int(t["to"])
			if a != b:
				# a piece with stages goes up (or down) step by step while they are at it
				var now := a + (1 if b > a else -1) * int(floor(k * absf(b - a) + 0.001))
				_set_stage(key, now)
			if k >= 1.0:
				t["done"] = true
				_set_stage(key, b)
				if phase == "down" and n != "" and key in BULKY and _rover_by():
					_bundle(n, true)
					w["step"] = "stow"
					w["spot"] = _rack_spot(n)
				else:
					w["task"] = -1
		"stow":
			if _go(n, w, w["spot"], CARRY, delta):
				_bundle(n, false)
				w["task"] = -1


func _set_stage(key: String, s: int) -> void:
	var th: Dictionary = things[key]
	if int(th["stage"]) == s:
		return
	th["stage"] = s
	_dirty = true
	if key == "mast":
		if s >= 0:
			_tick_sound("click", 0.7)
	elif main.time_run:
		_dust(th["at"], th["r"])


func _tick_sound(id: String, vol: float) -> void:
	if play.on("sound") and play.sound.has_method("play"):
		play.sound.play(id, vol, 0.9)


## a small puff where something is set down or pulled up
func _dust(p: Vector2, r: float) -> void:
	if main.captain.global_position.distance_to(_g(p)) > 60.0:
		return
	var d := CPUParticles3D.new()
	d.one_shot = true
	d.amount = 10
	d.lifetime = 0.9
	d.explosiveness = 0.9
	d.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	d.emission_sphere_radius = r * 0.5
	d.direction = Vector3.UP
	d.spread = 80.0
	d.gravity = Vector3(0, 0.2, 0)
	d.initial_velocity_min = 0.2
	d.initial_velocity_max = 0.7
	var q := QuadMesh.new()
	q.size = Vector2(0.6, 0.6)
	q.material = main._fire.mesh.material if main.get("_fire") != null else null
	d.mesh = q
	var dk := lerpf(1.0, 0.25, float(main.night))
	var g := Gradient.new()
	g.set_color(0, Color(0.62 * dk, 0.52 * dk, 0.40 * dk, 0.45))
	g.set_color(1, Color(0.62 * dk, 0.52 * dk, 0.40 * dk, 0.0))
	d.color_ramp = g
	add_child(d)
	d.global_position = _g(p, 0.2)
	d.emitting = true
	get_tree().create_timer(1.4).timeout.connect(d.queue_free)


func _go(n: String, w: Dictionary, to: Vector2, speed: float, delta: float) -> bool:
	if n == "":
		if main.auto_busy():
			return false
		if _cap2().distance_to(to) < 0.5 or w.get("sent", Vector2.INF) == to:
			return true
		w["sent"] = to
		var a: Vector3 = main.captain.global_position
		var pts: Array = [] if main.walker().clear(a, _g(to)) else main.walk_route(a, _g(to))
		pts.append(_g(to))
		for q in pts:
			main._auto.append({"k": "walk", "to": q, "spd": 1.9})
		return false
	var c: Dictionary = rv().crew[n]
	var nd: Node3D = c["node"]
	var cs = c["cs"]
	var p := nd.global_position
	var left := Vector2(to.x - p.x, to.y - p.z)
	# somebody standing by the very spot keeps them off it: a pace short will do
	w["near"] = float(w.get("near", 0.0)) + delta if left.length() < 0.9 else 0.0
	if left.length() < 0.25 or w["near"] > 2.0 and not w.has("home"):
		w["mv"] = 0.0
		w["near"] = 0.0
		return true
	var goal: Vector3 = main.walker().steer("camp_" + n, p, _g(to), delta) if left.length() > 1.2 else _g(to)
	goal = play.crew._unstick(n, nd, goal, delta) if left.length() > 2.5 else goal
	p = nd.global_position
	var d := Vector2(goal.x - p.x, goal.z - p.z)
	var want := speed * clampf(left.length() / 0.8, 0.35, 1.0) * (1.7 if left.length() > 14.0 else 1.0)
	w["mv"] = move_toward(float(w.get("mv", 0.0)), want, delta * 5.0)
	var sep := _apart(n, Vector2(p.x, p.z))
	# getting nowhere (counted by ground covered, so shuffling back and forth on one spot counts too)
	var from: Vector3 = w.get("ja", Vector3.INF)
	if from == Vector3.INF or Vector2(p.x - from.x, p.z - from.z).length() > 0.4:
		w["ja"] = p
		w["jam"] = 0.0
	else:
		w["jam"] = float(w.get("jam", 0.0)) + delta
	# most of a second of that: they squeeze past, shoulder to shoulder, for a second and a half (waiting for them to pass, or
	# bearing off round them, is what held them there)
	w["sq"] = 1.5 if float(w["jam"]) > 0.6 else maxf(0.0, float(w.get("sq", 0.0)) - delta)
	var squeeze: bool = w["sq"] > 0.0
	if squeeze:
		sep = Vector2.ZERO
	else:
		d = _round(n, Vector2(p.x, p.z), d)
	var spd: float = w["mv"]
	var moved := false
	# round something solid they keep to the side they began on (turning back each step, Kaia stood in the fire ring)
	var side: float = w.get("side", 1.0)
	# the push away from a neighbour may not hold them against a wall (Sefu, between the captain and the rover's flank)
	if sep != Vector2.ZERO and not main.walk_open(p + Vector3(sep.x, 0, sep.y) * maxf(delta, 0.05)):
		sep = Vector2.ZERO
	for turn in [0.0, 0.7 * side, 1.4 * side, -0.7 * side, -1.4 * side, 2.2 * side, -2.2 * side]:
		var dd := d.normalized().rotated(turn)
		var np := p + Vector3(dd.x, 0, dd.y) * minf(spd * delta, maxf(d.length(), 0.01)) + Vector3(sep.x, 0, sep.y) * delta
		if (main.walk_open(np) or left.length() < 0.8) and (squeeze or _room(n, p, np)):
			p = np
			cs.facing = V3Crew._turn(cs.facing, dd, delta)
			moved = true
			if turn != 0.0:
				w["side"] = signf(turn)
			break
	if not moved:
		spd = 0.0
		w["mv"] = 0.0
	_foot(n, nd, cs, p)
	cs.steady_gait = true
	cs.drive(delta, spd, 0)
	return false


func _foot(n: String, nd: Node3D, cs, p: Vector3) -> void:
	nd.global_position = Vector3(p.x, main.ground.height_at(p.x, p.z), p.z)
	if cs.push != 0.7:
		cs.push = 0.7
		cs.sink = 0.0
		cs.shadow_on = true
	if main.get("trail") != null:
		main.trail.feet("crew_" + n, nd.global_position, nd.global_position.y, nd.visible)


## somebody in the way ahead: bear off round them in good time
func _round(n: String, p: Vector2, d: Vector2) -> Vector2:
	var dir := d.normalized()
	for m in rv().crew.keys() + [""]:
		if m == n or m == "" and not main.captain.visible or m != "" and rv().crew[m]["state"] == "in":
			continue
		var v: Vector2 = _pos(m) - p
		var along := v.dot(dir)
		var off := dir.cross(v)
		if along > 0.0 and along < 2.2 and absf(off) < 1.15 and v.length() < d.length() + 0.6:
			return d.rotated((-1.0 if off >= 0.0 else 1.0) * lerpf(1.1, 0.35, along / 2.2))
	return d


## a step may not take them closer than an arm's length to somebody
func _room(n: String, from: Vector3, to: Vector3) -> bool:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	for m in rv().crew.keys() + [""]:
		if m == n or m == "" and not main.captain.visible or m != "" and rv().crew[m]["state"] == "in":
			continue
		var q := _pos(m)
		var d := b.distance_to(q)
		if d < 0.9 and d < a.distance_to(q) - 0.0001:
			return false
	return true


func _apart(n: String, p: Vector2) -> Vector2:
	var push := Vector2.ZERO
	var others := []
	for m in rv().crew:
		if m != n and rv().crew[m]["node"].visible and rv().crew[m]["state"] != "in":
			others.append(_pos(m))
	if main.captain.visible:
		others.append(_cap2())
	for o in others:
		var v: Vector2 = p - o
		if v.length() < 1.1 and v.length() > 0.02:
			push += v.normalized() * (1.1 - v.length()) * 2.4
	return push


func _kneel(n: String, look: Vector2, delta: float) -> void:
	if n == "":
		var d := look - _cap2()
		if d.length() > 0.2:
			main.captain.facing = d.normalized()
			main.cs.facing = d.normalized()
		return                             # stance() puts him on one knee
	_stand_at(n, look, delta, 1)


func _stand_at(n: String, look: Vector2, delta: float, stance := 0) -> void:
	var c: Dictionary = rv().crew[n]
	var d := look - _pos(n)
	if d.length() > 0.2:
		c["cs"].facing = V3Crew._turn(c["cs"].facing, d.normalized(), delta)
	c["cs"].drive(delta, 0.0, stance)


## nothing to do for the moment: step back from the work and look on
func _stand_by(n: String, delta: float) -> void:
	var c: Dictionary = rv().crew[n]
	var sep := _apart(n, _pos(n))
	if sep.length() > 0.05:
		var np: Vector3 = c["node"].global_position + Vector3(sep.x, 0, sep.y) * delta
		if main.walk_open(np):
			_foot(n, c["node"], c["cs"], np)
	_stand_at(n, fire, delta)


## a rolled bundle on the shoulder while they carry
func _bundle(n: String, on: bool) -> void:
	if n == "" or not on:
		if _bundles.has(n):
			main.pieces.drop_chunk("camp_b_" + n)
			_bundles.erase(n)
		return
	if _bundles.has(n) or not main.pieces.has("rc_bundle"):
		return
	_bundles[n] = _loose("camp_b_" + n, "rc_bundle")


func _loose(key: String, id: String) -> Node3D:
	var pc = main.pieces
	var was: bool = pc.shadows
	pc.shadows = false
	pc.begin_chunk(key)
	pc.add(id, Vector3.ZERO, 0.75 if id == "rc_bundle" else 1.0)
	var nd: Node3D = pc.end_chunk()
	pc.shadows = was
	return nd


# ------------------------------------------------------------------ up: the crew settle
func _all_up() -> void:
	phase = "set"
	if kind == "foot":
		play.note("Camp's up.")
	var names := _w.keys().filter(func(n): return n != "")
	_w.erase("")
	var seats := []
	for i in SEATS.size():
		if has("seat%d" % i):
			seats.append(things["seat%d" % i]["at"])
	if kind == "foot":
		for a in [PI * 0.9, PI * 1.25, PI * 1.6, PI * 0.1, PI * 0.45]:
			seats.append(fire + _scr(Vector2.from_angle(a) * 2.0))
	names.sort_custom(func(a, _b): return a != "Kaia")        # Kaia has the watch when there are not enough stools
	var watch := kind == "rover" and names.size() > 1
	for i in names.size():
		var n: String = names[i]
		var s := {"sit": kind == "rover", "face": fire, "t": randf_range(35.0, 80.0), "mv": 0.0, "home": Vector2.ZERO}
		if watch and i == names.size() - 1 or i >= seats.size():
			s["sit"] = false
			s["watch"] = true
			s["at"] = _watch_spot(0)
			s["leg"] = 0
		else:
			var free: Array = seats.filter(func(q): return not _seat.values().any(func(o): return o["at"] == q))
			free.sort_custom(func(a, b): return _pos(n).distance_to(a) < _pos(n).distance_to(b))
			s["at"] = free[0]
		s["home"] = s["at"]
		_seat[n] = s
		rv().crew[n]["camp_at"] = _g(s["at"])
		_w.erase(n)
	_w = {}
	if kind == "rover" and not names.is_empty():
		var who: String = "Mira" if names.has("Mira") else names[0]
		_crew_say(who, "Fire's good. Pull up a stool, Captain.")


func _watch_spot(leg: int) -> Vector2:
	for k in 8:
		var q := fire + _scr(Vector2.from_angle(-PI * 0.5 + (leg + k) * 2.1) * (7.5 - k * 0.5))
		if main.walk_open(_g(q)) and things.values().all(func(t): return (t["at"] as Vector2).distance_to(q) > float(t["r"]) + 0.4):
			return q
	return fire + _scr(Vector2(0, -3.4))


func _life() -> void:
	if play.on("combat") and play.combat.in_fight():
		for n in _seat.keys():
			_prev[n] = "follow"
			_release(n)


func _rest(n: String, s: Dictionary, delta: float) -> void:
	var c: Dictionary = rv().crew[n]
	var cs = c["cs"]
	if not _go(n, s, s["at"], WALK if not s.get("watch", false) else 1.2, delta):
		return
	s["t"] = float(s["t"]) - delta
	if s.get("watch", false):
		# the watch: stands looking out, walks on to the next corner now and then
		_stand_at(n, _pos(n) * 2.0 - fire, delta)
		if s["t"] <= 0.0:
			s["leg"] = int(s["leg"]) + 1
			s["at"] = _watch_spot(s["leg"])
			s["t"] = randf_range(14.0, 26.0)
		c["camp_at"] = _g(s["at"])
		return
	if s["at"] == s["home"]:
		var d: Vector2 = s["face"] - _pos(n)
		cs.facing = d.normalized()
		var nd: Node3D = c["node"]
		if s["sit"] and cs.has_held("sit"):
			nd.global_position = _g(s["at"], SIT_Y)
			cs.play("sit")
			cs.advance(delta, 0.0)
		else:
			cs.drive(delta, 0.0, 1)
		if s["t"] <= 0.0:
			# up for a moment: something from the case, a look at the station, the tent
			var keys := ["case", "boxes", "bank", "tent"].filter(func(k): return has(k))
			if keys.is_empty() or _seat.values().any(func(o): return o["at"] != o["home"] and not o.get("watch", false)):
				s["t"] = 20.0
			else:
				var k: String = keys[randi() % keys.size()]
				s["spot"] = Vector2.INF
				s["at"] = _stand(n, k)
				s["look"] = things[k]["at"]
				s["t"] = randf_range(3.0, 6.0)
		return
	_stand_at(n, s["look"], delta, 1)
	if s["t"] <= 0.0:
		s["at"] = s["home"]
		s["t"] = randf_range(45.0, 100.0)


func _release(n: String) -> void:
	_bundle(n, false)
	_w.erase(n)
	_seat.erase(n)
	if n == "":
		return
	var c: Dictionary = rv().crew[n]
	c.erase("v3")
	if c["state"] != "camp":
		return
	c["state"] = "out"
	if String(_prev.get(n, "")) != "":
		var q: bool = play.crew.quiet
		play.crew.quiet = true
		play.crew.order(n, "follow")
		play.crew.quiet = q


func _release_all() -> void:
	for n in _w.keys() + _seat.keys():
		if n != "" and _w.has(n) and int(_w[n]["task"]) >= 0 and int(_w[n]["task"]) < _tasks.size() and not _tasks[int(_w[n]["task"])]["done"]:
			_tasks[int(_w[n]["task"])]["by"] = null
		_release(n)


# ------------------------------------------------------------------ down
## BREAK CAMP / STRIKE CAMP. then_mount: who climbs into the rover when it is packed ([] = everyone, null = nobody)
func strike(then_mount = null) -> String:
	if phase == "" or phase == "down":
		if phase == "down" and then_mount != null:
			_then_mount = then_mount
		return ""
	if kind == "rover" and rv() != null:
		rv().camp = false
	if phase == "look":
		_release_all()
		_reset()
		if then_mount != null:
			rv().mount_up(then_mount)
		return ""
	var keep: Dictionary = _prev.duplicate()
	for n in _w.keys() + _seat.keys():
		_bundle(n, false)
	phase = "down"
	cook_t = -1.0
	charge_t = -1.0
	var here := _seat.keys() + _w.keys().filter(func(n): return n != "")
	_seat = {}
	_recruit()
	for n in here:
		if keep.has(n):
			_prev[n] = keep[n]
	if _w.size() > 1 and kind == "rover":
		_w.erase("")
	_tasks = []
	for key in ["solar", "tent", "seat3", "seat2", "seat1", "seat0", "stool1", "lamp2", "lamp1", "bank", "case", "boxes", "mast", "cook", "fire"]:
		if has(key):
			_tasks.append({"who": "Rook" if key in ["mast", "solar", "bank"] else "", "key": key, "to": -1, "s": DOWN_S.get(key, 0.8), "carry": false, "by": null, "done": false, "k": 0.0})
	_then_mount = then_mount
	if quick:
		finish_now()
	return "Breaking camp."


func _all_down() -> void:
	var mount = _then_mount
	_release_all()
	_reset()
	if mount != null and rv() != null:
		rv().mount_up(mount)


func _reset() -> void:
	phase = ""
	kind = ""
	things = {}
	_tasks = []
	_w = {}
	_seat = {}
	_then_mount = null
	cook_t = -1.0
	charge_t = -1.0
	play.body.camp = {}
	_solid_tick(true)
	_draw()


func _clear_all() -> void:
	_release_all()
	if kind == "rover" and rv() != null:
		rv().camp = false
	_reset()


## everything at once (tests, saves from before)
func finish_now() -> void:
	_art()
	if phase == "look":
		_read(_grid.size())
		while not _plan_step():
			pass
		_settled_plan()
	if phase in ["up", "down"]:
		for t in _tasks:
			t["done"] = true
			things[t["key"]]["stage"] = maxi(int(t["to"]), int(things[t["key"]]["stage"])) if phase == "up" else -1
		for n in _w:
			_bundle(n, false)
		if phase == "up":
			_all_up()
		else:
			_all_down()
			return
	_solid_tick(true)
	_draw()


# ------------------------------------------------------------------ drawing
func _draw() -> void:
	var pc = main.pieces
	pc.drop_chunk("camp")
	pc.drop_chunk("camp_mast")
	_mast = null
	if things.values().any(func(t): return int(t["stage"]) >= 0):
		pc.begin_chunk("camp")
		for key in things:
			var th: Dictionary = things[key]
			var s := int(th["stage"])
			if s < 0 or key == "mast":
				continue
			var id := _pic(th["st"][mini(s, th["st"].size() - 1)])
			if id == "":
				continue
			var at: Vector2 = th["at"]
			if key == "cook":
				at += _scr(Vector2(0, -0.06))       # the pot hangs in front of the flames
			pc.add(id, _g(at), 0.8 if key == "fire" else 1.0, flip and key in ["tent", "solar", "bank"])
		pc.end_chunk()
	if has("mast"):
		var id2 := _pic(things["mast"]["st"][int(things["mast"]["stage"])])
		if id2 != "":
			_mast = _loose("camp_mast", id2)
	if main.get("hf") != null:
		main.hf.mark_dirty()
	_wires()


## the cable from the solar wing to the station and on to the rover, lying on the ground
func _wires() -> void:
	if _cable != null:
		_cable.queue_free()
		_cable = null
	if not has("bank"):
		return
	var runs := []
	var b: Vector2 = things["bank"]["at"]
	if has("solar"):
		runs.append([things["solar"]["at"], b])
	if kind == "rover" and _rover_by():
		var l: Vector3 = rv().to_local(_g(b))
		var e: Vector3 = rv().to_global(Vector3(clampf(l.x, -2.6, 2.6), 0, clampf(l.z, -1.2, 1.2)))
		runs.append([b, Vector2(e.x, e.z)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in runs:
		var a: Vector2 = r[0]
		var d: Vector2 = r[1] - a
		var side := d.normalized().orthogonal()
		var n := maxi(3, int(d.length() / 0.4))
		var last := []
		for i in n + 1:
			var k := float(i) / n
			var p := a + d * k + side * (sin(k * PI) * 0.45 + sin(k * TAU * 1.5) * 0.12)
			var now := [_g(p + side * 0.035, 0.03), _g(p - side * 0.035, 0.03)]
			if not last.is_empty():
				for v in [last[0], now[0], last[1], last[1], now[0], now[1]]:
					st.add_vertex(v)
			last = now
	_cable = MeshInstance3D.new()
	_cable.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.09, 0.08, 0.08)
	_cable.material_override = m
	_cable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cable)


## solid once nobody stands in it
func _solid_tick(all := false) -> void:
	var sl: Array = main.scatter.solids
	for key in _solids.keys():
		if not has(key):
			sl.erase(_solids[key])
			_solids.erase(key)
	if not all and Engine.get_process_frames() % 10 != 0:
		return
	for key in things:
		var th: Dictionary = things[key]
		var half: Vector2 = th["half"]
		if int(th["stage"]) < 0 or _solids.has(key) or half == Vector2.ZERO:
			continue
		if flip and key in ["tent", "solar"]:
			half = Vector2(half.y, half.x)       # a mirrored picture runs the other way on the ground
		var r := Rect2(th["at"] - half, half * 2.0)
		var on: bool = main.captain.visible and r.grow(0.3).has_point(_cap2())
		if rv() != null:
			for n in rv().crew:
				on = on or rv().crew[n]["state"] != "in" and r.grow(0.2).has_point(_pos(n))
		if on:
			continue
		_solids[key] = r
		sl.append(r)
	play.body._tent_rect = _solids.get("tent")


## what moves: the mast on its rover, the bundles, the flames
func _scene(_delta: float) -> void:
	var back: Vector3 = main.rig.camera.global_basis.z
	if _mast != null and rv() != null:
		_mast.global_position = rv().to_global(MAST_AT) + back * 3.4       # in front of the rover's own picture
	for n in _bundles:
		var nd: Node3D = rv().crew[n]["node"]
		(_bundles[n] as Node3D).global_position = nd.global_position + Vector3(0, 1.32, 0) + back * 1.0
	if rv() != null:
		rv().camp_light = has("mast") and int(things["mast"]["stage"]) >= 2 and batt > 0.01
	var burn: bool = lit() and main.captain.global_position.distance_to(_g(fire)) < 140.0
	if burn and _fx.is_empty():
		_make_fire()
	for p in _fx:
		p.emitting = burn
		if burn:
			p.global_position = _g(fire, 0.15 if p.name == "Flame" else 1.0)


func _make_fire() -> void:
	for k in ["Flame", "Smoke"]:
		var fl: bool = k == "Flame"
		var pf := CPUParticles3D.new()
		pf.name = k
		pf.amount = 14 if fl else 12
		pf.lifetime = 0.65 if fl else 5.0
		pf.direction = Vector3.UP
		pf.spread = 14.0
		pf.gravity = Vector3(0, 1.4, 0) if fl else Vector3(0.3, 0.8, -0.1)
		pf.initial_velocity_min = 0.5
		pf.initial_velocity_max = 1.0
		pf.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		pf.emission_sphere_radius = 0.15
		var q := QuadMesh.new()
		q.size = Vector2(0.34, 0.46) if fl else Vector2(1.1, 1.1)
		q.material = main._fire.mesh.material
		pf.mesh = q
		var g := Gradient.new()
		if fl:
			g.set_color(0, Color(1.0, 0.92, 0.55, 1.0))
			g.add_point(0.4, Color(1.0, 0.55, 0.15, 0.9))
			g.set_color(g.get_point_count() - 1, Color(0.8, 0.2, 0.05, 0.0))
		else:
			g.set_color(0, Color(0.42, 0.40, 0.38, 0.0))
			g.add_point(0.2, Color(0.50, 0.48, 0.46, 0.28))
			g.set_color(g.get_point_count() - 1, Color(0.62, 0.60, 0.58, 0.0))
		pf.color_ramp = g
		add_child(pf)
		_fx.append(pf)


func lamps() -> Array:
	if not lit() and not has("lamp1") and not has("lamp2"):
		return []
	var out := []
	var t := Time.get_ticks_msec()
	if lit():
		var fl := 0.88 + 0.12 * sin(t * 0.011) * sin(t * 0.0037)
		out.append([_g(fire, 0.6), Color(1.0, 0.55, 0.22) * 0.75 * fl, 10.0, 0.3])
	if kind == "foot" or batt > 0.01:
		for k in ["lamp1", "lamp2"]:
			if has(k):
				out.append([_g(things[k]["at"], 1.6), Color(1.0, 0.74, 0.42) * 0.5, 6.5, 0.0])
	return out


# ------------------------------------------------------------------ power
func _power(delta: float) -> void:
	var h := hours()
	if _last_h < 0.0:
		_last_h = h
		_last_hour = main.hour
		return
	var dh := h - _last_h
	if dh <= 0.0:                              # sleeping turns the clock without the running hours
		dh = 0.0
	var turned := fposmod(float(main.hour) - _last_hour, 24.0)
	dh = maxf(dh, turned) if turned < 23.0 else dh
	_last_h = h
	_last_hour = main.hour
	var t: float = main.hour - dh
	while dh > 0.0:
		var s := minf(dh, 0.25)
		dh -= s
		t += s
		var hr := fposmod(t, 24.0)
		var sun := clampf(sin((hr - 6.0) / 14.0 * PI), 0.0, 1.0) if hr > 6.0 and hr < 20.0 else 0.0
		if main.get("storm") != null and main.storm != null:
			sun *= 1.0 - 0.9 * float(main.storm.gloom())
		if has("solar") and int(things["solar"]["stage"]) >= 1:
			batt += sun * SUN_H * s
		if kind == "rover" and is_up() and sun < 0.25:
			batt -= DRAIN_H * s
		if rv() != null and absf(rv().speed) > 1.0:
			batt += DRIVE_H * s
	batt = clampf(batt, 0.0, 1.0)
	if kind == "rover" and batt <= 0.01 and not _low_said and is_up():
		_low_said = true
		play.note("The rover's battery is flat. The camp lights are out until the sun is on the panels.")
	elif batt > 0.1:
		_low_said = false
	if play.on("cave") and not play.cave.lamps_down.is_empty() and main.time_run:
		var was := lamp
		lamp = maxf(0.0, lamp - delta / LAMP_S)
		if was >= 0.12 and lamp < 0.12:
			play.note("Your set-down lamp is dimming. Charge it at the rover's station.")


func _deep():
	return play.cave.get("deep") if play.on("cave") else null


## what the station could fill: [names]
func needs_charge() -> Array:
	var out := []
	var d = _deep()
	if d != null and float(d.cell) < 0.97:
		out.append("torch")
	if lamp < 0.97:
		out.append("lamps")
	var n: int = play.kit.pack.count("cell_flat")
	if n > 0:
		out.append("%d spent cell%s" % [n, "" if n == 1 else "s"])
	return out


func power_line() -> String:
	var pct := roundi(batt * 100.0)
	var h: float = main.hour
	var sun := h > 7.0 and h < 19.0
	return "Rover battery %d%%. %s" % [pct, "The panels are charging it." if sun and batt < 1.0 else ("Full." if batt >= 1.0 else "No sun on the panels.")]


func charge() -> String:
	if charge_t >= 0.0:
		return "Charging."
	var n := needs_charge()
	if n.is_empty():
		return "Your gear is full. " + power_line()
	if batt < CHARGE_COST and not (main.hour > 7.0 and main.hour < 19.0):
		return "Not enough in the battery. It fills when the sun is on the panels."
	charge_t = 0.0
	return "On charge: %s. Stay near camp." % ", ".join(n)


func _charge(delta: float) -> void:
	if charge_t < 0.0:
		return
	if not has("bank") or _cap2().distance_to(things["bank"]["at"]) > CHARGE_R:
		charge_t = -1.0
		play.note("You unplug your gear.")
		return
	charge_t += delta
	var d = _deep()
	if d != null:
		d.cell = minf(1.0, float(d.cell) + delta / CHARGE_S)
	lamp = minf(1.0, lamp + delta / CHARGE_S)
	batt = maxf(0.0, batt - CHARGE_COST * delta / CHARGE_S)
	if charge_t >= CHARGE_S:
		charge_t = -1.0
		var n: int = play.kit.pack.take("cell_flat", 99)
		if n > 0:
			play.kit.pack.add("cell", n)
		play.note("Charged and ready: torch, lamps%s." % (" and %d cell%s" % [n, "" if n == 1 else "s"] if n > 0 else ""))


# ------------------------------------------------------------------ cooking
## how the ingredients read and what a pot holds of each: id -> [tag, worth in the pot, most at once]
const FOODS := {"forage": ["root", 0.24, 3], "meal": ["ration", 0.5, 1]}
## the first line whose tags are all in the pot names the dish (add lines as new food comes: meat, berries, fish)
const DISHES := [
	[["root", "ration", "water"], "Root and ration stew"],
	[["root", "ration"], "Fried roots and ration"],
	[["root", "water"], "Root broth"],
	[["ration", "water"], "Ration soup"],
	[["root"], "Fire-roasted roots"],
	[["ration"], "Hot ration"],
	[["water"], "Hot tea"],
]


func _stores() -> Array:
	return [play.kit.pack] + ([play.kit.rover_box] if play.kit.rover_near() or kind == "rover" and has("boxes") else [])


func _have(id: String) -> int:
	var n := 0
	for s in _stores():
		n += int(s.count(id))
	return n


## what the pot would be right now: {name, take {id: n}, worth, drink} ({} = nothing to cook)
func recipe() -> Dictionary:
	var take := {}
	var tags := []
	var worth := 0.0
	for id in FOODS:
		var n := mini(_have(id), int(FOODS[id][2]))
		if n > 0:
			take[id] = n
			tags.append(FOODS[id][0])
			worth += float(FOODS[id][1]) * n
	var drink: bool = play.body.canteen > 0 or _have("water") > 0
	if drink:
		tags.append("water")
	if tags.is_empty():
		return {}
	for d in DISHES:
		if (d[0] as Array).all(func(t): return tags.has(t)):
			return {"name": d[1], "take": take, "worth": worth + (0.06 if drink and worth > 0.0 else 0.0), "drink": drink}
	return {}


func cook() -> String:
	if cook_t >= 0.0:
		return ""
	if not lit():
		return "The fire isn't lit yet."
	dish = recipe()
	if dish.is_empty():
		return "Nothing to cook. Dig roots in the woods, buy rations in Halden, fill your canteen at the creek."
	if not things.has("cook"):
		_thing("cook", ["rc_cook"], fire, 0.5, Vector2.ZERO)
	_set_stage("cook", 0)
	cook_t = 0.0
	return "%s on the fire." % dish["name"]


func _cook(delta: float) -> void:
	if cook_t < 0.0:
		return
	if not main.captain.visible or _cap2().distance_to(fire) > 7.0:
		cook_t = -1.0
		play.note("You leave the pot. Nothing is used up.")
		return
	if _still():
		_kneel("", fire, delta)
	cook_t += delta
	if cook_t < COOK_S:
		return
	cook_t = -1.0
	dish = recipe()                         # what he has now (he may have eaten while it heated)
	if dish.is_empty():
		return
	for id in dish["take"]:
		var left: int = dish["take"][id]
		for s in _stores():
			left -= int(s.take(id, left)) if left > 0 else 0
	var b = play.body
	if dish["drink"]:
		if b.canteen > 0:
			b.canteen -= 1
		else:
			for s in _stores():
				if s.take("water", 1) > 0:
					break
		b.water = minf(1.0, b.water + 0.3)
	var worth: float = dish["worth"]
	if worth <= 0.0:
		b.rest = minf(1.0, b.rest + 0.05)
		play.note("Hot tea. It warms you through.")
		return
	b.food = minf(1.0, b.food + minf(worth, BOWL))
	fed_until = hours() + FED_H
	var more := clampi(roundi((worth - BOWL) / BOWL + 0.2), 0, 2)
	var put: int = play.kit.pack.add("stew", more) if more > 0 else 0
	play.note("%s. Hot and good.%s" % [dish["name"], "" if put == 0 else " %d more bowl%s packed for the road." % [put, "" if put == 1 else "s"]])


## a hot meal keeps hunger off for a while (V3Body asks)
func hunger_k() -> float:
	return 0.5 if well_fed() else 1.0


func well_fed() -> bool:
	return fed_until > hours()


# ------------------------------------------------------------------ for the valley and the interface
## 1 = he is down on one knee at the work or the pot
func stance() -> int:
	if cook_t >= 0.0 and main.captain.visible and _still():
		return 1
	return 1 if _w.has("") and String(_w[""]["step"]) == "work" and int(_w[""]["task"]) >= 0 else 0


func _still() -> bool:
	var st = main.get("_stick")
	return not (st is Vector2 and (st as Vector2).length() > 0.1) and _cap2().distance_to(fire) < 3.0


func markers() -> Array:
	var out := []
	if phase in ["", "look", "down"] or not main.captain.visible:
		return out
	var c := _cap2()
	if lit() or phase == "up":
		var d := c.distance_to(fire)
		if d < 6.0:
			var items := []
			if phase == "up" and _w.is_empty():
				items.append(["KEEP SETTING UP", "camp_go", true])
			if phase == "set":
				items.append(["SLEEP", "sleep", true])
			if lit() and cook_t < 0.0:
				var r := recipe()
				items.append(["COOK · %s" % String(r["name"]).to_upper() if not r.is_empty() else "COOK", "camp_cook", false])
			if lit():
				items.append(["REST BY THE FIRE", "rest", false])
			items.append(["BREAK CAMP" if kind == "rover" else "STRIKE CAMP", "camp_strike", false])
			out.append({"title": "Camp", "key": "camp", "pos": _g(fire, 1.4), "icon": "fire", "r": 6.0, "items": items,
				"ring": cook_t / COOK_S if cook_t >= 0.0 else 0.0})
	if has("bank") and c.distance_to(things["bank"]["at"]) < 3.5:
		out.append({"title": "Charging station · %d%%" % roundi(batt * 100.0), "key": "camp_power", "pos": _g(things["bank"]["at"], 1.5), "icon": "bolt", "r": 3.5,
			"items": [["CHARGE GEAR", "camp_charge", not needs_charge().is_empty()]], "ring": charge_t / CHARGE_S if charge_t >= 0.0 else 0.0})
	return out


func press(id: String) -> String:
	match id:
		"camp_cook": return cook()
		"camp_charge": return charge()
		"camp_go":
			if phase == "up":
				_recruit()
			return ""
	return ""


func _crew_say(n: String, t: String) -> void:
	if rv() != null and rv().crew.has(n) and rv().crew[n]["node"].visible:
		rv()._say("%s: %s" % [n, t])
	else:
		play.note(t)


# ------------------------------------------------------------------ the save
func save_state() -> Dictionary:
	var d := {"batt": batt, "lamp": lamp, "fed": fed_until}
	if phase in ["up", "set"]:
		var l := {}
		for k in things:
			l[k] = [things[k]["st"], things[k]["at"].x, things[k]["at"].y, things[k]["r"], things[k]["half"].x, things[k]["half"].y, things[k]["stage"]]
		d["camp"] = {"kind": kind, "x": fire.x, "z": fire.y, "flip": flip, "things": l}
		if kind == "rover":
			d["camp"]["rover"] = [rv().position.x, rv().position.z, rv().heading]
	return d


func load_state(d) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	batt = float(d.get("batt", batt))
	lamp = float(d.get("lamp", lamp))
	fed_until = float(d.get("fed", -1.0))
	_load = d.get("camp", {})


## after the save is read (V3Body calls it when it had a camp): stands as it was left, whatever was half done is done
func restore() -> void:
	_art()
	var e := _load
	_load = {}
	if e.is_empty():
		var c: Dictionary = play.body.camp         # a save from before the camp kit
		if c.is_empty():
			return
		kind = "foot"
		fire = Vector2(float(c["x"]), float(c["z"]))
		flip = float(c.get("s", 1.0)) < 0.0
		for k in KIT_FOOT:
			var o: Vector2 = k[2]
			_thing(k[0], k[1], fire + _scr(Vector2(-o.x if flip else o.x, o.y)), k[3], k[4])
	else:
		kind = e["kind"]
		fire = Vector2(float(e["x"]), float(e["z"]))
		flip = bool(e["flip"])
		for k in e["things"]:
			var t: Array = e["things"][k]
			_thing(k, t[0], Vector2(t[1], t[2]), t[3], Vector2(t[4], t[5]))
	for k in things:
		if k != "cook" or kind == "rover":
			things[k]["stage"] = things[k]["st"].size() - 1
	if kind == "rover":
		var r = rv()
		if r == null:
			_reset()
			return
		var rp: Array = e["rover"]
		r.position = Vector3(rp[0], main.ground.height_at(rp[0], rp[1]), rp[1])
		r.heading = rp[2]
		r.camp = true
	phase = "up"
	_recruit()
	_w.erase("")
	for n in _w:
		_prev[n] = "" if kind == "rover" else _prev[n]
	_all_up()
	for n in _seat:
		rv().crew[n]["node"].global_position = _g(_seat[n]["at"])
	play.body.camp = {"x": fire.x, "z": fire.y, "t": hours(), "s": -1.0 if flip else 1.0}
	_solid_tick(true)
	_draw()
