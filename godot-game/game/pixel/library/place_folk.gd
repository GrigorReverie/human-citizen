class_name PlaceFolk
extends RefCounted
## Who lives in a generated place (TownGen): every trade its purpose calls for, each with a name nobody else in the world
## has, an outfit from their planet's own wardrobe (FolkLooks), a portrait that shows it, a talk of their own (TalkKits) and
## the items they are found at. The same people every time. Townsfolk puts them on the ground, V3People knows them.

const MEN := ["Harl", "Osk", "Wick", "Corin", "Rurik", "Joss", "Alden", "Fenn", "Silas", "Lorn", "Edran", "Tav", "Ulric", "Tobin", "Osric", "Kester", "Halvard", "Ewan", "Struan", "Magnus", "Leif", "Anders"]
const WOMEN := ["Thea", "Ilse", "Peg", "Dagny", "Moira", "Brida", "Etta", "Greta", "Orla", "Sunniva", "Ragna", "Nessa", "Signy", "Tilde", "Wynn", "Morag", "Una", "Freya", "Elspeth"]
## the spare portraits (tools/v3_faces/pool.py): two of each outfit, in this order; which of the two is the older one
const LOOKS := ["a1", "a2", "a3", "a4", "b1", "b4", "c1", "c2", "c3", "c4", "d1", "d2"]
const OLDER := {"a1": 1, "a4": 1, "b1": 0, "b4": 1, "c1": 0, "c2": 0, "c3": 1, "c4": 1, "d1": 0, "d2": 0}
const HOW_MANY := {"camp": 4, "hamlet": 6, "village": 8, "town": 8}

static var _world := {}


## place id -> its people, dealt over the whole world at once so that no name and no story comes twice
static func world() -> Dictionary:
	if not _world.is_empty():
		return _world
	var used := []
	var names := {"m": MEN.duplicate(), "w": WOMEN.duplicate()}
	for id in WideLand.BUILD:
		if not WideLand.BUILD[id].has("gen"):
			continue
		var spec: Dictionary = WideLand.BUILD[id]["gen"]
		var place: String = WideMap.PLACES[id]["name"]
		var home: String = spec.get("style", "tessaly")
		var kits := TalkKits.deal(spec["pur"], int(HOW_MANY.get(spec.get("size", "hamlet"), 6)), used)
		var rng := RandomNumberGenerator.new()
		rng.seed = int(spec["n"]) * 31 + 7
		var here := {}
		var worn := {}
		var out := []
		for k in kits:
			var pool: Array = names[k["sex"]]
			if pool.is_empty():
				break                          # (more people than names: write more names)
			used.append(k["key"])
			var nm: String = pool.pop_front()
			var look := _look(k, home, rng, worn)
			worn[look] = true
			var older: int = OLDER.get(look, 0)
			out.append({"id": nm.to_lower(), "name": nm, "role": (k["for"] as Array)[0], "group": "Locals", "place": id, "kit": k, "wear": look, "home": home,
				"face": LOOKS.find(look) * 2 + (older if k.get("old", false) else 1 - older)})
			here[k["key"]] = {"id": nm.to_lower(), "name": nm}
		for e in out:
			e["script"] = TalkKits.script_of(e["kit"], e["id"], place, here)
		_world[id] = out
	return _world


static func _look(k: Dictionary, home: String, rng: RandomNumberGenerator, worn: Dictionary) -> String:
	var all: Dictionary = FolkLooks.WARDROBE.get(home, FolkLooks.WARDROBE["tessaly"])["looks"]
	var fit: Array = all.keys().filter(func(l): return all[l][0] == k["sex"] and not worn.has(l) and (not k.get("old", false) or OLDER.has(l)))
	if fit.is_empty():
		fit = all.keys().filter(func(l): return all[l][0] == k["sex"])
	return fit[rng.randi() % fit.size()]


static func person(id: String) -> Dictionary:
	for p in world():
		for e in world()[p]:
			if e["id"] == id:
				return e
	return {}


