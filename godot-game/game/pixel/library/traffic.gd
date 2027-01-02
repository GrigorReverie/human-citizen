class_name Traffic
extends Node
## Who drives the roads of the wide land: each truck and pickup goes round its own circuit of places (FollowRoad) whether
## anyone sees it or not, and is only made, drawn and heard while he is near. They keep right, halt in every town, slow for
## people, wait for whoever steps in the way and go round what stays there. Pickups are quicker and pass a slow truck when the
## other lane is empty. Who sits in them, and what happens when one breaks down: V3Encounters.

## key, kind (Truck.KINDS), the places it calls at, where on its round it starts (0..1)
const ROUNDS := [
	["logger", "logger", ["w_dunecamp", "w_mill"], 0.05],
	["trader", "trader", ["w_saltworks", "w_dunecamp", "w_mill", "w_shoulder"], 0.30],
	["tanker", "tanker", ["w_saltworks", "w_dunecamp"], 0.62],
	["crane", "crane", ["w_steps", "w_saltworks", "w_dunecamp"], 0.55],
	["trader2", "trader", ["halden", "w_dunecamp"], 0.02],
	["logger2", "logger", ["w_mill", "w_dunecamp", "halden"], 0.42],
	["tanker2", "tanker", ["halden", "w_saltworks"], 0.86],
	["crane2", "crane", ["w_mill", "w_shoulder"], 0.20],
	["trader3", "trader", ["w_steps", "w_saltworks"], 0.10],
	["p_crates", "p_crates", ["halden", "w_dunecamp"], 0.30],
	["p_drums", "p_drums", ["w_saltworks", "halden"], 0.40],
	["p_wool", "p_wool", ["w_shoulder", "w_mill", "w_dunecamp", "halden"], 0.90],
	["p_tools", "p_tools", ["halden", "w_dunecamp", "w_mill"], 0.66],
	["p_crates2", "p_crates", ["w_steps", "w_saltworks"], 0.70],
	["p_drums2", "p_drums", ["w_dunecamp", "halden"], 0.95],
	["p_wool2", "p_wool", ["w_mill", "w_shoulder"], 0.75],
	["p_tools2", "p_tools", ["w_dunecamp", "w_saltworks"], 0.25],
]
## Halden was drawn by hand: in by the east gate, down the street, round the town's sign, and a halt on the way out, well off the street
const HALDEN := {"e": Vector2(178, -15.7), "w": Vector2(56, -15.5), "gate": Vector2(186, -16.0), "halt": Vector2(138, -14), "kerb": 3.0, "at": Vector2(0, 0), "road": -15.5}

var main
var roads: Roads
var rounds: Array = []                # {id, kind, way: FollowRoad, truck: Truck or null, honk, broken}
var _halden := {}


func setup(m, r: Roads) -> void:
	main = m
	name = "Traffic"
	roads = r
	_halden = HALDEN.duplicate()
	var t := PackedVector2Array([Vector2(53, -17)])
	for a in [70.0, 45.0, 20.0, 0.0]:                       # left off the street
		t.append(Vector2(52.7, -10.8) + Vector2(-cos(deg_to_rad(a)), -sin(deg_to_rad(a))) * 6.2)
	for a in range(0, 271, 20):                             # and right, all the way round the sign
		t.append(Vector2(40.2, -8.9) + Vector2(cos(deg_to_rad(a)), sin(deg_to_rad(a))) * 6.3)
	t.append_array([Vector2(41, -15.2), Vector2(47, -14.8)])
	_halden["turn"] = t
	for e in ROUNDS:
		var way := FollowRoad.circuit(roads, e[2], _street)
		way.s = way.length * float(e[3])
		if Truck.KINDS[e[1]]["frame"] == "pickup":
			way.cruise = 15.0
			way.pull = 2.4
			way.grip = 2.6
		if main.opts.has("truck_" + e[0]):                      # stills: link truck_logger=900 (m along its round) or =x,z
			var o := String(main.opts["truck_" + e[0]])
			way.s = way.nearest(Vector2(float(o.split(",")[0]), float(o.split(",")[1]))) if "," in o else float(o)
		rounds.append({"id": e[0], "kind": e[1], "way": way, "truck": null, "honk": 0.0, "broken": false})
		for i in range(0, way.line.size() - 1, 6):          # the loops past the towns belong to the road too: nothing grows there
			if roads.off(way.line[i], 0) > 5.0 and not _in_town(way.line[i]):
				roads.add(way.line[i], way.line[mini(i + 6, way.line.size() - 1)])


