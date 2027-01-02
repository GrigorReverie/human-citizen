extends Node3D
## Halden's people (V3 phase 2 round 2). They wear the captain's 8-direction body (same sheets, same live light and
## shadows) recoloured per person by body class (skin, hair, jacket, trousers, harness), so a town of people costs no
## new pictures and one draw each. Roles:
##   walker  - door to the road, along the road, up to another door; waits a while at each (never through walls:
##             buildings north of the road open south onto it, so every leg is a straight N-S or E-W line)
##   loiter  - stands at a spot (cantina step, store front, under a road lamp), shifting and turning now and then
##   kneel   - a mechanic down on one knee at a machine
## Clothes (12-29): each person has a home (HOME = this planet) and wears that home's own clothing, FolkLooks; the
## recoloured body below is what they wear until the clothing pack has arrived, or with link folkwear=0.
## Everyone turns to look at the captain when he comes close, and walkers pause as he passes.
## Only made while the captain is within WAKE_R of the town; beyond it they sleep (hidden, no processing).

const WAKE_R := 190.0
const CENTER := Vector2(108, -28)
const LOOK_R := 7.0
const HOLD_R := 5.0               # a walker he comes this close to waits for him (slice polish 12-21)
const WALK := 1.25
const HOME := "tessaly"
## who wears what, by name (V3People gives the names, in the order they are cast here): neighbours never match
const WEAR := {
	"nadia": "a4", "halvar": "b1", "senna": "c2", "juno": "c3", "rhea": "c4", "wenna": "b4", "petr": "c1", "ama": "a2",
	"lio": "a3", "doran": "a1", "teodor": "d1", "saba": "d2",
	"marlo": "a3", "bex": "d2", "oren": "c1", "cass": "c4", "ivo": "d1", "tamsin": "a2", "gus": "b1", "yara": "a4",
	"kofi": "a1", "ansel": "c1", "miri": "c2", "toby": "b1", "niko": "a1", "lena": "b4",
	"brann": "b1", "vella": "d2", "dax": "d1", "runa": "a4", "emil": "c1", "suri": "a2", "jory": "a3",
}

## [skin, hair, jacket, trousers, harness] as painted (display space, about as bright as the captain's own
## clothes); alpha = how much replaces his.
const LOOKS := [
	[Color(0.55, 0.40, 0.31, 1), Color(0.12, 0.09, 0.07, 1), Color(0.40, 0.42, 0.30, 1), Color(0.42, 0.36, 0.27, 1), Color(0.40, 0.42, 0.30, 1)],
	[Color(0.72, 0.55, 0.44, 1), Color(0.36, 0.24, 0.14, 1), Color(0.45, 0.44, 0.42, 1), Color(0.20, 0.21, 0.24, 1), Color(0.45, 0.44, 0.42, 1)],
	[Color(0.36, 0.24, 0.17, 1), Color(0.07, 0.06, 0.06, 1), Color(0.58, 0.30, 0.16, 1), Color(0.33, 0.30, 0.28, 1), Color(0, 0, 0, 0)],
	[Color(0.80, 0.63, 0.52, 1), Color(0.62, 0.50, 0.32, 1), Color(0.22, 0.28, 0.40, 1), Color(0.45, 0.38, 0.27, 1), Color(0.22, 0.28, 0.40, 1)],
	[Color(0.46, 0.32, 0.23, 1), Color(0.13, 0.10, 0.08, 1), Color(0.66, 0.58, 0.42, 1), Color(0.28, 0.25, 0.21, 1), Color(0, 0, 0, 0)],
	[Color(0.66, 0.48, 0.37, 1), Color(0.55, 0.53, 0.50, 1), Color(0.50, 0.18, 0.15, 1), Color(0.24, 0.24, 0.26, 1), Color(0.50, 0.18, 0.15, 1)],
	[Color(0.50, 0.35, 0.26, 1), Color(0.30, 0.19, 0.11, 1), Color(0.30, 0.31, 0.30, 1), Color(0.50, 0.42, 0.30, 1), Color(0, 0, 0, 0)],
	[Color(0.78, 0.60, 0.50, 1), Color(0.66, 0.64, 0.60, 1), Color(0.55, 0.42, 0.28, 1), Color(0.22, 0.22, 0.20, 1), Color(0.55, 0.42, 0.28, 1)],
	[Color(0.40, 0.27, 0.19, 1), Color(0.08, 0.07, 0.06, 1), Color(0.72, 0.68, 0.58, 1), Color(0.30, 0.32, 0.36, 1), Color(0.72, 0.68, 0.58, 1)],
	[Color(0.60, 0.44, 0.34, 1), Color(0.45, 0.22, 0.10, 1), Color(0.25, 0.38, 0.36, 1), Color(0.40, 0.36, 0.30, 1), Color(0, 0, 0, 0)],
]

