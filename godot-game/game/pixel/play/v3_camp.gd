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
##   THE BIG TENT (12-30, Grigor: "the camp from the rover should be bigger, with large enough tent for the whole squad
##                and for the to do things there too"): 8.4 x 4.8 m, he walks in like into a house (walk_in.gd), six cots,
##                a map table, a stove. The squad does all of it from one order, he can stay in his seat.
##   LIFE         each of them picks something that suits them and the hour (PLACES, LIKES): a stool by the fire, cards,
##                the bench, the maps, the washing, the telescope, the rover, a round on watch, their own cot at night
##
## Crew here are in the rover's own "camp" state with "v3" set (burro_rover._crew_step leaves them to this node). Any
## order takes them out of it again, and somebody else picks up their piece. Mates he PLACED somewhere stay there.
## Art: pixel/camp (blender/pixel_town/campkit.py), its own small pack on the phone (outfit_camp); until it is here the
## older cmp_* pieces stand in.
## For others: ask_items(who), ask(id, who), busy(name), lend(name), back(name) (V3Asks); floor_y(pos); heat_at(pos) 0..1 warmth of the fire; is_up(); lamp_k() how bright a set-down hand lamp burns.

const PACK := "res://pixel/camp/camp_col.png"
const LIB := "res://pixel/camp/camp_pieces.json"
const OLD := {"rc_tent2": "cmp_tent", "rc_bivy2": "cmp_tent", "rc_lantern": "cmp_lantern", "rc_stool": "cmp_chair", "rc_case": "cmp_case"}

## the kits: key, pictures by stage, place from the fire in screen metres (right, up), clear radius, solid half size,
## what it costs the fit to leave it out (12 if not said)
const KIT_ROVER := [
	["fire", ["camp_fire"], Vector2(0, 0), 2.3, Vector2(0.4, 0.4), 60.0],
	["tent", ["rc_squad0", "rc_squad1", "rc_squad2"], Vector2(-5.0, 4.0), 4.9, SQ_HALF, 60.0],
	["solar", ["rc_solar0", "rc_solar1", "rc_solar2"], Vector2(6.2, 0.6), 2.1, Vector2(1.8, 0.8)],
	["bank", ["rc_bank"], Vector2(4.4, 3.4), 0.9, Vector2(0.6, 0.4)],
	["boxes", ["rc_boxes"], Vector2(1.7, 4.2), 0.9, Vector2(0.6, 0.4)],
	["case", ["rc_case"], Vector2(3.0, 2.2), 0.6, Vector2(0.4, 0.4), 6.0],
	["table", ["rc_table"], Vector2(3.6, -2.7), 1.5, Vector2(0.7, 0.4), 5.0],
	["bench", ["rc_bench"], Vector2(-3.8, -2.6), 1.3, Vector2(0.9, 0.4), 5.0],
	["line", ["rc_line"], Vector2(-7.4, -2.4), 1.8, Vector2.ZERO, 1.5],
	["scope", ["rc_scope"], Vector2(0.6, -5.2), 0.8, Vector2(0.3, 0.3), 1.5],
	["lamp1", ["rc_lantern"], Vector2(-1.7, -3.7), 0.45, Vector2(0.15, 0.15)],
	["lamp2", ["rc_lantern"], Vector2(4.6, -0.9), 0.45, Vector2(0.15, 0.15)],
]
const SQ_HALF := Vector2(4.2, 2.4)
## the big tent keeps to the north of the fire, its way in towards it: metres on the ground (x, z), best first
const SQ_AT := [Vector2(-0.7, -6.4), Vector2(0.8, -6.4), Vector2(-2.2, -6.4), Vector2(-0.7, -7.4), Vector2(2.4, -6.6), Vector2(-3.8, -6.6), Vector2(1.0, -8.2), Vector2(-2.6, -8.2)]
const SMALL_TENT := ["rc_tent0", "rc_tent1", "rc_tent2"]
const KIT_FOOT := [
	["fire", ["camp_fire"], Vector2(0, 0), 1.5, Vector2(0.4, 0.4)],
	["tent", ["rc_bivy0", "rc_bivy1", "rc_bivy2"], Vector2(-2.2, 3.0), 1.7, Vector2(1.0, 0.6)],
	["lamp1", ["rc_lantern"], Vector2(2.3, 1.7), 0.4, Vector2(0.15, 0.15)],
	["stool1", ["rc_stool"], Vector2(1.6, -0.5), 0.4, Vector2.ZERO],
]
const SEATS := [Vector2(-1.8, 0.35), Vector2(1.8, 0.35), Vector2(-1.3, -1.35), Vector2(1.3, -1.35), Vector2(-0.95, 1.65), Vector2(0.95, 1.65)]
const TABLE_SEATS := [Vector2(-1.1, 0.0), Vector2(1.1, 0.0)]      ## stools at the ends of the table (ground x, z)
## who sets up what: [who, key, to stage, seconds, carried from the rover]
const TASKS_ROVER := [
	["Rook", "mast", 3, 5.0, false], ["Rook", "solar", 2, 5.0, true], ["Rook", "bank", 0, 2.5, true],
	["Mira", "fire", 0, 3.5, false], ["Mira", "cook", 0, 2.0, true], ["Mira", "seat0", 0, 0.8, true], ["Mira", "seat1", 0, 0.8, false], ["Mira", "line", 0, 2.5, true],
	["Odile", "tent", 0, 2.0, true], ["Odile", "tent", 2, 4.0, false], ["Odile", "beds", 0, 3.5, true], ["Odile", "bench", 0, 2.5, true],
	["Sefu", "boxes", 0, 1.5, true], ["Sefu", "tent", 1, 4.0, false], ["Sefu", "case", 0, 1.2, true],
	["Kaia", "lamp1", 0, 1.4, true], ["Kaia", "seat2", 0, 0.8, false], ["Kaia", "seat3", 0, 0.8, false], ["Kaia", "table", 0, 1.5, true], ["Kaia", "tseat0", 0, 0.8, false], ["Kaia", "tseat1", 0, 0.8, false],
	["Kaia", "lamp2", 0, 1.4, false], ["Kaia", "seat4", 0, 0.8, false], ["Kaia", "seat5", 0, 0.8, false], ["Kaia", "scope", 0, 1.5, true],
]
const TASKS_FOOT := [
	["", "fire", 0, 3.0, false], ["", "tent", 0, 1.2, false], ["", "tent", 1, 2.4, false], ["", "tent", 2, 2.4, false],
	["", "lamp1", 0, 1.2, false], ["", "stool1", 0, 0.8, false],
]
const DOWN_S := {"tent": 3.0, "solar": 3.0, "mast": 3.0, "fire": 1.5}
const SIT_Y := -0.42                 ## the seated picture hangs from its hips: this puts them on the stool
const BULKY := ["tent", "solar", "bank", "boxes", "table", "bench"]      ## carried back to the rover; small things go under an arm
const GRID := 23                     ## the ground read: this many metres each way, one point a metre
const WALK := 2.5
const CARRY := 2.2
const HELP_R := 30.0                 ## m: followers this near lend a hand
const REST_R := 16.0                 ## m: on foot, the helpers come along again once he is this far off

## power (Sam): hours are game hours (main.hour_s each, 75 s since 12-31)
const DRAIN_H := 1.0 / 30.0          ## the work light and lanterns over a night: about a third of the battery
const SUN_H := 1.0 / 6.0             ## full sun
const DRIVE_H := 1.0 / 40.0          ## a trickle from the engine
const CHARGE_S := 20.0               ## real seconds near the station to fill what he carries
const CHARGE_COST := 0.08
const CHARGE_R := 12.0
const LAMP_S := 1500.0               ## a set-down hand lamp's light on one charge, like the torch's cell
## cooking (Lili): simple; hot food is worth more than the same things raw
const COOK_S := 6.0
const CHEF_S := 14.0                 ## a mate takes their time over it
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
var _by_order := false               ## "set up camp here" said to the squad: on foot too he only looks on
var _chef := ""                      ## who stirs the pot when it isn't him
var _lent := {}                      ## name -> true: off on an errand, back to the camp after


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


