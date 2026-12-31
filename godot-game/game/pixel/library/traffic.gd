class_name Traffic
extends Node
## Who drives the roads of the wide land: each truck goes round its own circuit of places (FollowRoad) whether anyone sees it
## or not, and is only made, drawn and heard while he is near. They keep right, halt in every town and wait for whoever
## stands in the way.

## truck, the places it calls at, where on its round it starts (0..1)
const ROUNDS := [
	["logger", ["w_dunecamp", "w_mill"], 0.05],
	["trader", ["w_saltworks", "w_dunecamp", "w_mill", "w_shoulder"], 0.30],
	["tanker", ["w_saltworks", "w_dunecamp"], 0.62],
	["crane", ["w_steps", "w_saltworks", "w_dunecamp"], 0.55],
]
const NOSE := 4.4

var main
var roads: Roads
var rounds: Array = []                # {id, way: FollowRoad, truck: Truck or null, honk}


func setup(m, r: Roads) -> void:
	main = m
	name = "Traffic"
	roads = r
	for e in ROUNDS:
		var way := FollowRoad.circuit(roads, e[1], _street)
		way.s = way.length * float(e[2])
		if main.opts.has("truck_" + e[0]):                      # stills: link truck_logger=900 (m along its round)
			way.s = float(main.opts["truck_" + e[0]])
		rounds.append({"id": e[0], "way": way, "truck": null, "honk": 0.0})
		for i in range(0, way.line.size() - 1, 3):          # the loops past the towns belong to the road too: nothing grows there
			if roads.off(way.line[i]) > 5.0 and not _in_town(way.line[i]):
				roads.add(way.line[i], way.line[mini(i + 3, way.line.size() - 1)])


## the two ends of a place's street, where its roads begin
func _street(id: String) -> Dictionary:
	var at: Vector2 = WideMap.PLACES[id]["at"]
	var made: Dictionary = main.land.made(id)
	var st: Vector2 = made["street"]
	return {"w": at + Vector2(st.x, made["road"]), "e": at + Vector2(st.y, made["road"])}


func _in_town(p: Vector2) -> bool:
	for e in ROUNDS:
		for id in e[1]:
			var q := _street(id)
			if p.x > q["w"].x - 1.0 and p.x < q["e"].x + 1.0 and absf(p.y - q["w"].y) < 6.0:
				return true
	return false


func stream(focus: Vector2, reach: float, dt: float) -> void:
	for r in rounds:
		var way: FollowRoad = r["way"]
		var d := way.at().distance_to(focus)
		if r["truck"] == null and d < reach + 160.0:
			var t := Truck.new()
			t.setup(main, r["id"], way.at(), way.heading())
			t.start()
			main.add_child(t)
			r["truck"] = t
		elif r["truck"] != null and d > reach + 320.0:
			r["truck"].queue_free()
			r["truck"] = null
		way.step(dt, room(r) if r["truck"] != null else 999.0)
		if r["truck"] != null:
			r["truck"].drive(way.at(), way.heading(), way.speed, atan(way.bend() * 5.5), dt)
			r["honk"] = maxf(0.0, r["honk"] - dt)
			if way.held > 4.0 and r["honk"] <= 0.0:
				r["honk"] = 14.0
				if main.play != null and main.play.sound != null and main.play.sound.life != null and d < 90.0:
					main.play.sound.life.one("rover_horn", r["truck"].position, 0.7)


## metres before this truck's nose until something stands in its way
func room(r: Dictionary) -> float:
	var way: FollowRoad = r["way"]
	var p := way.at()
	var h := way.heading()
	var f := Vector2(cos(h), -sin(h))
	var best := 999.0
	for o in _who(r):
		var v: Vector2 = o[0] - p
		var along := v.dot(f)
		if along < NOSE * 0.5 or along > 45.0:
			continue
		# (measured from the road ahead, not from straight ahead: what stands beside a bend is not in the way)
		var q := way.at(way.s + along)
		if minf(q.distance_to(o[0]), absf(v.dot(Vector2(-f.y, f.x))) if along < 7.0 else 99.0) < 1.6 + float(o[1]):
			best = minf(best, along - NOSE - float(o[1]))
	return maxf(best, 0.0)


## everyone and everything that moves near it: [where, half its width]
func _who(r: Dictionary) -> Array:
	var out := []
	var c: Vector3 = main.captain.global_position
	out.append([Vector2(c.x, c.z), 0.5])
	if main.rover != null and is_instance_valid(main.rover):
		for x in [-1.8, 0.0, 1.8]:
			var q: Vector3 = main.rover.position + Basis(Vector3.UP, main.rover.heading) * Vector3(x, 0, 0)
			out.append([Vector2(q.x, q.z), 1.5])
	if main._parked:
		out.append([Vector2(main._ship_at.x, main._ship_at.z), maxf(main.sk.half.size.x, main.sk.half.size.y) * 0.5])
	if main.play != null and main.play.crew != null:
		for n in main.play.crew.members():
			var nd: Node3D = main.play.crew.node_of(n)
			if nd != null and nd.visible:
				out.append([Vector2(nd.global_position.x, nd.global_position.z), 0.5])
	if main.folk != null:
		for q in main.folk.folk:
			out.append([q["p"], 0.5])
	for o in rounds:
		if o != r and o["truck"] != null:
			out.append([o["way"].at(), 1.2])
	return out


## what her headlights light, for the main list of glow lamps
func lamps(night: float) -> Array:
	var out := []
	for r in rounds:
		if r["truck"] != null and night > 0.1:
			var t: Truck = r["truck"]
			var p := t.position + Basis(Vector3.UP, t.heading) * Vector3(8.0, 0, 0)
			p.y = main.ground.height_at(p.x, p.z) + 1.1
			out.append([p, Color(1.0, 0.80, 0.55) * night, 12.0, -1.0])
	return out


## solid to walkers and to the rover
func blocks(p: Vector3) -> bool:
	for r in rounds:
		if r["truck"] != null and r["truck"].blocks(p):
			return true
	return false