## the two ends of a place's street, where its roads begin
func _street(id: String) -> Dictionary:
	if id == "halden":
		return _halden
	var at: Vector2 = WideMap.PLACES[id]["at"]
	var made: Dictionary = main.land.made(id)
	var st: Vector2 = made["street"]
	return {"w": at + Vector2(st.x, made["road"]), "e": at + Vector2(st.y, made["road"])}


var _streets := {}                    # id -> the ground its street takes


func _in_town(p: Vector2) -> bool:
	if ValleyMap.OUTPOST.grow(24.0).has_point(p):
		return true
	if _streets.is_empty():
		for e in ROUNDS:
			for id in e[2]:
				if not _streets.has(id):
					var q := _street(id)
					_streets[id] = Rect2(q["w"] - Vector2(1, 6), Vector2(q["e"].x - q["w"].x + 2.0, 12))
	for id in _streets:
		if _streets[id].has_point(p):
			return true
	return false


## where the trucks roll through a generated place
func on_street(p: Vector2) -> bool:
	for id in WideLand.BUILD:
		if WideLand.BUILD[id].has("gen") and p.distance_to(WideMap.PLACES[id]["at"]) < 120.0:
			var q := _street(id)
			return p.x > q["w"].x - 1.0 and p.x < q["e"].x + 1.0 and absf(p.y - q["w"].y) < 3.7
	return false


# ------------------------------------------------------------------ somebody else on these roads (a squad mate with the rover)
var _way: RoadWay


## the stretch of road that helps on the way from a to b, [] = none does
func way(a: Vector2, b: Vector2, shun: Array = []) -> PackedVector2Array:
	if _way == null:
		var towns := []
		for e in ROUNDS:
			for id in e[2]:
				if not id in towns:
					towns.append(id)
		_way = RoadWay.new(roads, towns.map(func(id): return [_street(id)["w"], _street(id)["e"]]))
	return _way.find(a, b, shun)


## that stretch made ready to drive for something `half` long and wide: goes with drive_on()
func guest(line: PackedVector2Array, lane: float, half: Vector2, town_v: float) -> Dictionary:
	var f := FollowRoad.along(line, lane, [HALDEN["gate"]])
	var inside := false
	var rough := false
	for i in f.line.size():
		var at := i * f.length / (f.line.size() - 1)
		var town := _in_town(f.line[i])
		if town and not inside:
			f.slow.append([at - 25.0, at, town_v])
		if town:
			f.slow[-1][1] = at
		inside = town
		var back := not town and roads.off(f.line[i], 0) > 7.0          # a back road is rougher: slower there
		if back and not rough:
			f.slow.append([at, at, 11.0])
		if back:
			f.slow[-1][1] = at + 2.5
		rough = back
	return {"way": f, "half": half, "aims": [-2.4, -3.5, -4.5, -5.5]}


## what a guest does about the others just now: over to the right for who comes towards him, past who is slower. Gives
## [metres free before him, as fast as he dares]
func drive_on(r: Dictionary, over: float) -> Array:
	var way: FollowRoad = r["way"]
	var who := _who(r)
	var h := way.heading()
	var f := Vector2(cos(h), -sin(h))
	way.kerb = 0.0
	for o in rounds:
		if o["truck"] == null:
			continue
		var w: FollowRoad = o["way"]
		var v := w.place() - way.at()
		if v.length() < 150.0 and v.dot(f) > -8.0 and Vector2(cos(w.facing()), -sin(w.facing())).dot(f) < -0.3 and not o["broken"]:
			way.kerb = over
		# one that stands at its stop right before him drives on when it sees him wait
		elif w.waiting > 1.5 and way.held > 3.0 and v.dot(f) > 0.0 and v.length() < 30.0 and absf(angle_difference(w.facing(), h)) < 0.8:
			w.waiting = 1.5
	_steer(r, who)
	return [_room(r, who, way.off()), _care(r, who)]