## the ground they have trodden flat (V3Snow)
func spots() -> Array:
	return [fire] if phase != "" and fire != Vector2.ZERO else []


## how warm the camp fire makes a spot: 1 beside it, 0 from 6 m out (or no fire)
func heat_at(p: Vector3) -> float:
	if in_tent(Vector2(p.x, p.z)) and has("beds"):
		return 0.7                          # the stove
	if not lit():
		return 0.0
	return 1.0 - smoothstep(1.5, 6.0, Vector2(p.x, p.z).distance_to(fire))


# ------------------------------------------------------------------ the big tent
func big() -> bool:
	return things.has("tent") and things["tent"]["st"][0] == "rc_squad0"


func tent_up() -> bool:
	return big() and int(things["tent"]["stage"]) >= 2


## a point of the tent's own plan (x east, y north, metres from its middle) on the ground
func _tl(x: float, y: float) -> Vector2:
	return things["tent"]["at"] + Vector2(x, -y)


func in_tent(p: Vector2, g := 0.0) -> bool:
	if not tent_up():
		return false
	var d: Vector2 = (p - things["tent"]["at"]).abs() - SQ_HALF
	return maxf(d.x, d.y) < g


## the ground under it is never quite flat: its floor lies on the highest spot, its front hem on the lowest
var _tlo := 0.0
var _thi := 0.0
func _tent_level() -> void:
	_tlo = 1e9
	_thi = -1e9
	var c: Vector2 = things["tent"]["at"]
	for i in 11:
		for j in 7:
			var y: float = main.ground.height_at(c.x + (i / 5.0 - 1.0) * SQ_HALF.x, c.y + (j / 3.0 - 1.0) * SQ_HALF.y)
			_thi = maxf(_thi, y)
			if i == 0 or j == 6:
				_tlo = minf(_tlo, y)


## the tent's floor under somebody (his own step asks this too), NAN outside it
func floor_y(p: Vector3) -> float:
	return _thi + 0.03 if in_tent(Vector2(p.x, p.z)) else NAN


func _g_in(p: Vector2, up := 0.0) -> Vector3:
	var g := _g(p)
	var f := floor_y(g)
	return Vector3(p.x, (g.y if is_nan(f) else f) + up, p.y)


var _spec := {}
func _tent_spec() -> Dictionary:
	if _spec.is_empty():
		_spec = main.pieces.piece("rc_squad2").get("inside", {})
	return _spec


var _room_e := {}                  ## the tent's line in scatter.inside while it stands
func _room_tick() -> void:
	if tent_up() and not _tent_spec().is_empty():
		if _room_e.is_empty():
			var c: Vector2 = things["tent"]["at"]
			_room_e = {"id": "camp_tent", "cut": _spec["cut"], "p": Vector3(c.x, _thi, c.y), "spec": _spec, "rect": Rect2(c - SQ_HALF, SQ_HALF * 2.0)}
			main.scatter.inside.append(_room_e)
	elif not _room_e.is_empty():
		main.scatter.inside.erase(_room_e)
		_room_e = {}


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
		elif r.crew[n]["state"] == "leave":     # on their way down the Outrider's ramp already
			r.by_ramp(n, false)
	_begin(Vector2(r.position.x, r.position.z))
	_crew_say("Rook", "Setting up here. Stay in your seat, Captain, we've got it." if r.aboard else "Setting up here. We've got it, Captain.")
	return true


## out of the seat, beside their door
func _step_out(n: String) -> void:
	var r = rv()
	var c: Dictionary = r.crew[n]
	var s: int = c["seat"]
	if s >= 0:
		r.seats[s] = ""
		r._rider(s, false)
		if c["state"] == "in" and r.has_method("by_ramp"):
			r.by_ramp(n)                    # the Outrider: down the ramp once it lies on the ground, then to work
			return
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
			if not c["node"].visible and not c.has("exit") or play.crew.flown.has(n) or cb != null and cb.crew_down.has(n):
				continue
			if play.on("roles") and String(play.roles.task.get(n, {}).get("kind", "")) == "ask":
				continue                       # on an errand he sent them on (V3Asks)
			var p: Vector3 = c["node"].global_position
			if Vector2(p.x, p.z).distance_to(_gc if phase == "look" else fire) > (60.0 if kind == "rover" else HELP_R):
				continue
			_prev[n] = ord
			_free(n)
			c["state"] = "camp"
			c["v3"] = true
			_w[n] = {"task": -1, "step": "", "t": 0.0, "mv": 0.0}
	if kind == "foot" and not _by_order or _w.is_empty():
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
		_grid[_gi] = 1 if main.walk_open(q) and main.ground.kinds_at(p.x, p.y).g < 0.05 and not main.ground.lava_near(p.x, p.y, 1.5) else 0
		_gi += 1


## how far a point is from something already placed: [place, radius] or [place, 0, half size] (a tent's long box)
func _gap(p: Vector2, e: Array) -> float:
	if e.size() > 2:
		var d: Vector2 = (p - e[0]).abs() - e[2]
		return Vector2(maxf(d.x, 0.0), maxf(d.y, 0.0)).length()
	return p.distance_to(e[0]) - float(e[1])


func _clear(p: Vector2, r: float, placed: Array) -> bool:
	for e in placed:
		if _gap(p, e) < r + 0.3:
			return false
	if kind == "rover" and _rover_gap(p) < r + 0.9:
		return false
	var l := p - _gc
	return _level(l - Vector2(r, r), l + Vector2(r, r), func(q: Vector2) -> bool: return q.distance_to(l) <= r + 0.6) < 0.35 + 0.22 * r


## how much the ground rises over a patch of the read (99 = something stands in it or it's off the read)
func _level(a: Vector2, b: Vector2, inside := Callable()) -> float:
	var side := GRID * 2 + 1
	var lo := 1e9
	var hi := -1e9
	for z in range(floori(a.y), ceili(b.y) + 1):
		for x in range(floori(a.x), ceili(b.x) + 1):
			if inside.is_valid() and not inside.call(Vector2(x, z)):
				continue
			if absi(x) > GRID or absi(z) > GRID:
				return 99.0
			var i := (z + GRID) * side + x + GRID
			if _grid[i] == 0:
				return 99.0
			lo = minf(lo, _gh[i])
			hi = maxf(hi, _gh[i])
	return hi - lo


## does the big tent at c stand on the straight way from the rover to the fire
func _between(p: Vector2, c: Vector2) -> bool:
	for i in range(1, 12):
		if _gap(_gc.lerp(p, i / 12.0), [c, 0.0, SQ_HALF]) < 0.8:
			return true
	return false


## the big tent with its middle at c: the rise under it, 99 = it doesn't fit there
func _tent_fits(c: Vector2, placed: Array) -> float:
	for e in placed:
		if _gap(e[0], [c, 0.0, SQ_HALF]) < float(e[1]) + 0.5:
			return 99.0
	for i in 9:
		for j in 5:
			if (i % 8 == 0 or j % 4 == 0) and _rover_gap(c + Vector2(i / 4.0 - 1.0, j / 2.0 - 1.0) * SQ_HALF) < 1.6:
				return 99.0
	var l := c - _gc
	var up := _level(l - SQ_HALF - Vector2(0.6, 0.6), l + SQ_HALF + Vector2(0.6, 0.9))
	return up if up < 0.75 else 99.0