var main: Node3D
var folk: Array = []        # {node, cs, p: Vector2, role, legs: Array[Vector2], wait, face: Vector2, spot, look_t}
var awake := false
var _rng := RandomNumberGenerator.new()
var _rng_wear := RandomNumberGenerator.new()      # its own dice, so the clothes never change where anyone walks
var _worn := {}
var groups := {}                    # people of generated places (PlaceFolk) while he is near: id -> {c, awake, left: [who is still to come]}
var _out_n := 0
var _in_n := {}
var _spare_n := 0
var _spots: Array[Vector2] = []     # walkable stops: door steps north of the road + road points


func setup(m: Node3D) -> void:
	main = m
	_rng.seed = 2207
	_rng_wear.seed = 1229
	var road_z: float = ValleyMap.ROAD_Z
	for d in main.scatter.doors:
		if d.z < road_z and _clear_south(d, road_z):   # north of the road, nothing in the way down to it
			_spots.append(Vector2(d.x, d.z))
	for x in [48.0, 70.0, 92.0, 118.0, 134.0, 160.0]:
		_spots.append(Vector2(x, road_z + _rng.randf_range(-1.6, 1.6)))
	var cantina := Vector2(140, -31.0)
	# [role, x, z, face x, face z, look]
	var cast := [
		["loiter", cantina.x - 3.0, cantina.y + 1.6, 1, 0, 0],
		["loiter", cantina.x - 1.6, cantina.y + 1.9, -1, -0.2, 1],
		["loiter", 74.0, -27.2, 0.3, 1, 2],              # office step, watching the pad road
		["kneel", 123.0, -7.6, 0, 1, 3],                 # mechanic at the power unit
		["loiter", 62.0, road_z - 2.4, 0.6, 1, 4],       # under a road lamp
		["walker", 0, 0, 0, 1, 5],
		["walker", 0, 0, 0, 1, 6],
		["walker", 0, 0, 0, 1, 7],
		["walker", 0, 0, 0, 1, 8],
		["loiter", 111.5, -33.0, -1, 0.4, 9],           # in the open shed, at the bench
		["loiter", 102.6, -21.6, -0.4, 1, 3],            # round 5: the traders at their stalls (beside the counter, in view)
		["loiter", 108.6, -21.6, -0.5, 1, 7],
	]
	# the V1 FEEL switch's livelier market (Grigor 12-22): shoppers at the stalls, people crossing the street; only
	# (the switch is gone, Grigor 12-22 22:56Z "not really doing it for me"): shown only with link busy=1
	_busy = str(main.get("opts").get("busy", "0")) == "1"
	for c in cast:
		var p := Vector2(c[1], c[2])
		if c[0] == "walker":
			p = _spots[_rng.randi() % _spots.size()]
		_add(c[0], p, Vector2(c[3], c[4]).normalized(), LOOKS[c[5]])
		if c.size() > 6:
			folk[-1]["extra"] = true
	if _busy:
		_make_extras()
	# round 4: people inside the walk-in buildings (seen only when the captain walks in): the barkeep and drinkers
	# in the cantina, the clerk at the office counter, someone at the hab's mess table, a settler at home
	var li := 0
	for bi in main.scatter.inside.size():
		var b: Dictionary = main.scatter.inside[bi]
		if String(b["id"]).contains("/"):
			continue                       # a room in another place (WideLand), not Halden's
		var at: Vector3 = b["p"]
		for sp in b["spec"].get("spots", []):
			if b["id"] == "town_store" or (b["id"] == "town_cabin" and sp[0] != "table"):
				continue
			var a := deg_to_rad(float(sp[3]))
			var face := Vector2(cos(a), -sin(a))          # local y north = world -z
			_add("inside", Vector2(at.x + float(sp[1]), at.z - float(sp[2])), face, LOOKS[(li * 3 + 1) % LOOKS.size()], b["id"])
			folk[-1]["bld"] = bi
			li += 1


