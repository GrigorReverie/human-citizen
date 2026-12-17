class_name TownFolk
extends Node
## People of the planet's towns, hamlets, outposts and camps (round 2). While the captain is within ~110 m of a
## settlement its people are made: a bartender behind the cantina bar, a clerk at the depot desk, and walkers who
## drift between the doors, the street lamps and the pad edge, stopping to look at him as he passes. They are the
## same Person bodies as Halden's pad people (talk card: GREET, SMALL TALK, RUMOURS, HELP, RUDE), added to People;
## rumours are real: they point at the nearest caves, outposts and towns of the map. Nothing is drawn over the view.
## Walkers use straight legs along the open street (z +5 from the centre), so no path grid is needed out here.

const SPAWN_R := 110.0
const KEEP_R := 230.0
const FIRST := ["Arlo", "Bree", "Cato", "Dara", "Esme", "Finn", "Gita", "Hobb", "Isla", "Jory", "Kell", "Lio", "Maren", "Nils", "Orla", "Pavo", "Quill", "Reva", "Soren", "Tamsin", "Uma", "Vik", "Wilm", "Yara"]
const LOOKS := [
	["a9785a", "1e1a18", "8a6a3c"], ["c79a7c", "6b4a32", "4f5a66"], ["8a5f44", "17130f", "7a7a66"], ["d2a888", "c9b48a", "6b5d7a"],
	["5e4233", "100d0b", "7a4a3a"], ["b98a6a", "3a2a22", "3d4146"], ["6b4a36", "0f0d0c", "5b5a4a"], ["c79a7c", "2a2622", "6a7a5a"],
]
const ROLES := ["Pad crew", "Mechanic", "Watch guard", "Prospector", "Settler"]
const ACTS := ["by the pad", "on the street", "under the lamps", "by the tanks", "at the crates"]

var main: Node3D
var place: PlanetStream
var _made := {}                 # settlement node id -> Array[Person]
var _raiders := {}              # raider camp key -> Array[Watcher]
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func _process(delta: float) -> void:
	_t -= delta
	_drive(delta)
	if _t > 0.0:
		return
	_t = 1.0
	var cp := Vector2(main.captain.global_position.x, main.captain.global_position.z)
	var alive := {}
	for s in place.settlements:
		var key: int = s["node"].get_instance_id() * 8 + int(absf(s["q"].x)) % 8
		alive[key] = true
		if s.get("hostile", false):
			_tend_raiders(s, key, cp)
			continue
		if not _made.has(key) and cp.distance_to(s["q"]) < SPAWN_R:
			_made[key] = _spawn(s, key)
	for key in _made.keys():
		var list: Array = _made[key]
		var far := true
		if alive.has(key):
			var c: Vector2 = list[0].get_meta("home") if not list.is_empty() else Vector2.INF
			far = c == Vector2.INF or cp.distance_to(c) > KEEP_R
		if far:
			for p in list:
				main.people.remove_local(p)
			_made.erase(key)


## raider camps: three raiders keep the pad. They are made when he walks up (never while he is flying: they only ever see
## the captain on foot), and stay dead once the camp is cleared. Same Watcher bodies as every hostile (world/combat.gd).
const RAIDERS := 3


func _tend_raiders(s: Dictionary, key: int, cp: Vector2) -> void:
	var ck := PlanetMap.place_key(s)
	var q: Vector2 = s["q"]
	var flying: bool = main.sky != null and main.sky.flying
	if _raiders.has(key):
		var list: Array = _raiders[key]
		var alive_n := 0
		for w in list:
			if is_instance_valid(w) and w.hp > 0:
				alive_n += 1
		if alive_n == 0:
			PlanetMain.cleared_camps[ck] = true
		if cp.distance_to(q) > KEEP_R + 40.0 or alive_n == 0 and cp.distance_to(q) > KEEP_R:
			for w in list:
				if is_instance_valid(w):
					main.watchers.erase(w)
					main.hands.erase(w)
					main.combat.hostiles.erase(w)
					w.queue_free()
			_raiders.erase(key)
		return
	if PlanetMain.cleared_camps.has(ck) or flying or cp.distance_to(q) > SPAWN_R:
		return
	var c := q + Vector2(0, 20)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s["n"]) * 31 + 5
	var out: Array = []
	for i in RAIDERS:
		var a := TAU * float(i) / float(RAIDERS) + rng.randf() * 0.8
		var p1 := c + Vector2(cos(a), sin(a)) * 7.0
		var p2 := c + Vector2(cos(a + 1.1), sin(a + 1.1)) * 11.0
		var w: Watcher = main._add_watcher("Raider", [Vector3(p1.x, 0, p1.y), Vector3(p2.x, 0, p2.y)], true)
		main.combat.hostiles.append(w)
		out.append(w)
	_raiders[key] = out