## metres of free ground between a point and the rover's body
func _rover_gap(p: Vector2) -> float:
	var r = rv()
	var l: Vector3 = r.to_local(Vector3(p.x, r.position.y, p.y))
	if r.turret_on:                         # the Outrider: wider, and her ramp lies out behind her
		return Vector2(maxf(maxf(l.x - 3.8, -5.0 - l.x), 0.0), maxf(absf(l.z) - 2.35, 0.0)).length()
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
			for d in [7.0, 9.0, 11.5, 13.5]:
				var p: Vector2 = _gc + dir * d
				var behind := maxf(0.0, dir.dot(up))       # up the picture from her: she would stand in front of the fire
				if _rover_gap(p) > lerpf(3.2, 6.5, minf(behind * 1.6, 1.0)) and _clear(p, 2.3, []):
					var t := 99.0
					var w := 0
					while w < SQ_AT.size() and t > 90.0:       # is there a place for the big tent beside this fire?
						t = _tent_fits(p + SQ_AT[w], [[p, 2.3]])
						if t < 90.0 and _between(p, p + SQ_AT[w]):
							t += 1.4                  # the tent between her and the fire: a long way round with every load
						w += 1
					out.append([p, behind * 6.0 + maxf(0.0, _rover_gap(p) - 6.5) * 0.7 + (40.0 if t > 90.0 else t * 8.0 + w * 0.5)])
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
	var tiny := false
	var cost := base + (0.4 if mirror else 0.0)
	if kind == "foot":
		placed.append([_cap2(), 0.6])
	for e in (KIT_ROVER if kind == "rover" else KIT_FOOT):
		var o: Vector2 = e[2]
		if mirror:
			o.x = -o.x
		var want := p + _scr(o)
		var out_cost: float = e[5] if e.size() > 5 else 12.0
		if e[0] == "tent" and kind == "rover":
			for w in SQ_AT.size():
				var up := _tent_fits(p + SQ_AT[w], placed)
				if up < 90.0:
					at["tent"] = p + SQ_AT[w]
					placed.append([at["tent"], 0.0, SQ_HALF])
					placed.append([at["tent"] + Vector2(0.7, 3.4), 0.6])       # the way in stays free
					cost += up * 8.0 + w * 0.5 + (11.0 if _between(p, at["tent"]) else 0.0)
					break
			if at.has("tent"):
				continue
			small = true                       # no room for the big one here: a small tent
			cost += 30.0
			want = p + _scr(Vector2(5.1 if mirror else -5.1, 2.4))
		var q := p if e[0] == "fire" else _find(want, 2.7 if small and e[0] == "tent" else e[3], placed, 7.0 if e[0] in ["solar", "bank"] else 4.0)
		if q == Vector2.INF and small and e[0] == "tent":
			q = _find(want, 1.7, placed, 5.0)        # among trees the big tent has no room: the small one goes up
			if q != Vector2.INF:
				tiny = true
				at["tent"] = q
				placed.append([q, 1.7])
				cost += 10.0
				continue
		if q == Vector2.INF:
			cost += out_cost
			continue
		cost += q.distance_to(want)
		at[e[0]] = q
		placed.append([q, 2.7 if small and e[0] == "tent" else e[3]])
	return {"cost": cost, "at": at, "flip": mirror, "small": small, "tiny": tiny}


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
			if rv().aboard:
				rv().mount_up()               # back in, to look for a better place
		else:
			play.note(why)
		return
	fire = _best["at"]["fire"]
	flip = _best["flip"]
	for e in (KIT_ROVER if kind == "rover" else KIT_FOOT):
		if _best["at"].has(e[0]):
			var k: Array = e
			if e[0] == "tent" and _best["small"]:
				k = KIT_FOOT[1] if _best["tiny"] else ["tent", SMALL_TENT, Vector2.ZERO, 2.7, Vector2(1.9, 1.2)]
			_thing(e[0], k[1], _best["at"][e[0]], k[3], k[4])
	if kind == "rover":
		_thing("mast", ["rc_mast1", "rc_mast2", "rc_mast3", "rc_mast4"], _mast_spot(), 0.5, Vector2.ZERO)
		_thing("cook", ["rc_cook"], fire, 0.5, Vector2.ZERO)
		for i in SEATS.size():
			var o: Vector2 = SEATS[i]
			if big() or i < 4 or main.walk_open(_g(fire + _scr(o))):
				_thing("seat%d" % i, ["rc_stool"], fire + _scr(o), 0.4, Vector2.ZERO)
		if things.has("table"):
			for i in 2:
				_thing("tseat%d" % i, ["rc_stool"], things["table"]["at"] + TABLE_SEATS[i], 0.4, Vector2.ZERO)
		if big():
			_tent_level()
			_thing("beds", ["beds"], _tl(-0.35, -0.6), 0.5, Vector2.ZERO)      # cots and all, carried in (drawn with the room)
	for t in (TASKS_ROVER if kind == "rover" else TASKS_FOOT):
		if things.has(t[1]):
			_tasks.append({"who": t[0], "key": t[1], "to": t[2], "s": t[3], "carry": t[4], "by": null, "done": false, "k": 0.0})
	phase = "up"
	play.body.camp = {"x": fire.x, "z": fire.y, "t": hours(), "s": -1.0 if flip else 1.0}


func _thing(key: String, st: Array, at: Vector2, r: float, half: Vector2) -> void:
	things[key] = {"st": st, "at": at, "r": r, "half": half, "stage": -1}


## the mast stands on the rover's rear deck
const MAST_AT := Vector3(-3.1, 1.3, -0.5)
const MAST_AT_OUT := Vector3(-3.15, 1.2, 1.9)      # the Outrider: beside her tail, clear of the ramp
func _mast_spot() -> Vector2:
	var r = rv()
	var p: Vector3 = r.to_global(Vector3(-4.6, 0, 2.3) if r.turret_on else Vector3(MAST_AT.x - 1.75, 0, MAST_AT.z))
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
				_read(150)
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
	_room_tick()
	_tread_t += delta
	if _tread_t > 20.0:
		_tread_t = 0.0
		for key in things:
			if int(things[key]["stage"]) >= 0:
				_tread(key)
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
	_free(n)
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
		if t["key"] == "cook" and phase == "up" and not has("fire") or t["key"] == "beds" and phase == "up" and not tent_up():
			continue
		if t["key"] == "tent" and phase == "down" and _tent_in_use(n):
			continue                       # everybody out, and the cots, before it comes down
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
			if not t["done"] and t["by"] == null and not t["key"] in ["tent", "beds"] and not (t["key"] == "cook" and not has("fire")) and t["key"] != "fire":
				if _tasks.filter(func(o): return not o["done"] and o["who"] == t["who"]).size() > 1:
					return i
	return spare


func _tent_in_use(n: String) -> bool:
	if not big():
		return false
	if has("beds"):
		return true
	if main.captain.visible and in_tent(_cap2(), 0.3):
		if _age - _shoo > 9.0:
			_shoo = _age
			_crew_say("Odile", "Out you come, Captain. The tent's next.")
		return true
	return rv().crew.keys().any(func(m): return m != n and rv().crew[m]["state"] != "in" and in_tent(_pos(m), 0.3))
var _shoo := -99.0


# ------------------------------------------------------------------ the people
func _people(delta: float) -> void:
	for n in _w.keys():
		_worker(n, _w[n], delta)
	for n in _seat.keys():
		if not _mine(n):
			_free(n)
			_seat.erase(n)
			rv().crew[n].erase("v3")
			continue
		_rest(n, _seat[n], delta)
	_hidden()


## who is in the tent is seen only once the captain is in it too (its side dissolves then)
func _hidden() -> void:
	if rv() == null:
		return
	var open: bool = main.walk_in != null and main.walk_in.is_inside("camp_tent")
	for n in rv().crew:
		var c: Dictionary = rv().crew[n]
		var inn: bool = c["state"] != "in" and in_tent(_pos(n), -0.05)
		if inn or _in_now.has(n):
			c["cs"].visible = (not inn or open) and not (_seat.has(n) and _seat[n].get("abed", false))
			c["cs"].indoor = inn
			if inn:
				_in_now[n] = true
			else:
				_in_now.erase(n)