## where in the place they are found: [[spot, which way they look]], open ground beside the items their trade names
static func spots(e: Dictionary, main: Node3D) -> Array:
	var c: Vector2 = WideMap.PLACES[e["place"]]["at"]
	var parts: Array = main.land.parts(e["place"])
	var out := []
	for want in e["kit"]["at"]:
		var door: bool = String(want).begins_with("door:")
		var w: String = String(want).trim_prefix("door:")
		for q in parts:
			if not (w in String(q[0]) if door else String(q[0]).begins_with(w)) or out.size() >= 5:
				continue
			var at := c + Vector2(q[1], q[2])
			if door:
				var best := Vector2.INF
				for d in main.land._facts[e["place"]]["doors"]:
					if Vector2(d.x, d.z).distance_to(at) < minf(best.distance_to(at), 11.0):
						best = Vector2(d.x, d.z)
				if best == Vector2.INF:
					continue
				var s := beside(main, best + Vector2(1.3, 0.8), 0.0)
				if s != Vector2.INF:
					out.append([s, Vector2(-0.3, 1).normalized()])
				break
			var fm: Array = main.pieces.piece(q[0]).get("footprint_m", [])      # before it, not in among its posts
			var s2 := beside(main, at, 0.9 + (float(fm[1]) * 0.5 if fm.size() == 2 else 0.4))
			if s2 != Vector2.INF:
				out.append([s2, (at - s2).normalized()])
	if out.is_empty():                         # nothing of their trade stands here: out on the street
		var m: Dictionary = main.land.made(e["place"])
		var s3 := beside(main, c + Vector2(float(int(e["face"]) % 7) * 5.0 - 15.0, m["road"]), 0.0)
		out.append([s3 if s3 != Vector2.INF else c, Vector2(0, 1)])
	return out


## open ground by a point, nearest first, on the side the camera sees
static func beside(main: Node3D, at: Vector2, from: float) -> Vector2:
	var q := _beside(main, at, from, true)             # nobody lives in the way of the trucks, where there is other room
	return q if q != Vector2.INF else _beside(main, at, from, false)


static func _beside(main: Node3D, at: Vector2, from: float, off_street: bool) -> Vector2:
	var w = main.walker()
	var tall := _tall(main, at)
	var bz: Vector3 = main.rig.camera.global_basis.z
	var to_cam := Vector2(bz.x, bz.z).normalized()
	for r in 9:
		for a in [0.0, -0.5, 0.5, -1.0, 1.0, -1.6, 1.6, -2.4, 2.4, PI]:
			var q := at + Vector2(-0.35, 1.0).normalized().rotated(a) * (from + r * 0.9)
			var ok: bool = not off_street or main.land.traffic == null or not main.land.traffic.on_street(q)
			for e in [Vector2.ZERO, Vector2(0.5, 0), Vector2(-0.5, 0), Vector2(0, 0.5), Vector2(0, -0.5)]:
				ok = ok and w.open(Vector3(q.x + e.x, main.ground.height_at(q.x, q.y), q.y + e.y))
			for t in 14:                         # nobody waits where a house stands between them and the camera
				ok = ok and not tall.any(func(b): return t < int(b[1]) and (b[0] as Rect2).has_point(q + to_cam * float(t)))
			if ok:
				return q
	return Vector2.INF


## the houses near a point, [their ground, how far behind it they hide somebody]
static func _tall(main: Node3D, at: Vector2) -> Array:
	var out := []
	for id in world():
		var c: Vector2 = WideMap.PLACES[id]["at"]
		if c.distance_to(at) > 200.0:
			continue
		for e in main.land.parts(id):
			var d: Dictionary = main.pieces.piece(e[0])
			if d.get("kind", "") == "building" or String(e[0]).begins_with("town_watertower"):
				var fm: Array = d.get("footprint_m", [3.0, 3.0])
				out.append([Rect2(c.x + e[1] - fm[0] * 0.5, c.y + e[2] - fm[1] * 0.5, fm[0], fm[1]).grow(0.6), 14 if "tower" in e[0] else 7])
	return out