## one of them is within r of there
func busy(p: Vector2, r: float) -> bool:
	return rounds.any(func(o): return o["truck"] != null and not o["broken"] and o["way"].waiting <= 0.0 and o["way"].place().distance_to(p) < r)


## nobody close behind a guest: he may back off a little
func back_free(r: Dictionary) -> bool:
	return _clear_behind(r, _who(r))


func round_of(id: String) -> Dictionary:
	for r in rounds:
		if r["id"] == id:
			return r
	return {}


func stream(focus: Vector2, reach: float, dt: float) -> void:
	for r in rounds:
		var way: FollowRoad = r["way"]
		var d := way.at().distance_to(focus)
		if r["truck"] == null and d < reach + 160.0:
			for n in 6:                                     # two that met while nobody looked don't come up inside each other
				if not rounds.any(func(o): return o != r and o["truck"] != null and o["way"].place().distance_to(way.place()) < 14.0):
					break
				way.s = fposmod(way.s - 16.0, way.length)
			show(r)
		elif r["truck"] != null and d > reach + 320.0:
			r["truck"].queue_free()
			r["truck"] = null
		if r["broken"]:
			_put(r, dt)
			continue
		if r["truck"] == null:
			way.aim = 0.0
			way.step(dt)
			continue
		# soft and slippery ground slows whoever drives on it, rain on an earth road as much as sand
		r["feel"] = r.get("feel", 0.0) - dt
		if r["feel"] <= 0.0:
			var p := way.place()
			r["feel"] = 0.7
			r["pace"] = GoingKind.pace(GoingKind.at(main, p.x, p.y))
		way.ground = move_toward(way.ground, r["pace"], dt * 0.4)
		var who := _who(r)
		_steer(r, who)
		if way.held > 7.0 and _clear_behind(r, who):
			way.back = 5.0
			if way.aim != 0.0 and _room(r, who, 0.0, -_half(r).x - 8.0) > 0.5:      # out to pass and nose to nose with somebody: it is he who goes back into his lane
				way.aim = 0.0
		# somebody asked the driver to stop (V3Rides): he draws to the side and stands
		if r.get("halt", false):
			way.aim = 1.2
		way.step(dt, _room(r, who, way.off()), 0.0 if r.get("halt", false) else _care(r, who))
		if r.get("halt", false) and way.speed < 0.15:
			r["broken"] = true
			way.aim = 0.0
		_put(r, dt)
		r["honk"] = maxf(0.0, r["honk"] - dt)
		if r["honk"] <= 0.0 and (way.held > 1.6 or (way.aim != 0.0 and _round_him(r))):
			r["honk"] = 14.0
			honk(r)
			if main.play != null and main.play.get("encounters") != null:
				main.play.encounters.held_up(r)


func _clear_behind(r: Dictionary, who: Array) -> bool:
	var way: FollowRoad = r["way"]
	var f := Vector2(cos(way.facing()), -sin(way.facing()))
	var half := _half(r)
	return not who.any(func(o):
		var v: Vector2 = o[0] - way.place()
		return v.dot(f) < 0.0 and v.dot(f) > -half.x - 9.0 and absf(v.dot(f.orthogonal())) < half.y + float(o[1]) + 0.4)


## it is him they have to go round
func _round_him(r: Dictionary) -> bool:
	var c: Vector3 = main.captain.global_position
	return main.captain.visible and r["way"].place().distance_to(Vector2(c.x, c.z)) < 13.0 and _in_way(r, [Vector2(c.x, c.z), 0.5, Vector2.ZERO], 0.0, 0.0) < 13.0


func show(r: Dictionary) -> void:
	var way: FollowRoad = r["way"]
	var t := Truck.new()
	t.setup(main, r["kind"], way.place(), way.facing(), 0 if r["id"] == r["kind"] else int(hash(r["id"]) % 9973) + 1)          # (the first of a kind is the plain one, every other its own)
	t.start()
	main.add_child(t)
	r["truck"] = t