var _in_now := {}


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
	if key == "beds":
		return at
	if key == "tent" and big():
		var got := Vector2.INF                 # along its near side or at an end, never through it
		for o in [Vector2(-2.4, 3.15), Vector2(2.9, 3.15), Vector2(5.0, 0.6), Vector2(-5.0, 0.6)]:
			var q: Vector2 = at + o
			if main.walk_open(_g(q)) and (got == Vector2.INF or q.distance_to(_pos(n)) < got.distance_to(_pos(n))) \
					and _w.keys().all(func(m): return m == n or (_w[m].get("spot", Vector2.INF) as Vector2).distance_to(q) > 1.15):
				got = q
		if got != Vector2.INF:
			return got
	var dir := (fire - at).normalized() if at.distance_to(fire) > 1.0 else (_pos(n) - at).normalized()
	if key.begins_with("seat"):
		dir = (at - fire).normalized()
	if dir.length() < 0.5:
		dir = _scr(Vector2(0, -1))
	var half: Vector2 = th["half"]
	var r := maxf(half.x, half.y) + 0.75
	for a in [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2]:
		var q := at + dir.rotated(a) * r
		if not main.walk_open(_g(q)) or _kept(q, key):
			continue
		if _w.keys().all(func(o): return o == n or (_w[o].get("spot", Vector2.INF) as Vector2).distance_to(q) > 1.15):
			return q
	return at + dir * r


const RACK := [Vector3(-4.75, 0, -1.0), Vector3(-4.75, 0, 0.7), Vector3(-3.2, 0, 2.35), Vector3(-3.2, 0, -2.35), Vector3(-1.4, 0, 2.35), Vector3(-1.4, 0, -2.35)]
## round the Outrider: both sides of the ramp (never at its foot, where the others come down), and by her sides
const RACK_OUT := [Vector3(-4.2, 0, -1.65), Vector3(-4.2, 0, 1.65), Vector3(-1.2, 0, 2.95), Vector3(-5.5, 0, -2.0), Vector3(-5.5, 0, 2.0), Vector3(-1.2, 0, -2.95), Vector3(-2.6, 0, 2.95), Vector3(-2.6, 0, -2.95), Vector3(0.4, 0, 2.95), Vector3(0.4, 0, -2.95), Vector3(2.0, 0, 2.95), Vector3(2.0, 0, -2.95)]
func _racks() -> Array:
	return RACK_OUT if rv().turret_on else RACK


func _rack_spot(n: String) -> Vector2:
	var best := Vector2.INF
	var bd := 1e9
	for l in _racks():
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
	if n != "" and rv().crew[n].has("exit"):
		return                              # still on the rover's ramp
	if int(w["task"]) < 0:
		var i := _next(n) if phase in ["up", "down"] else -1
		if i < 0:
			w["spot"] = w.get("spot", _pos(n))
			if n != "" and _seat.is_empty():
				if phase == "down" and in_tent(_pos(n), 0.4):
					_go(n, w, _tl(0.7, -3.6), WALK, delta)
				else:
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
	if s >= 0:
		_tread(key)
	if key == "mast":
		if s >= 0:
			_tick_sound("click", 0.7)
	elif main.time_run:
		_dust(th["at"], th["r"])


## the brush under the kit is trodden flat, and stays so while it stands (V3Props lets it come up again after)
func _tread(key: String) -> void:
	if play.get("props") == null or not play.props.has_method("flatten_under") or key == "mast":
		return
	var th: Dictionary = things[key]
	var half: Vector2 = th["half"] + Vector2(0.8, 0.8)
	if flip and key in ["tent", "solar"] and not (key == "tent" and big()):
		half = Vector2(half.y, half.x)
	play.props.flatten_under(Transform3D(Basis.IDENTITY, _g(th["at"])), half.x, half.y)
var _tread_t := 0.0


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
	# half a minute on one way: near enough to do it from here, the others are waiting for the camp
	if w.get("way", Vector2.INF) != to:
		w["way"] = to
		w["way_t"] = 0.0
	w["way_t"] = float(w["way_t"]) + delta
	if float(w["way_t"]) > 30.0 and left.length() < 6.0 and not w.has("home"):
		w["way_t"] = 0.0
		w["mv"] = 0.0
		return true
	# somebody standing by the very spot keeps them off it: a pace short will do
	w["near"] = float(w.get("near", 0.0)) + delta if left.length() < 0.9 else 0.0
	if left.length() < 0.25 or w["near"] > 2.0 and not w.has("home"):
		w["mv"] = 0.0
		w["near"] = 0.0
		w.erase("an")
		return true
	var goal: Vector3 = main.walker().steer("camp_" + n, p, _g(to), delta) if left.length() > 1.2 else _g(to)
	goal = play.crew._unstick(n, nd, goal, delta) if left.length() > 2.5 else goal
	p = nd.global_position
	if w.get("via", Vector2.INF) != Vector2.INF:
		goal = _g(w["via"])
		w["via_t"] = float(w.get("via_t", 0.0)) + delta
		if Vector2(goal.x - p.x, goal.z - p.z).length() < 0.35 or w["via_t"] > 3.0:
			w["via"] = Vector2.INF
			w["via_t"] = 0.0
	var d := Vector2(goal.x - p.x, goal.z - p.z)
	var want := speed * clampf(left.length() / 0.8, 0.35, 1.0) * (1.7 if left.length() > 14.0 else 1.0)
	w["mv"] = move_toward(float(w.get("mv", 0.0)), want, delta * 5.0)
	var sep := _apart(n, Vector2(p.x, p.z))
	if not main.walk_open(p + Vector3(sep.x, 0, sep.y) * delta):
		sep = Vector2.ZERO                 # the push must not pin them against the rover's side or a wall
	# pinned (the captain on one side, the rover on the other): 2.5 s on the same spot, then they squeeze past
	var here := Vector2(p.x, p.z)
	if not w.has("an"):
		w["an"] = here
		w["an_t"] = 0.0
	w["an_t"] = float(w["an_t"]) + delta
	w["sq"] = maxf(float(w.get("sq", 0.0)) - delta, 0.0)
	if float(w["an_t"]) > 2.5:
		if here.distance_to(w["an"]) < 0.5:
			w["sq"] = 2.5
			main.walker().forget("camp_" + n)      # and look for another way round
			w["via"] = _way_out(here, to)
		w.erase("an")
	var squeeze: bool = float(w["sq"]) > 0.0
	if squeeze:
		sep = Vector2.ZERO
	else:
		d = _round(n, here, d)
	# a piece went down where they stood: straight out of it first (Rook stood in the supply case for good, beside town)
	var shut: bool = left.length() >= 0.8 and not main.walk_open(p)
	if shut:
		var o := _nearest_open(here)
		if o != Vector2.INF:
			d = o - here
			sep = Vector2.ZERO
	var spd: float = w["mv"]
	var moved := false
	# round something solid they keep to the side they began on (turning back each step, Kaia stood in the fire ring)
	var side: float = w.get("side", 1.0)
	for turn in [0.0, 0.7 * side, 1.4 * side, -0.7 * side, -1.4 * side, 2.2 * side, -2.2 * side]:
		var dd := d.normalized().rotated(turn)
		var np := p + Vector3(dd.x, 0, dd.y) * minf(spd * delta, maxf(d.length(), 0.01)) + Vector3(sep.x, 0, sep.y) * delta
		if (shut or main.walk_open(np) or left.length() < 0.8) and _room(n, p, np, 0.65 if squeeze else 0.9):
			p = np
			cs.facing = V3Crew._turn(cs.facing, dd, delta)
			moved = true
			if turn != 0.0:
				w["side"] = signf(turn)
			break
	# nowhere to step without walking into somebody: wait for them to pass
	if not moved:
		spd = 0.0
		w["mv"] = 0.0
	_foot(n, nd, cs, p)
	cs.steady_gait = true
	cs.drive(delta, spd, 0)
	return false