var _busy := false
var _extras_made := false
# made only the first time the switch goes on (no sprites or memory for them otherwise)
const EXTRA_CAST := [
			["loiter", 101.2, -19.4, 0.2, -1, 2, 1], ["loiter", 103.4, -19.2, -0.3, -1, 5, 1], ["loiter", 107.4, -19.5, 0.1, -1, 8, 1],
			["loiter", 109.6, -19.0, -0.6, -1, 4, 1], ["loiter", 112.2, -21.0, -1, 0.1, 6, 1], ["loiter", 98.0, -20.0, 1, 0.3, 9, 1],
			["walker", 0, 0, 0, 1, 1, 1], ["walker", 0, 0, 0, 1, 2, 1], ["walker", 0, 0, 0, 1, 4, 1], ["walker", 0, 0, 0, 1, 9, 1],
]


func show_extras(on: bool) -> void:
	if on and not _extras_made:
		_make_extras()
	for f in folk:
		if f.has("extra"):
			f["node"].visible = on and awake


func _make_extras() -> void:
	_extras_made = true
	for c in EXTRA_CAST:
		var p := Vector2(c[1], c[2])
		if c[0] == "walker":
			p = _spots[_rng.randi() % _spots.size()]
		_add(c[0], p, Vector2(c[3], c[4]).normalized(), LOOKS[c[5]])
		folk[-1]["extra"] = true


## the name V3People will give whoever is made next ("" = nobody in particular)
func _name_of(role: String, bld: String) -> String:
	if role != "inside":
		_out_n += 1
		return V3People.OUTDOOR[_out_n - 1][0] if _out_n <= V3People.OUTDOOR.size() else ""
	var k := int(_in_n.get(bld, 0))
	_in_n[bld] = k + 1
	var here: Array = V3People.INDOOR.get(bld, [])
	if k < here.size():
		return here[k][0]
	_spare_n += 1
	return V3People.SPARE[(_spare_n - 1) % V3People.SPARE.size()][0]


## put someone in the clothes that go with a name (people a story adds later: V3Ideas' Toby)
func wear(f: Dictionary, who: String) -> void:
	if WEAR.has(who) and str(main.get("opts").get("folkwear", "1")) != "0":
		f["cs"].set_meta("folk", FolkLooks.id(HOME, WEAR[who]))


func _add(role: String, p: Vector2, face: Vector2, look: Array, bld := "") -> void:
	var n := Node3D.new()
	n.name = "Folk%d" % folk.size()
	add_child(n)
	var cs := CaptainSprite.new()
	cs.ghost_on = false
	cs.camera = main.rig.camera
	n.add_child(cs)
	var mat: ShaderMaterial = cs._mat
	var names := ["look_skin", "look_hair", "look_jacket", "look_pants", "look_harness"]
	for i in 5:
		var c: Color = look[i]
		# a touch of per-person variety so two people in the same colours never read as twins
		var v := _rng.randf_range(0.9, 1.1)
		mat.set_shader_parameter(names[i], Vector4(c.r * v, c.g * v, c.b * v, c.a))
	if str(main.get("opts").get("folkwear", "1")) != "0":
		var who := _name_of(role, bld)
		var w: String = FolkLooks.id(HOME, WEAR[who]) if WEAR.has(who) else FolkLooks.pick(HOME, _rng_wear, _worn)
		_worn[w] = int(_worn.get(w, 0)) + 1
		cs.set_meta("folk", w)
	_stand_up(n, cs, role, p, face)