func _spawn(s: Dictionary, key: int) -> Array:
	var q: Vector2 = s["q"]
	var n: int = s["n"]
	_rng.seed = n * 7919 + int(absf(q.x))
	var out: Array = []
	var plan: Dictionary = s["plan"]
	var count: int = {"camp": 2, "outpost": 4, "hamlet": 4, "town": 9}.get(s["size"], 3)
	var rum := _rumours(q)
	var blds: Array = TownPlan.buildings(plan)
	var bar_at := false
	var desk_at := false
	for b in blds:
		# the barman and the depot hand stand where TownKit hangs the bar and the desk (back wall of the room)
		var bc: Vector2 = q + (b["c"] as Vector2)
		var fb: Vector2 = TownKit.furniture_origin(b["type"], bc, b["d"])
		if not bar_at and b["k"] == "cantina":
			bar_at = true
			out.append(_person("Bartender", fb + Vector2(0, -4.3), key, q, rum, true, "behind the bar"))
		elif not desk_at and (b["k"] == "store" or b["k"] == "genstore" or b["k"] == "cargooff"):
			desk_at = true
			out.append(_person("Depot hand", fb + Vector2(-3.5, -3.7), key, q, rum, true, "behind the desk"))
	var spots: Array = []
	for ps in TownPlan.spots(plan):
		spots.append(q + (ps as Vector2))
	if spots.is_empty():
		spots.append(q + Vector2(0, 5))
	while out.size() < count:
		var role: String = ROLES[_rng.randi() % ROLES.size()]
		var sp: Vector2 = spots[_rng.randi() % spots.size()]
		out.append(_person(role, sp, key, q, rum, false, ACTS[_rng.randi() % ACTS.size()]))
	var indoors := _indoor_spots(plan, q)
	for p in out:
		p.set_meta("spots", spots)
		p.set_meta("indoors", indoors)
		p.set_meta("in", -1)
	return out


## inside every enterable building: the way in (a point out on the street, the doorway) and where a person can stand or sit, from the furniture
## TownKit hangs there (front of the tables, in front of the bunks, beside the bench, by the counter)
func _indoor_spots(plan: Dictionary, q: Vector2) -> Array:
	var out: Array = []
	for b in TownPlan.buildings(plan):
		var bc: Vector2 = q + (b["c"] as Vector2)
		var fb: Vector2 = TownKit.furniture_origin(b["type"], bc, b["d"])
		var inside: Array = []
		match b["type"]:
			"cantina":
				inside = [fb + Vector2(-4, 2.6), fb + Vector2(0, 3.6), fb + Vector2(-2.2, 5.4), fb + Vector2(3.5, 3.5)]
			"depot":
				inside = [fb + Vector2(-3.5, -0.4), fb + Vector2(1.0, 0.8), fb + Vector2(3.0, -1.0)]
			"hangar":
				inside = [fb + Vector2(-2.4, -4.2), fb + Vector2(2.2, -2.6), fb + Vector2(-5.0, 0.5)]
			_:
				inside = [fb + Vector2(-4.5, -1.9), fb + Vector2(-2.3, -1.9), fb + Vector2(2.6, -1.9), fb + Vector2(-1.0, 2.0)]
		out.append({"type": b["type"], "k": b["k"], "out": bc + Vector2(0, b["d"] * 0.5 + 2.2), "door": bc + Vector2(0, b["d"] * 0.5 - 1.2), "spots": inside})
	return out


## the game's hour (0..24), noon when there is no clock
func _hour() -> float:
	var sys: Variant = main.get("systems")
	if sys != null and sys.get("clock") != null:
		return float(sys.clock.hour)
	return 12.0


## which kind of room a local heads for at this hour: homes at night, the cantina in the evening, workplaces by day
func _want_room(hour: float, role: String) -> String:
	var r := _rng.randf()
	if hour >= 22.0 or hour < 6.0:
		return "habitat" if r < 0.85 else ""
	if hour >= 18.0:
		return "cantina" if r < 0.55 else ("habitat" if r < 0.7 else "")
	if role == "Mechanic" or role == "Pad crew":
		return "hangar" if r < 0.45 else ("depot" if r < 0.6 else "")
	return "depot" if r < 0.2 else ("cantina" if r < 0.3 else "")


const IN_ACT := {"cantina": "at a table", "depot": "at the counter", "hangar": "at the workbench", "habitat": "resting"}