## stuck against something: a spot a pace or two off from which there is a way on
func _way_out(p: Vector2, to: Vector2) -> Vector2:
	var tried := 0
	for r in [1.2, 2.2]:
		for i in 8:
			var q: Vector2 = p + (to - p).normalized().rotated([0.6, -0.6, 1.3, -1.3, 2.0, -2.0, 2.7, PI][i]) * r
			if not main.walk_open(_g(q)) or not main.walk_open(_g(p.lerp(q, 0.5))) or not main.walk_open(_g(p.lerp(q, 0.8))):
				continue
			if main.walker().clear(_g(q), _g(to)) or not main.walker().route(_g(q), _g(to)).is_empty():
				return q
			tried += 1
			if tried >= 3:
				return q
	return Vector2.INF


func _nearest_open(p: Vector2) -> Vector2:
	for r: float in [0.3, 0.6, 0.9, 1.3, 1.8]:
		for i in 12:
			var q: Vector2 = p + Vector2.from_angle(TAU * i / 12.0) * r
			if main.walk_open(_g(q)):
				return q
	return Vector2.INF


## no spot to kneel where another piece is going to stand
func _kept(q: Vector2, key: String) -> bool:
	for k in things:
		var h: Vector2 = things[k]["half"]
		if k != key and h != Vector2.ZERO and not (k == "tent" and big()):
			if flip and k in ["tent", "solar"]:
				h = Vector2(h.y, h.x)
			if _gap(q, [things[k]["at"], 0.0, h]) < 0.3:
				return true
	return false


func _foot(n: String, nd: Node3D, cs, p: Vector3) -> void:
	nd.global_position = _g_in(Vector2(p.x, p.z))
	if cs.push != 0.7:
		cs.push = 0.7
		cs.sink = 0.0
		cs.shadow_on = true
	if main.get("trail") != null and not in_tent(Vector2(p.x, p.z)):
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
func _room(n: String, from: Vector3, to: Vector3, arm: float) -> bool:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	for m in rv().crew.keys() + [""]:
		if m == n or m == "" and not main.captain.visible or m != "" and rv().crew[m]["state"] == "in":
			continue
		var q := _pos(m)
		var d := b.distance_to(q)
		if d < arm and d < a.distance_to(q) - 0.0001:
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


# ------------------------------------------------------------------ up: life round the camp
func _all_up() -> void:
	phase = "set"
	if kind == "foot":
		play.note("Camp's up.")
	var names := _w.keys().filter(func(n): return n != "")
	_w = {}
	names.sort_custom(func(a, _b): return a == "Kaia" and kind == "rover" and names.size() > 1)      # Kaia has the first watch
	for i in names.size():
		var n: String = names[i]
		_seat[n] = {"do": "", "at": _pos(n), "t": 0.0, "mv": 0.0}
		# they sit down together first; after a while each finds something to do
		_take(n, "watch" if i == 0 and kind == "rover" and names.size() > 1 else _free_seat(n), randf_range(20.0, 60.0))
	if kind == "rover" and not names.is_empty():
		var who: String = "Mira" if names.has("Mira") else names[0]
		_crew_say(who, "Camp's up. Fire's good, and there's a cot with your name on it." if has("beds") else "Fire's good. Pull up a stool, Captain.")


## what there is to do: id -> [where they stand, what they look at, how (sit, stand, work, lie, kneel, watch), seconds]
func _places() -> Dictionary:
	var out := {}
	if kind == "foot":
		var i := 0
		for a in [PI * 0.9, PI * 1.25, PI * 1.6, PI * 0.1, PI * 0.45]:
			out["fire%d" % i] = [fire + _scr(Vector2.from_angle(a) * 2.0), fire, "rest", 90.0]
			i += 1
		if lit():
			out["cook"] = [fire + _scr(Vector2(0.0, -1.3)), fire, "work", 200.0]
		return out
	for i in SEATS.size():
		if has("seat%d" % i):
			out["fire%d" % i] = [things["seat%d" % i]["at"], fire, "sit", 70.0]
	for i in 2:
		if has("tseat%d" % i) and has("table"):
			out["card%d" % i] = [things["tseat%d" % i]["at"], things["table"]["at"], "sit", 90.0]
	if has("bench"):
		out["bench"] = [things["bench"]["at"] + Vector2(-0.2, 0.95), things["bench"]["at"] + Vector2(-0.2, 0), "hands", 70.0]
	if has("line"):
		out["line"] = [things["line"]["at"] + Vector2(0.3, 0.75), things["line"]["at"] + Vector2(0.3, 0), "hands", 25.0]
	if has("scope"):
		out["scope"] = [things["scope"]["at"] + Vector2(-0.75, -0.1), things["scope"]["at"], "stand", 45.0]
	if has("bank"):
		out["bank"] = [_stand("", "bank"), things["bank"]["at"], "work", 18.0]
	if has("case"):
		out["case"] = [_stand("", "case"), things["case"]["at"], "work", 8.0]
	if has("boxes"):
		out["boxes"] = [_stand("", "boxes"), things["boxes"]["at"], "work", 10.0]
	if lit():
		out["cook"] = [fire + _scr(Vector2(0.0, -1.35)), fire, "work", 30.0]
	if _rover_by():
		var r3: Vector3 = rv().to_global(_racks()[2])
		var l: Vector3 = rv().to_global(_racks()[2] - Vector3(0, 0, 1.5))
		out["rover"] = [Vector2(r3.x, r3.z), Vector2(l.x, l.z), "work", 45.0]
	if has("beds") and tent_up() and not _tent_spec().is_empty():
		for i in 5:
			var c: Array = _spec["cots"][i]
			out["cot%d" % i] = [_tl(c[0], float(c[1]) - 1.45), _tl(c[0], c[1]), "lie", 80.0]
		for i in 2:
			var m: Array = _spec["table"][i]
			out["map%d" % i] = [_tl(m[0], m[1]), _tl(m[0], -0.75), "map", 40.0]
	out["watch"] = [_watch_spot(0), fire, "watch", 110.0]
	return out


## how much each of them likes what
const LIKES := {
	"Rook": {"rover": 5.0, "card": 4.0, "fire": 3.0, "bank": 2.0, "boxes": 1.0},
	"Mira": {"line": 3.0, "card": 3.0, "fire": 4.0, "boxes": 2.0, "scope": 1.0, "cook": 2.0},
	"Odile": {"bench": 7.0, "bank": 2.0, "map": 1.0, "fire": 2.0, "rover": 1.5},
	"Sefu": {"card": 4.0, "fire": 4.0, "case": 2.0, "boxes": 2.0, "map": 2.0, "cook": 2.0},
	"Kaia": {"map": 4.0, "scope": 4.0, "fire": 3.0, "card": 1.5},
}
const COT_OF := {"Rook": 0, "Mira": 1, "Odile": 2, "Sefu": 3, "Kaia": 4}


func late() -> bool:
	return main.hour >= 22.0 or main.hour < 6.0


func _taken(id: String, n: String) -> bool:
	return _seat.keys().any(func(m): return m != n and _seat[m]["do"] == id)


func _free_seat(n: String, pl := {}) -> String:
	if pl.is_empty():
		pl = _places()
	var best := ""
	for id in pl:
		if id.begins_with("fire") and not _taken(id, n) and (_cap2().distance_to(pl[id][0]) > 0.9 or not main.captain.visible):
			if best == "" or _pos(n).distance_to(pl[id][0]) < _pos(n).distance_to(pl[best][0]):
				best = id
	return best