func _stand_up(n: Node3D, cs: CaptainSprite, role: String, p: Vector2, face: Vector2) -> void:
	cs.thin = CaptainSprite.lean
	cs.facing = face
	n.position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)
	folk.append({"node": n, "cs": cs, "p": p, "role": role, "legs": [], "wait": _rng.randf_range(0.5, 6.0),
		"face": face, "home_face": face, "look_t": 0.0, "shift": _rng.randf_range(4.0, 12.0)})
	n.visible = false


# ------------------------------------------------------------------ generated places: their people come as he nears, one a
# frame, and go again once he is well away; what they think of him stays with V3People
## anybody about, here or there
func any_awake() -> bool:
	return awake or groups.values().any(func(g): return g["awake"])


func _near_places(focus: Vector2) -> void:
	for id in groups.keys():
		var g: Dictionary = groups[id]
		var d: float = (g["c"] as Vector2).distance_to(focus)
		if g.has("own"):                                        # (V3Encounters lets them go)
			g["awake"] = d < WAKE_R
		elif d > WAKE_R * 2.0 or not main.land._up.has(id):
			leave(id)
		elif (d < WAKE_R) != g["awake"]:
			g["awake"] = d < WAKE_R
			for f in folk:
				if f.get("at", "") == id:
					f["node"].visible = g["awake"] and f.get("sh", "") != "in"
	if main.get("land") == null or str(main.get("opts").get("placefolk", "1")) == "0" or main.play == null or main.play.get("people") == null or not main.play.people._bound:
		return
	for id in main.land._up:
		if groups.has(id) or not main.land.BUILD[id].has("gen"):
			continue
		var c: Vector2 = WideMap.PLACES[id]["at"]
		if c.distance_to(focus) < WAKE_R:
			groups[id] = {"c": c, "awake": true, "left": PlaceFolk.world().get(id, []).duplicate()}
	for id in groups:
		var left: Array = groups[id]["left"]
		if not left.is_empty():
			arrive(left.pop_front())
			return


func arrive(e: Dictionary) -> void:
	var sp := PlaceFolk.spots(e, main)
	var k: int = int(main.hour * 1.7 + float(e["face"])) % sp.size()        # not always the same corner
	var f := _person(e, sp[k][0], sp[k][1], "rounds")
	var n: Node3D = f["node"]
	f["at"] = e["place"]
	f["rounds"] = sp
	f["to"] = k
	f["wait"] = _rng_wear.randf_range(6.0, 40.0)
	f["up"] = e["kit"].get("night", "") == "up"
	n.visible = groups.get(e["place"], {"awake": true})["awake"]
	if _abed(f):                             # he comes by night: they went in long ago
		f["sh"] = "in"
		f["sh_back"] = f["p"]
		f["sh_t"] = 0.0
		f["sh_v"] = 0.0
		f["sh_door"] = _door_by(f)
		n.visible = false
	main.play.people.settle(e, f)


func _person(e: Dictionary, p: Vector2, face: Vector2, role: String) -> Dictionary:
	var n := Node3D.new()
	n.name = "Folk_" + String(e["id"])
	add_child(n)
	var cs := CaptainSprite.new()
	cs.ghost_on = false
	cs.camera = main.rig.camera
	n.add_child(cs)
	var look: Array = LOOKS[int(e["face"]) % LOOKS.size()]
	var names := ["look_skin", "look_hair", "look_jacket", "look_pants", "look_harness"]
	for i in 5:
		(cs._mat as ShaderMaterial).set_shader_parameter(names[i], Vector4(look[i].r, look[i].g, look[i].b, look[i].a))
	if str(main.get("opts").get("folkwear", "1")) != "0":
		cs.set_meta("folk", FolkLooks.id(e["home"], e["wear"]))
	_stand_up(n, cs, role, p, face)
	return folk[-1]


## somebody out on the road or in the open (V3Encounters): they stand where they are put, looking `face`; in a storm or a
## fight they go in at `door` (their cab)
func stranger(e: Dictionary, spot: Vector2, face: Vector2, door: Vector2) -> Dictionary:
	var id := "road:" + String(e["id"])
	leave(id)
	groups[id] = {"c": spot, "awake": true, "left": [], "own": true}
	var f := _person(e, spot, face, "loiter")
	f["at"] = id
	f["up"] = true
	f["door"] = door
	f["node"].visible = true
	main.play.people.settle(e, f)
	return f