func _person(role: String, at: Vector2, key: int, home: Vector2, rum: Array, fixed: bool, act: String) -> Person:
	var look: Array = LOOKS[_rng.randi() % LOOKS.size()]
	var nm: String = FIRST[_rng.randi() % FIRST.size()]
	var p: Person = main.people.add_local({"id": "tf%d_%d" % [key, _rng.randi() % 100000], "name": nm, "role": role, "group": "Locals",
		"skin": look[0], "hair": look[1], "suit": look[2]})
	p.place("world", at)
	p.act = act
	p.yaw = _rng.randf() * TAU
	p.dwell = _rng.randf_range(3.0, 20.0)
	p.set_meta("home", home)
	p.set_meta("fixed", fixed)
	p.set_meta("rumours", rum)
	return p


func _drive(delta: float) -> void:
	var cpos: Vector3 = main.captain.global_position
	for key in _made:
		for p in _made[key]:
			main.people._notice_captain(p, delta, cpos)
			if p == main.people.card_person:
				p.path.clear()
				continue
			if p.get_meta("fixed", false) or not p.arrived():
				continue
			p.dwell -= delta
			if p.dwell > 0.0:
				continue
			var spots: Array = p.get_meta("spots")
			var ind: Array = p.get_meta("indoors", [])
			var cur: int = p.get_meta("in", -1)
			p.run = false
			p.dwell = _rng.randf_range(8.0, 28.0)
			var want := _want_room(_hour(), String(p.role))
			var pick := -1
			if want != "":
				var opts: Array = []
				for i in ind.size():
					if ind[i]["type"] == want:
						opts.append(i)
				if not opts.is_empty():
					pick = opts[_rng.randi() % opts.size()]
			if pick >= 0:
				var b: Dictionary = ind[pick]
				var sp_in: Vector2 = b["spots"][_rng.randi() % (b["spots"] as Array).size()]
				var way: Array = []
				if cur >= 0 and cur != pick:
					way.append({"m": "world", "p": ind[cur]["door"]})
					way.append({"m": "world", "p": ind[cur]["out"]})
				if cur != pick:
					way.append({"m": "world", "p": b["out"]})
					way.append({"m": "world", "p": b["door"]})
				way.append({"m": "world", "p": sp_in})
				p.path = way
				p.act = IN_ACT[b["type"]]
				p.set_meta("in", pick)
				p.dwell = _rng.randf_range(15.0, 45.0)
			else:
				var way2: Array = []
				if cur >= 0:
					way2.append({"m": "world", "p": ind[cur]["door"]})
					way2.append({"m": "world", "p": ind[cur]["out"]})
				way2.append({"m": "world", "p": spots[_rng.randi() % spots.size()]})
				p.path = way2
				p.act = ACTS[_rng.randi() % ACTS.size()]
				p.set_meta("in", -1)


## what a local knows: the nearest cave, outpost and town of the map, as a distance and a compass word
func _rumours(q: Vector2) -> Array:
	var out: Array = []
	var here: Vector2 = place.anchor + q
	for k in [["cave", "There is a cave %s, %d km out."], ["outpost", "%s there is a camp, %d km. Good for water."], ["town", "A proper town lies %s, %d km. Bring credits."]]:
		var best: Dictionary = {}
		var bd := 1.0e12
		for pl in main.map.places_of(k[0]):
			if pl.get("hostile", false):
				continue                         # raiders get their own rumour below
			var d: float = (pl["pos"] as Vector2).distance_to(here)
			if d > 600.0 and d < bd:
				bd = d
				best = pl
		if not best.is_empty():
			var v: Vector2 = best["pos"] - here
			out.append(k[1] % [_compass(v), maxi(1, int(round(bd / 1000.0)))])
	# raiders: the nearest raider camp within 14 km. Hearing it puts it on the map.
	var rbest: Dictionary = {}
	var rd := 14000.0
	for pl in main.map.minor_places():
		if pl.get("hostile", false):
			var d2: float = (pl["pos"] as Vector2).distance_to(here)
			if d2 > 600.0 and d2 < rd:
				rd = d2
				rbest = pl
	if not rbest.is_empty():
		out.append("Raiders have dug in %s, %d km. Stay clear, or go in ready. [raid:%s]" % [_compass(rbest["pos"] - here), maxi(1, int(round(rd / 1000.0))), PlanetMap.place_key(rbest)])
	return out


static func _compass(v: Vector2) -> String:
	# north is -z
	var a := fposmod(rad_to_deg(atan2(v.x, -v.y)), 360.0)
	return ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"][int(round(a / 45.0)) % 8]