## somebody has finished with what they were at: what next? The watch is always kept, at night the rest turn in
func _pick(n: String) -> String:
	var pl := _places()
	var was: String = _seat[n]["do"]
	if kind == "foot":
		return was if was.begins_with("fire") and pl.has(was) else _free_seat(n, pl)
	if _seat.size() > 1 and was != "watch" and not _taken("watch", n):
		return "watch"
	var cot := "cot%d" % COT_OF.get(n, 0)
	if late() and pl.has(cot):
		return cot if was != "watch" or randf() < 0.8 else _free_seat(n, pl)
	var sum := 0.0
	var w := {}
	for id in pl:
		if _taken(id, n) or id == was or main.captain.visible and _cap2().distance_to(pl[id][0]) < 0.9:
			continue
		var sort: String = id.rstrip("0123456789")
		var k: float = LIKES.get(n, {}).get(sort, 0.3)
		if sort in ["watch", "cot"]:
			continue
		if sort == "fire":
			k *= (1.0 if id == _free_seat(n, pl) else 0.0) * (2.0 if main.hour > 18.0 or main.hour < 9.0 else 1.0)
		elif sort == "card":
			k *= 3.0 if _taken("card0" if id == "card1" else "card1", n) else 0.6      # a hand is played by two
		elif sort == "scope":
			k *= 1.5 if main.hour > 19.5 or main.hour < 5.0 else 0.1
		elif sort == "map":
			k *= 1.5 if _taken("map0" if id == "map1" else "map1", n) else 0.6
		elif sort == "cook":
			k *= 1.0 if main.hour > 17.0 or main.hour < 9.0 else 0.3
		elif sort == "line" and main.hour > 20.0:
			k = 0.1
		w[id] = k
		sum += k
	var r := randf() * sum
	for id in w:
		r -= w[id]
		if r <= 0.0 and w[id] > 0.0:
			return id
	return _free_seat(n, pl)


## they go and do it (id from _places; t > 0: this long)
func _take(n: String, id: String, t := 0.0) -> void:
	var s: Dictionary = _seat[n]
	var pl := _places()
	if not pl.has(id):
		id = _free_seat(n, pl)
	if not pl.has(id):
		s.merge({"do": "", "at": _pos(n), "look": fire, "how": "stand", "t": 15.0, "there": false}, true)
		return
	var p: Array = pl[id]
	if s["do"] == id:
		s["t"] = t if t > 0.0 else float(p[3])
		return
	_free(n)
	s.merge({"do": id, "at": p[0], "look": p[1], "how": p[2], "t": t if t > 0.0 else float(p[3]) * randf_range(0.7, 1.4), "there": false, "leg": 0, "night": late()}, true)
	s.erase("home")
	s.erase("then")
	rv().crew[n]["camp_at"] = _g(s["at"])


## out of whatever they were in: up off the cot or the stool, on their feet beside it
func _free(n: String) -> void:
	if n == "" or rv() == null or not rv().crew.has(n):
		return
	var c: Dictionary = rv().crew[n]
	var cs = c["cs"]
	if cs.has_meta("camp_act"):
		cs.remove_meta("camp_act")
	if not _seat.has(n):
		return
	var s: Dictionary = _seat[n]
	if s.get("how", "") == "lie" and s.get("there", false):
		c["node"].global_position = _g_in(s["at"])
		if s.get("abed", false):
			s.erase("abed")
			_beds_draw()
	elif s.get("there", false) and s.get("how", "") == "sit":
		c["node"].global_position = _g_in(s["at"])
	s["there"] = false


func _watch_spot(leg: int) -> Vector2:
	for k in 8:
		var q := fire + _scr(Vector2.from_angle(-PI * 0.5 + (leg + k) * 2.1) * (8.0 - k * 0.5))
		if main.walk_open(_g(q)) and not in_tent(q, 1.2) and things.values().all(func(t): return t["half"] == SQ_HALF or (t["at"] as Vector2).distance_to(q) > float(t["r"]) + 0.4):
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
	var how: String = s["how"]
	if s.has("then") and not bool(s["there"]):
		s["t"] = float(s["t"]) - delta
		if s["t"] <= 0.0:
			_take(n, s["then"], 170.0)
			return
	if not bool(s["there"]):
		if not _go(n, s, s["at"], 1.2 if how == "watch" else WALK, delta):
			return
		s["there"] = true
		s["in"] = 0.0
	s["t"] = float(s["t"]) - delta
	s["in"] = float(s["in"]) + delta
	var nd: Node3D = c["node"]
	match how:
		"watch":
			# the watch: stands looking out, walks on to the next corner now and then
			_stand_at(n, _pos(n) * 2.0 - fire, delta)
			if s["in"] > 16.0:
				s["leg"] = int(s["leg"]) + 1
				s["at"] = _watch_spot(s["leg"])
				s["there"] = false
		"sit":
			cs.facing = ((s["look"] as Vector2) - _pos(n)).normalized()
			if cs.has_held("sit"):
				nd.global_position = _g(s["at"], SIT_Y)
				cs.push = 1.5                    # in front of the stool's own picture
				cs.play("sit")
				cs.advance(delta, 0.0)
			else:
				cs.drive(delta, 0.0, 1)
		"lie":
			_lie(n, s, delta)
		"kneel":
			_stand_at(n, s["look"], delta, 1)
		"work", "rest":
			cs.set_meta("camp_act", how)
			_stand_at(n, s["look"], delta, 0)
		"hands":
			# standing at the bench or the line: a hand out to it every little while
			_stand_at(n, s["look"], delta)
			_gesture(cs, s, ["press", "pickup"] if s["do"] == "line" else ["press"], 1.2, 3.0)
		"map":
			_stand_at(n, s["look"], delta)
			_gesture(cs, s, ["point", "talk"], 3.0, 8.0)
		_:
			_stand_at(n, s["look"], delta)
	c["camp_at"] = nd.global_position
	if s["t"] > 0.0:
		if how == "lie" and s.get("night", false) and not late() and not s.has("home"):
			s["home"] = true                      # morning: up one after the other
			s["t"] = randf_range(1.0, 14.0)
		return
	if s.has("then"):
		var to: String = s["then"]
		s.erase("then")
		_take(n, to, 150.0 + randf() * 40.0)
		return
	if how == "lie" and late():
		s["t"] = 60.0
		return
	if s["do"] == "cook" and _chef == n:
		return
	_take(n, _pick(n))


func _gesture(cs, s: Dictionary, list: Array, a: float, b: float) -> void:
	if s["in"] < float(s.get("next", 0.0)):
		return
	s["next"] = float(s["in"]) + randf_range(a, b)
	if play.get("moves") != null:
		play.moves.once(cs, list[randi() % list.size()])


## onto the cot: down on its edge, then tucked in under its blanket (a picture of its own for each of them, rc_sleep0..4;
## the drawn "lying" move is somebody who was knocked down, arms out)
func _lie(n: String, s: Dictionary, delta: float) -> void:
	var c: Dictionary = rv().crew[n]
	if s["in"] < 0.9:
		_stand_at(n, s["look"], delta, 1)
	elif not s.get("abed", false):
		s["abed"] = true
		c["node"].global_position = _g_in(s["look"])
		_beds_draw()


func _beds_draw() -> void:
	var pc = main.pieces
	pc.drop_chunk("camp_sleep")
	var who := _seat.keys().filter(func(n): return _seat[n].get("abed", false) and pc.has("rc_sleep%d" % COT_OF.get(n, 0)))
	if who.is_empty() or not tent_up():
		return
	var was: bool = pc.shadows
	pc.shadows = false
	pc.begin_chunk("camp_sleep")
	for n in who:
		pc.add("rc_sleep%d" % COT_OF.get(n, 0), _g_in(_seat[n]["look"]), 1.0)
	pc.end_chunk()
	pc.shadows = was


func _my_cot() -> Vector2:
	var c: Array = _tent_spec()["cots"][5] if not _tent_spec().is_empty() else [0.0, 0.0]
	return _tl(c[0], c[1])


# ------------------------------------------------------------------ asked by the captain (V3Asks, "sit by the fire", "cook something")
const JOB_OF := {"Rook": ["rover", "Look the rover over"], "Odile": ["bench", "See what you can mend"], "Mira": ["card", "Deal a hand of cards"],
	"Sefu": ["card", "Deal a hand of cards"], "Kaia": ["map", "Go over the maps"]}


## can this mate do something for the camp right now
func _able(n: String) -> bool:
	return phase == "set" and _seat.has(n)