func gone(who: String) -> void:
	if groups.has("road:" + who):
		leave("road:" + who)


func leave(id: String) -> void:
	for i in range(folk.size() - 1, -1, -1):
		if folk[i].get("at", "") == id:
			main.play.people.unsettle(folk[i]["who"])
			main.walker().forget("folk_" + str(folk[i]["node"].get_instance_id()))
			folk[i]["node"].queue_free()
			folk.remove_at(i)
	groups.erase(id)


## bedtime (V3People's hours) for whoever lives in a generated place: they walk home to the nearest door
func _abed(f: Dictionary) -> bool:
	return f.has("at") and not f["up"] and (main.hour >= V3People.NIGHT_FROM or main.hour < V3People.NIGHT_TO)


func _door_by(f: Dictionary) -> Vector2:
	if f.has("door"):
		return f["door"]
	var all: Array = main.scatter.doors if not f.has("at") else main.land._facts[f["at"]]["doors"]
	var best := Vector2.INF
	for d in all:
		if Vector2(d.x, d.z).distance_to(f["p"]) < best.distance_to(f["p"]):
			best = Vector2(d.x, d.z)
	return best if best != Vector2.INF else f["p"]


## from one of their items to the next, a good while at each
func _rounds(f: Dictionary, delta: float, near: bool) -> float:
	var sp: Array = f["rounds"]
	if near and main.captain.visible:
		f["wait"] = maxf(float(f["wait"]), 3.0)
		return 0.0
	if f["wait"] > 0.0 or sp.size() < 2:
		f["wait"] -= delta
		if f["wait"] <= 0.0:
			f["to"] = (int(f["to"]) + 1 + _rng_wear.randi() % maxi(1, sp.size() - 1)) % sp.size()
			f["way_t"] = 0.0
		f["shift"] -= delta
		if f["shift"] <= 0.0:
			f["shift"] = _rng_wear.randf_range(5.0, 14.0)
			f["face"] = f["home_face"].rotated(_rng_wear.randf_range(-0.6, 0.6))
		return 0.0
	f["sh_v"] = 0.0
	f["way_t"] = float(f.get("way_t", 0.0)) + delta
	if _go(f, sp[int(f["to"])][0], WALK, delta) or float(f["way_t"]) > 90.0:
		f["wait"] = _rng_wear.randf_range(18.0, 55.0)
		f["home_face"] = sp[int(f["to"])][1]
		f["face"] = f["home_face"]
		return 0.0
	return float(f["sh_v"])