func _put(r: Dictionary, dt: float) -> void:
	var way: FollowRoad = r["way"]
	if r["truck"] != null:
		r["truck"].drive(way.place(), way.facing(), 0.0 if r["broken"] else way.speed, 0.0 if r["broken"] else atan(way.bend() * 5.5 + way._side_v * 0.12), dt)


func honk(r: Dictionary) -> void:
	if r["truck"] == null or main.play == null or main.play.sound == null or main.play.sound.life == null:
		return
	if r["truck"].position.distance_to(main.captain.global_position) < 90.0:
		main.play.sound.life.one("rover_horn", r["truck"].position, 0.7)


# ------------------------------------------------------------------ what a driver sees
## round what stays in the lane, and past what is slower, when the other lane is empty far enough
func _steer(r: Dictionary, who: Array) -> void:
	var way: FollowRoad = r["way"]
	var half := _half(r)
	if way.aim != 0.0:                            # back in as soon as there is room beside and ahead
		var ahead := _room(r, who, 0.0, -half.x - 5.0)
		if ahead > 16.0 + way.speed:
			way.aim = 0.0
		return
	var free := _room(r, who, 0.0)
	if free > 30.0 + way.speed or absf(way.bend(20.0)) > 0.03:
		return
	var slow := INF                                # how fast the thing in the way goes along the road itself
	var h := way.heading()
	var f := Vector2(cos(h), -sin(h))
	for o in who:
		if _in_way(r, o, 0.0, 0.0) < free + 1.0:
			slow = minf(slow, maxf(0.0, (o[2] as Vector2).dot(f)))
	var quick := way.cruise > 12.0
	if slow > (way.cruise - 3.0 if quick else 0.3) or (slow <= 0.3 and way.held < 2.5 and free < 4.0 and way.speed < 0.5):
		return
	for a in r.get("aims", [-1.0, -1.7, -2.4, -3.0]):
		if _room(r, who, a, -half.x - 2.0, true) > (45.0 if slow < 0.5 else 110.0) and (not r.has("half") or _open_side(way, a, half.y)):
			way.aim = a
			return


## nothing built or grown stands beside the road there (the trucks' own rounds are known to be clear; whoever joins in has to look)
func _open_side(way: FollowRoad, off: float, half: float) -> bool:
	for m: float in [2.0, 5.0, 8.0, 11.0, 14.0, 18.0, 22.0]:
		var h := way.heading_at(way.s + m)
		for w: float in [off - half - 0.4, off, off + half + 0.4]:
			var p: Vector2 = way.at(way.s + m) + Vector2(sin(h), cos(h)) * w
			if main._solid_still(Vector3(p.x, main.ground.height_at(p.x, p.y) + 0.5, p.y)):
				return false
	return true


## metres before its nose until something stands in its way, at `off` metres from its lane
func room(r: Dictionary) -> float:
	return _room(r, _who(r), r["way"].off())


func _room(r: Dictionary, who: Array, off: float, from := 0.0, far := false) -> float:
	var best := 999.0
	for o in who:
		best = minf(best, _in_way(r, o, off, from, far))
	return maxf(best, 0.0)


func _in_way(r: Dictionary, o: Array, off: float, from: float, far := false) -> float:
	var way: FollowRoad = r["way"]
	var half := _half(r)
	var p := way.at()
	var v: Vector2 = o[0] - p
	if v.length_squared() > (160.0 * 160.0 if far else 60.0 * 60.0):
		return 999.0
	var h := way.heading()
	var f := Vector2(cos(h), -sin(h))
	var along := v.dot(f)
	if along < (from if from < 0.0 else half.x * 0.5):
		return 999.0
	# (measured from the road ahead, not from straight ahead: what stands beside a bend is not in the way)
	var s := along
	for n in 2:
		var h1 := _dir(way, s)
		s += (o[0] - way.at(way.s + s)).dot(h1)
	var d1 := _dir(way, s)
	var lat: float = (o[0] - way.at(way.s + s)).dot(Vector2(-d1.y, d1.x))
	if absf(lat - off) >= half.y + (0.6 if far else -0.1) + float(o[1]):
		return 999.0
	var gone := s - half.x - float(o[1])
	if far:                                       # somebody coming the other way eats the road up from his side too
		var to := -(o[2] as Vector2).dot(d1)
		if to > 1.0:
			gone *= 11.0 / (11.0 + to)
	return gone