## at most three things to ask of one of them ("" = the whole squad): [id, words, icon]
func ask_items(who: String) -> Array:
	if phase == "":
		if who != "" or not _can_here():
			return []
		return [["camp_up", "Set up camp here", "camp"]]
	if phase != "set" or main.captain.visible and _cap2().distance_to(fire) > 60.0:
		return []
	var out := []
	if who == "":
		if _seat.is_empty():
			return []
		if cook_t < 0.0:
			out.append(["camp_meal", "Cook something", "fire"])
		if kind == "rover":
			out.append(["camp_sleep", "Get some rest", "rest"])
		out.append(["camp_pack", "Pack up the camp", "camp"])
		return out
	if not _able(who) or kind != "rover":
		return []
	var s: Dictionary = _seat[who]
	var j: Array = JOB_OF.get(who, [])
	if not j.is_empty() and not String(s["do"]).begins_with(j[0]) and _open_place(who, j[0]) != "":
		out.append(["camp_job", j[1], "tool"])
	if has("beds") and s["how"] != "lie":
		out.append(["camp_sleep", "Get some sleep", "rest"])
	if not String(s["do"]).begins_with("fire"):
		out.append(["camp_fire", "Come and sit by the fire", "fire"])
	if s["do"] != "watch" and out.size() < 3:
		out.append(["camp_watch", "Keep watch", "eye"])
	return out.slice(0, 3)


func _open_place(n: String, sort: String) -> String:
	for id in _places():
		if String(id).rstrip("0123456789") == sort and not _taken(id, n):
			return id
	return ""


func _can_here() -> bool:
	var r = rv()
	if r != null and (r.aboard or main.captain.visible and _cap2().distance_to(Vector2(r.position.x, r.position.z)) < 40.0):
		return absf(r.speed) < 0.5
	return play.body.can_camp()


## he asks; "" = they're on it (the answer is spoken), else why not
func ask(id: String, who: String) -> String:
	match id:
		"camp_up":
			if phase != "":
				return "There's a camp up already."
			var r = rv()
			if r != null and (r.aboard or _cap2().distance_to(Vector2(r.position.x, r.position.z)) < 40.0):
				r.set_camp(true)
				return ""
			if not play.body.can_camp():
				return "Not here."
			_by_order = true
			kind = "foot"
			_begin(_cap2())
			_crew_say(_w.keys()[0] if not _w.is_empty() else "", "We'll put it up, Captain.")
			return ""
		"camp_pack":
			strike()
			_crew_say("Odile" if _w.has("Odile") else _any(), "Packing up.")
			return ""
	if phase != "set" or who != "" and not _able(who):
		return "The camp isn't up." if phase != "set" else "They're not at the camp."
	match id:
		"camp_meal":
			if cook_t >= 0.0:
				return "The pot's on already."
			dish = recipe()
			var n: String = who if who != "" else ("Mira" if _seat.has("Mira") else "Sefu" if _seat.has("Sefu") else _any())
			if n == "":
				return "Nobody here to cook."
			if dish.is_empty():
				return "There's nothing to cook. Roots, rations or water would do."
			if _taken("cook", n):
				for m in _seat:
					if _seat[m]["do"] == "cook":
						n = m
			if not things.has("cook"):
				_thing("cook", ["rc_cook"], fire, 0.5, Vector2.ZERO)
			_take(n, "cook", 200.0)
			_chef = n
			cook_t = 0.0
			_crew_say(n, "%s it is. Give me a minute." % dish["name"])
		"camp_sleep":
			var list: Array = _seat.keys() if who == "" else [who]
			var up := ""
			if who == "" and list.size() > 1:
				up = "Kaia" if list.has("Kaia") else list[0]
				for m in list:
					if _seat[m]["do"] == "watch":
						up = m
				_take(up, "watch", 160.0)
				list.erase(up)
			list = list.filter(func(m): return m != _chef)
			list.sort_custom(func(a, b): return COT_OF.get(a, 0) < COT_OF.get(b, 0))       # the far cots first, one after the other: no crush in the aisle
			for i in list.size():
				_seat[list[i]]["then"] = ("cot%d" % COT_OF.get(list[i], 0)) if has("beds") else _free_seat(list[i])
				_seat[list[i]]["t"] = 0.1 + i * 3.0
			_crew_say(who if who != "" else up, "Won't say no to that." if who != "" else "You lot turn in. I've got the watch.")
		"camp_fire":
			_take(who, _free_seat(who), 120.0)
			_crew_say(who, "Shove over, then.")
		"camp_watch":
			for m in _seat:
				if m != who and _seat[m]["do"] == "watch":
					_take(m, _free_seat(m), 60.0)
			_take(who, "watch", 180.0)
			_crew_say(who, "I've got the watch.")
		"camp_job":
			var j: Array = JOB_OF.get(who, ["", ""])
			var pl := _open_place(who, j[0])
			if pl == "":
				return "Somebody's at that already."
			_take(who, pl, 130.0)
			if j[0] == "card":
				for m in ["Sefu", "Rook", "Mira", "Kaia"]:
					if m != who and _seat.has(m) and _seat[m]["how"] != "lie" and _seat[m]["do"] != "watch" and _open_place(m, "card") != "" and m != _chef:
						_take(m, _open_place(m, "card"), 130.0)
						break
			_crew_say(who, {"rover": "I'll see what she's shaken loose.", "bench": "There's always something.", "card": "Loser does the washing up.", "map": "I'll mark what we've seen."}.get(j[0], "Aye."))
		_:
			return "Not now."
	return ""


func _any() -> String:
	for n in _seat.keys() + _w.keys():
		if n != "":
			return n
	return ""


## at work on the camp itself (putting it up or packing it): not to be sent off
func busy(n: String) -> bool:
	return phase in ["look", "up", "down"] and _w.has(n)


## off on a job of his from the camp: they get up and are free; true when they went
func lend(n: String) -> bool:
	if not _seat.has(n) or phase != "set":
		return false
	if _chef == n:
		_chef = ""
		cook_t = -1.0
	_free(n)
	_seat.erase(n)
	var c: Dictionary = rv().crew[n]
	c.erase("v3")
	c["state"] = "out"
	_lent[n] = true
	return true


## done with it: back to the camp, and a place by the fire
func back(n: String) -> void:
	if not _lent.has(n) and phase == "":
		return
	_lent.erase(n)
	if phase != "set" or _seat.has(n) or rv() == null or not rv().crew.has(n) or rv().crew[n]["state"] in ["in", "walk"]:
		return
	play.crew.orders.erase(n)
	var c: Dictionary = rv().crew[n]
	c["state"] = "camp"
	c["v3"] = true
	if not _prev.has(n):
		_prev[n] = ""
	_seat[n] = {"do": "", "at": _pos(n), "t": 0.0, "mv": 0.0}
	_take(n, _free_seat(n))


func _release(n: String) -> void:
	_bundle(n, false)
	_free(n)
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
	_lent = {}
	_chef = ""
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
	for key in ["beds", "solar", "scope", "line", "tseat1", "tseat0", "table", "bench", "seat5", "seat4", "tent", "seat3", "seat2", "seat1", "seat0", "stool1", "lamp2", "lamp1", "bank", "case", "boxes", "mast", "cook", "fire"]:
		if has(key):
			_tasks.append({"who": "Rook" if key in ["mast", "solar", "bank"] else "Sefu" if key == "beds" else "Odile" if key in ["tent", "bench"] else "", "key": key, "to": -1, "s": DOWN_S.get(key, 0.8), "carry": false, "by": null, "done": false, "k": 0.0})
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
	_by_order = false
	_chef = ""
	_lent = {}
	things = {}
	_tasks = []
	_w = {}
	_seat = {}
	_then_mount = null
	cook_t = -1.0
	charge_t = -1.0
	play.body.camp = {}
	_solid_tick(true)
	_room_tick()
	_hidden()
	_beds_draw()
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
			_room_tick()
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
			var p3 := _g(at)
			if key == "tent" and big():
				p3.y = _tlo if s >= 2 else (_tlo + _thi) * 0.5
			pc.add(id, p3, 0.8 if key == "fire" else 1.0, flip and (key in ["solar", "bank"] or key == "tent" and not big()))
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