func _process(dt: float) -> void:
	if main == null or not main.captain:
		return
	var cp := Vector2(main.captain.global_position.x, main.captain.global_position.z)
	var focus := cp
	if not main.captain.visible:
		# 12-24 speed in flight: the rig node itself stays put, so the town stayed awake (its folk walking unseen)
		# however far he flew; what the camera follows is rig.target (the ship in flight, the rover when driving)
		var tg: Node3D = main.rig.target if main.rig.target != null else main.rig
		focus = Vector2(tg.global_position.x, tg.global_position.z)
	var want := focus.distance_to(CENTER) < WAKE_R
	if want != awake:
		awake = want
		for f in folk:
			if not f.has("at"):
				f["node"].visible = awake and not f.has("bld")
	if main.get("land") != null:
		_near_places(focus)
	if not any_awake():
		return
	_listen(dt)
	var wi: Node = main.get("walk_in")
	for f in folk:
		if f.has("bld"):
			f["node"].visible = wi != null and wi.is_inside(int(f["bld"]))
	var cap_on: bool = main.captain.visible
	var extras: bool = _busy
	for f in folk:
		if not (groups[f["at"]]["awake"] if f.has("at") else awake):
			continue
		if f.has("extra"):
			f["node"].visible = extras
			f["cs"].process_mode = Node.PROCESS_MODE_INHERIT if extras else Node.PROCESS_MODE_DISABLED
			if not extras:
				continue
		var cs: CaptainSprite = f["cs"]
		var delta := dt
		if cs.thin and not cs.in_picture():
			# out of the picture, or behind a wall (30 of the 33 most of the time): five looks a second are enough (12-30)
			f["lag"] = float(f.get("lag", _rng_wear.randf() * 0.2)) + dt
			if float(f["lag"]) < 0.2:
				continue
			delta = f["lag"]
			f["lag"] = 0.0
		var p: Vector2 = f["p"]
		var near := cap_on and p.distance_to(cp) < LOOK_R
		var speed := 0.0
		var hiding: bool = not f.has("bld") and _shelter(f, delta)
		if hiding:
			speed = float(f["sh_v"])
		if f.has("call") and not hiding:          # somebody is at their truck (V3Rides)
			f["sh_v"] = 0.0
			f["call_at"] = _go(f, f["call"], float(f.get("call_v", WALK)), delta)
			speed = float(f["sh_v"]) if not f["call_at"] else 0.0
		match "storm" if hiding else "called" if f.has("call") else String(f["role"]):
			"walker":
				speed = _walk(f, delta, near)
			"rounds":
				speed = _rounds(f, delta, near)
			"cab":                               # back in at the wheel
				f["wait"] -= delta
				f["sh_v"] = 0.0
				if f["wait"] < 0.0 and (_go(f, f["door"], WALK, delta) or f["wait"] < -7.0):
					f["role"] = "in"
					f["node"].visible = false
				speed = float(f["sh_v"])
			"loiter", "kneel", "inside", "sit":
				f["shift"] -= delta
				if f["shift"] <= 0.0:
					f["shift"] = _rng.randf_range(5.0, 14.0)
					f["face"] = f["home_face"].rotated(_rng.randf_range(-0.9, 0.9))
		var face: Vector2 = f["face"]
		if near and speed < 0.1 and not hiding and not (f.has("door") and f["role"] == "kneel"):
			face = (cp - f["p"]).normalized()
		cs.facing = cs.facing.slerp(face, clampf(delta * 6.0, 0.0, 1.0)) if cs.facing.length() > 0.5 else face
		_blown(f)
		var stance := 1 if f["role"] in ["kneel", "sit"] and not hiding and not f.has("call") or float(f.get("duck", 0.0)) > 0.0 else 0
		cs.drive(delta, speed, stance)
		var q: Vector2 = f["p"]
		f["node"].position = Vector3(q.x, main.ground.height_at(q.x, q.y), q.y)
		if speed > 0.1 and main.get("trail") != null:           # townsfolk leave prints too (walkers wear paths)
			main.trail.feet("folk_" + str(f["node"].get_instance_id()), f["node"].position, f["node"].position.y, f["node"].visible)


# ------------------------------------------------------------------ the sandstorm (12-28): everyone out of doors hurries to
# the nearest door and goes in before the wall arrives; when it has thinned out they come back one by one and walk back
# to where they were
const HURRY := 2.3


## caught out in it, they lean into the wind and shield their faces just as he does (Grigor 12-29: "whatever happens to my
## character should be able to happen to other NPCs as well")
func _blown(f: Dictionary) -> void:
	var stm = main.get("storm")
	if stm == null or not stm.has_method("dust_at") or stm.has_method("brace"):      # brace(): the weather's own rule for everybody
		return
	var cs: CaptainSprite = f["cs"]
	var at: Vector3 = f["node"].position
	var d: float = 0.0 if f.has("bld") or not stm.on else stm.dust_at(at.x, at.z)
	if d > 0.45 and cs.weather == &"" and stm.lee_at(at) < 0.6:
		cs.weather = &"dust"
	elif cs.weather == &"dust" and d < 0.4:
		cs.weather = &""