func _dir(way: FollowRoad, ahead: float) -> Vector2:
	return (way.at(way.s + ahead + 2.0) - way.at(way.s + ahead - 2.0)).normalized()


func _half(r: Dictionary) -> Vector2:
	return r["half"] if r.has("half") else Truck.body_of(r["kind"])["half"]


## slowly past people on foot beside the road
func _care(r: Dictionary, who: Array) -> float:
	var way: FollowRoad = r["way"]
	for o in who:
		if float(o[1]) == 0.5 and _in_way(r, [o[0], 2.0, o[2]], way.off(), 0.0) < 10.0:
			return 3.4
	return 99.0


## everyone and everything that moves near it: [where, half its width, how it moves]
func _who(r: Dictionary) -> Array:
	var out := []
	var near: Vector2 = r["way"].at()
	var c: Vector3 = main.captain.global_position
	if main.captain.visible:
		out.append([Vector2(c.x, c.z), 0.5, Vector2.ZERO])
	if main.rover != null and is_instance_valid(main.rover) and not r.has("half"):
		var b := Basis(Vector3.UP, main.rover.heading)
		var rv: Vector3 = b * Vector3(float(main.rover.get("speed")) if main.rover.get("speed") != null else 0.0, 0, 0)
		for x in [-1.8, 0.0, 1.8]:
			var q: Vector3 = main.rover.position + b * Vector3(x, 0, 0)
			out.append([Vector2(q.x, q.z), 1.5, Vector2(rv.x, rv.z)])
	if main._parked:
		out.append([Vector2(main._ship_at.x, main._ship_at.z), maxf(main.sk.half.size.x, main.sk.half.size.y) * 0.5, Vector2.ZERO])
	for e in main.fleet.standing():
		out.append([Vector2(e[0].x, e[0].z), maxf(e[1].half.size.x, e[1].half.size.y) * 0.5, Vector2.ZERO])
	if main.play != null and main.play.crew != null:
		for n in main.play.crew.members():
			var nd: Node3D = main.play.crew.node_of(n)
			if nd != null and nd.visible:
				out.append([Vector2(nd.global_position.x, nd.global_position.z), 0.5, Vector2.ZERO])
	if main.folk != null:
		for q in main.folk.folk:
			if (q["p"] as Vector2).distance_squared_to(near) < 3600.0 and not q.has("bld"):
				out.append([q["p"], 0.5, Vector2.ZERO])
	if main.play != null and main.play.get("rides") != null:
		out.append_array(main.play.rides.in_road())
	for o in rounds:
		if o != r and o["truck"] != null:
			var w: FollowRoad = o["way"]
			var h := w.facing()
			var f := Vector2(cos(h), -sin(h))
			var hf := _half(o)
			for x in [-0.72, 0.0, 0.72]:
				out.append([w.place() + f * hf.x * x, hf.y - 0.35, Vector2.ZERO if o["broken"] or w.waiting > 0.0 else f * w.speed])
	return out


## what their headlights light, for the main list of glow lamps
func lamps(night: float) -> Array:
	var out := []
	for r in rounds:
		if r["truck"] != null and night > 0.1:
			var t: Truck = r["truck"]
			var p := t.position + Basis(Vector3.UP, t.heading) * Vector3(_half(r).x + 3.6, 0, 0)
			p.y = main.ground.height_at(p.x, p.z) + 1.1
			out.append([p, Color(1.0, 0.80, 0.55) * night, 12.0, -1.0])
	return out


## solid to walkers and to the rover
func blocks(p: Vector3) -> bool:
	for r in rounds:
		if r["truck"] != null and r["truck"].blocks(p):
			return true
	return false