## solid once nobody stands in it; the big tent's walls and the furniture inside it, with its way in left open
func _boxes(key: String) -> Array:
	var th: Dictionary = things[key]
	var half: Vector2 = th["half"]
	var at: Vector2 = th["at"]
	if key == "tent" and big():
		if int(th["stage"]) < 1:
			return []
		if int(th["stage"]) == 1 or _tent_spec().is_empty():
			return [Rect2(at - half, half * 2.0)]
		var out := []
		var w := half + Vector2(0.25, 0.25)
		var t := 0.62                        # (thicker than the half metre V3Walk steps along a line, or it looks straight through)
		out.append(Rect2(at.x - w.x, at.y - w.y, w.x * 2.0, t))
		out.append(Rect2(at.x - w.x, at.y - w.y, t, w.y * 2.0))
		out.append(Rect2(at.x + w.x - t, at.y - w.y, t, w.y * 2.0))
		var d: Array = _spec["doors"][0]
		var a := float(d[0]) - float(d[1]) * 0.5 + 0.2
		var b := float(d[0]) + float(d[1]) * 0.5 - 0.2
		out.append(Rect2(at.x - w.x, at.y + w.y - t, a + w.x, t))
		out.append(Rect2(at.x + b, at.y + w.y - t, w.x - b, t))
		for k in _spec["blocks"]:
			out.append(Rect2(at.x + k[0] - 0.15, at.y - k[3] - 0.15, k[2] - k[0] + 0.3, k[3] - k[1] + 0.3))
		return out
	if flip and key in ["tent", "solar"]:
		half = Vector2(half.y, half.x)       # a mirrored picture runs the other way on the ground
	return [Rect2(at - half, half * 2.0)]


func _solid_tick(all := false) -> void:
	var sl: Array = main.scatter.solids
	for id in _solids.keys():
		var key: String = _solids[id][1]
		if not has(key) or key == "tent" and _solids[id][2] != int(things[key]["stage"]):
			sl.erase(_solids[id][0])
			_solids.erase(id)
	if not all and Engine.get_process_frames() % 10 != 0:
		return
	for key in things:
		var st := int(things[key]["stage"])
		if st < 0 or things[key]["half"] == Vector2.ZERO:
			continue
		var i := -1
		if key == "tent" and big() and _solids.has("tent0") and (st == 1 or _solids.has("tent13")):
			continue
		for r in _boxes(key):
			i += 1
			if _solids.has(key + str(i)):
				continue
			var on: bool = main.captain.visible and r.grow(0.1 if key == "tent" else 0.3).has_point(_cap2())
			if rv() != null:
				for n in rv().crew:
					on = on or rv().crew[n]["state"] != "in" and r.grow(0.05 if key == "tent" else 0.2).has_point(_pos(n))
			if on:
				continue
			_solids[key + str(i)] = [r, key, st]
			sl.append(r)
	play.body._tent_rect = _solids["tent0"][0] if _solids.has("tent0") else null


## what moves: the mast on its rover, the bundles, the flames
func _scene(_delta: float) -> void:
	var back: Vector3 = main.rig.camera.global_basis.z
	if _mast != null and rv() != null:
		_mast.global_position = rv().to_global(MAST_AT_OUT if rv().turret_on else MAST_AT) + back * 3.4       # in front of the rover's own picture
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
	for pf in fire_puffs(main):
		add_child(pf)
		_fx.append(pf)


## flame and smoke of a small open fire, for whoever has one (V3Encounters' walkers too)
static func fire_puffs(main) -> Array:
	var out := []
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
		out.append(pf)
	return out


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
	if has("beds") and tent_up() and (main.walk_in == null or not main.walk_in.is_inside("camp_tent")):
		out.append([_g(_tl(0.7, -3.2), 1.3), Color(1.0, 0.68, 0.36) * 0.45, 5.0, 0.0])       # the glow out of its way in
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
	_chef = ""
	return "%s on the fire." % dish["name"]


func _cook(delta: float) -> void:
	if cook_t < 0.0:
		return
	if _chef != "":
		if not _seat.has(_chef) or _seat[_chef]["do"] != "cook":
			cook_t = -1.0
			_chef = ""
			return
		if not bool(_seat[_chef].get("there", false)):
			return
		_set_stage("cook", 0)
	elif not main.captain.visible or _cap2().distance_to(fire) > 7.0:
		cook_t = -1.0
		play.note("You leave the pot. Nothing is used up.")
		return
	if _chef == "" and _still():
		_kneel("", fire, delta)
	cook_t += delta
	if cook_t < (COOK_S if _chef == "" else CHEF_S):
		return
	cook_t = -1.0
	var by := _chef
	_chef = ""
	if by != "" and _seat.has(by):
		_seat[by]["t"] = 0.0
	dish = recipe()                         # what he has now (he may have eaten while it heated)
	if dish.is_empty():
		return
	for id in dish["take"]:
		var left: int = dish["take"][id]
		for s in _stores():
			left -= int(s.take(id, left)) if left > 0 else 0
	var b = play.body
	var there: bool = by == "" or main.captain.visible and _cap2().distance_to(fire) < 7.0
	if dish["drink"]:
		if b.canteen > 0:
			b.canteen -= 1
		else:
			for s in _stores():
				if s.take("water", 1) > 0:
					break
		if there:
			b.water = minf(1.0, b.water + 0.3)
	var worth: float = dish["worth"]
	if by != "":
		for m in _seat:
			if _seat[m]["do"].begins_with("fire") or _seat[m]["do"].begins_with("card"):
				_seat[m]["t"] = minf(float(_seat[m]["t"]), randf_range(1.0, 20.0))
	if not there and worth > 0.0:
		var n: int = play.kit.pack.add("stew", clampi(roundi(worth / BOWL), 1, 3))
		_crew_say(by, "%s's done, Captain. %s" % [dish["name"], "Yours is in your pack, still hot." if n > 0 else "Your pack's full, so we ate yours."])
		return
	if worth <= 0.0:
		if not there:
			_crew_say(by, "Tea's up, Captain.")
			return
		b.rest = minf(1.0, b.rest + 0.05)
		play.note("Hot tea. It warms you through.")
		return
	b.food = minf(1.0, b.food + minf(worth, BOWL))
	fed_until = hours() + FED_H
	var more := clampi(roundi((worth - BOWL) / BOWL + 0.2), 0, 2)
	var put: int = play.kit.pack.add("stew", more) if more > 0 else 0
	play.note(("" if by == "" else "%s hands you a bowl. " % by) + "%s. Hot and good.%s" % [dish["name"], "" if put == 0 else " %d more bowl%s packed for the road." % [put, "" if put == 1 else "s"]])


## a hot meal keeps hunger off for a while (V3Body asks)
func hunger_k() -> float:
	return 0.5 if well_fed() else 1.0


func well_fed() -> bool:
	return fed_until > hours()


# ------------------------------------------------------------------ for the valley and the interface
## 1 = he is down on one knee at the work or the pot
func stance() -> int:
	if cook_t >= 0.0 and _chef == "" and main.captain.visible and _still():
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
				"ring": cook_t / (COOK_S if _chef == "" else CHEF_S) if cook_t >= 0.0 else 0.0})
	if has("beds") and in_tent(c) and c.distance_to(_my_cot()) < 2.0:
		out.append({"title": "Your cot", "key": "camp_cot", "pos": _g_in(_my_cot(), 1.0), "icon": "rest", "r": 2.0, "items": [["SLEEP", "sleep", true]]})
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
	if big():
		_tent_level()
	phase = "up"
	_recruit()
	_w.erase("")
	for n in _w:
		_prev[n] = "" if kind == "rover" else _prev[n]
	_all_up()
	for n in _seat:
		rv().crew[n]["node"].global_position = _g_in(_seat[n]["at"])
	play.body.camp = {"x": fire.x, "z": fire.y, "t": hours(), "s": -1.0 if flip else 1.0}
	_solid_tick(true)
	_draw()