func _shelter(f: Dictionary, delta: float) -> bool:
	var stm = main.get("storm")
	if stm == null:
		return false
	var p: Vector2 = f["p"]
	var duck: bool = _shots_near(f, p, delta)
	var want: bool = stm.indoors_now(p.y) or duck or _abed(f)
	if not f.has("sh"):
		if not want:
			return false
		f["sh"] = "go"
		f["sh_back"] = p
		f["sh_t"] = _rng.randf_range(0.0, 0.8 if duck else 3.5)       # they don't all start at once
		f["sh_door"] = _door_by(f)
	f["sh_v"] = 0.0
	f["sh_t"] = float(f["sh_t"]) - delta
	match f["sh"]:
		"go":
			if not want:
				f["sh"] = "back"
			elif float(f["sh_t"]) <= 0.0:
				if _go(f, f["sh_door"], _duck_pace(f) if duck else WALK if _abed(f) else 1.5 if f["cs"].weather == &"dust" else HURRY, delta) or float(f["sh_t"]) < -40.0:
					f["sh"] = "in"
					f["node"].visible = false
		"in":
			f["node"].visible = false
			if not want:
				f["sh"] = "out"
				f["sh_t"] = _rng.randf_range(1.0, 14.0)
		"out":
			if want:
				f["sh"] = "in"
			elif float(f["sh_t"]) <= 0.0:
				f["node"].visible = true
				f["sh"] = "back"
				f["sh_t"] = 0.0
		"back":
			if want:
				f["sh"] = "go"
				f["sh_t"] = 0.0
			elif _go(f, f["sh_back"], WALK, delta) or float(f["sh_t"]) < -60.0:
				f.erase("sh")
				f["legs"] = []
				f["wait"] = _rng.randf_range(1.0, 5.0)
				f["face"] = f["home_face"]
				return false
	return true


## shots close by: they duck where they are and make for the nearest door bent low, up and running if it is a long way
## and down again as they get there, the same three paces as everybody who crouches (Grigor 12-30, MoveBook.LOW_UP)
const SHOT_R := 60.0
const DUCK_S := 14.0
var _heard: Array = []              ## [from, to, s left]: rounds of the last moment (a round flies for less time than some of them take to look)
func _listen(dt: float) -> void:
	for i in range(_heard.size() - 1, -1, -1):
		_heard[i][2] -= dt
		if _heard[i][2] <= 0.0:
			_heard.remove_at(i)
	var cb = main.play.get("combat") if main.play != null else null
	if cb == null or cb.shots.is_empty() or _heard.size() > 3:
		return
	var s: Dictionary = cb.shots[-1]
	_heard.append([Vector2(s["a"].x, s["a"].z), Vector2(s["b"].x, s["b"].z), 0.4])


func _shots_near(f: Dictionary, p: Vector2, delta: float) -> bool:
	var left := maxf(0.0, float(f.get("duck", 0.0)) - delta)
	for s in _heard:
		if (s[0] as Vector2).distance_to(p) < SHOT_R or (s[1] as Vector2).distance_to(p) < SHOT_R:
			left = DUCK_S + p.x - floorf(p.x)           # (they don't all look up again at once)
			CaptainSprite.low_near = true
			break
	f["duck"] = left
	return left > 0.0


func _duck_pace(f: Dictionary) -> float:
	var d: float = (f["sh_door"] as Vector2).distance_to(f["p"])
	return 3.6 if d > 9.0 else 2.2 if d > 1.5 else 1.0


## walk straight at a point, round what is in the way; true once there
func _go(f: Dictionary, goal: Vector2, v: float, delta: float) -> bool:
	var p: Vector2 = f["p"]
	if main.play != null and main.play.on("surface"):
		v = main.play.surface.slowed(Vector3(p.x, 0, p.y), v)           # the wind, mud and water slow them as they slow him
	var to := goal - p
	if to.length() <= maxf(v * delta, 0.25):
		return true
	var dir := to.normalized()
	if main.has_method("walker") and to.length() > 1.5:
		var y0: float = main.ground.height_at(p.x, p.y)
		var aim: Vector3 = main.walker().steer("folk_" + str(f["node"].get_instance_id()), Vector3(p.x, y0, p.y), Vector3(goal.x, y0, goal.y), delta)
		var ad := Vector2(aim.x - p.x, aim.z - p.y)
		if ad.length() < 0.05 or main.walker().thinking("folk_" + str(f["node"].get_instance_id()), p):
			return false                       # still thinking which way round
		dir = ad.normalized()
	if to.length() > 1.5 and main.has_method("walker"):
		dir = main.walker().side_step(p, dir, v * delta)
		if dir == Vector2.ZERO:
			return false                     # hemmed in for the moment
	f["p"] = p + dir * v * delta
	f["face"] = dir
	f["sh_v"] = v
	return false


func _walk(f: Dictionary, delta: float, near: bool) -> float:
	if f["wait"] > 0.0:
		f["wait"] -= delta
		return 0.0
	var legs: Array = f["legs"]
	if legs.is_empty():
		_plan(f)
		legs = f["legs"]
		if legs.is_empty():
			f["wait"] = 2.0
			return 0.0
	# slice polish 12-21 (gameplay): someone he walks right up to waits for him (so a tap can reach them on the phone),
	# and stays a moment after he steps back
	if near and main.captain.visible and (f["p"] as Vector2).distance_to(Vector2(main.captain.global_position.x, main.captain.global_position.z)) < HOLD_R:
		f["wait"] = 3.0
		return 0.0
	if near and f.get("paused", 0.0) <= 0.0 and _rng.randf() < 0.5:
		f["paused"] = 1.0
		f["wait"] = _rng.randf_range(1.2, 2.4)     # stop and look at the stranger
		return 0.0
	if not near:
		f["paused"] = 0.0
	var p: Vector2 = f["p"]
	var goal: Vector2 = legs[0]
	var to := goal - p
	var wk: float = WALK * (main.play.surface.pace(Vector3(p.x, 0, p.y)) if main.play != null and main.play.on("surface") else 1.0)      # mud, water
	var step := wk * delta
	if to.length() <= step:
		f["p"] = goal
		legs.pop_front()
		if legs.is_empty():
			f["wait"] = _rng.randf_range(3.0, 11.0)
			f["face"] = Vector2(0, 1).rotated(_rng.randf_range(-1.2, 1.2))
		return wk
	# the shared way-finder (pixel/play/v3_walk.gd, Grigor 12-25 20:18Z "path finding for npc"): round stalls, crates,
	# rocks and walls, planned ahead
	var dir := to.normalized()
	if main.has_method("walker") and to.length() > 1.5:
		var y0: float = main.ground.height_at(p.x, p.y)
		var aim: Vector3 = main.walker().steer("folk_" + str(f["node"].get_instance_id()), Vector3(p.x, y0, p.y), Vector3(goal.x, y0, goal.y), delta)
		var ad := Vector2(aim.x - p.x, aim.z - p.y)
		if ad.length() < 0.05 or main.walker().thinking("folk_" + str(f["node"].get_instance_id()), p):
			return 0.0                       # still thinking which way round
		dir = ad.normalized()
	# never through a wall, a stall or the rover (the last metre is theirs: a doorstep stands in its wall)
	if to.length() > 1.5 and main.has_method("walker"):
		dir = main.walker().side_step(p, dir, step)
		if dir == Vector2.ZERO:
			f["pinned"] = float(f.get("pinned", 0.0)) + delta
			if float(f["pinned"]) > 6.0:
				f["pinned"] = 0.0
				f["legs"] = []               # think of somewhere else to go
			return 0.0
	f["p"] = p + dir * step
	f["face"] = dir
	return wk


## walkers go straight south from a door to the road: skip doors with a building in the way (the greenhouse
## behind the office)
func _clear_south(d: Vector3, road_z: float) -> bool:
	var z := d.z + 0.3
	while z < road_z:
		for r in main.scatter.solids:
			if (r as Rect2).has_point(Vector2(d.x, z)):
				return false
		z += 0.5
	return true


## door (or road point) -> straight onto the road -> along it -> straight up to the next stop
func _plan(f: Dictionary) -> void:
	var p: Vector2 = f["p"]
	var goal: Vector2 = _spots[_rng.randi() % _spots.size()]
	for i in 4:
		if goal.distance_to(p) > 8.0:
			break
		goal = _spots[_rng.randi() % _spots.size()]
	var rz: float = ValleyMap.ROAD_Z + _rng.randf_range(-1.2, 1.2)
	f["legs"] = [Vector2(p.x, rz), Vector2(goal.x, rz), goal]
