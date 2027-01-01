class_name V3Scan
extends Node
## Scanning as a mechanic (Grigor 2027-01-01, "I like it" to the tappable mock-up): he chooses what to scan for, for every
## scan there is (on him, Kaia's beacon, the rover, her mast, the ship: how far each reaches stays V3World's business).
##   - one kind per scan (ScanKinds.KINDS); a quick tap scans for the last choice again
##   - far echoes come back rough: a circle it is somewhere in. A scan from another spot sharpens it; from the same spot it
##     is the same echo. What is close is sharp at once. People and animals move: their echoes go rough again
##   - a sharp echo can be read: he matches its wave himself and learns all of it, or Kaia reads it and tells less
##   - the weather scan sees what is coming, further ahead the bigger the scanner, and it is silent
##   - every other scan can be heard: raiders in reach come to where it was. In a sandstorm scans reach half as far
##   - the scanner holds ScanKinds.CHARGES charges that refill; the mast takes two at a time
## Drawn by V3ScanUI (pixel/ui/v3_scan_ui.gd). Marks stand in the land for a few seconds, then only on the chart.

const SHARP_M := 9.0                 # closer than this an echo is sharp at once
const KEEP_S := 300.0                # an echo stays on the chart this long
const LIVE_S := 20.0                 # ... and in the land this long
const MOVES_S := 25.0                # people, animals: after this nobody knows where they went
const MOVES_GONE := 120.0
const HEAR_M := 300.0                # raiders further off than this hear nothing
const LOOK_S := 9.0                  # s they look round where they heard it
const KAIA_S := 4.0
const SKY_S := 14.0                  # s the forecast stays up
const MAX := 16                      # echoes from one scan, nearest first

signal scanned(d: Dictionary)

var main: Node3D
var play: Node
var kind := "place"
var chosen := false                  # he has picked one himself: until then the first tap asks
var charge := float(ScanKinds.CHARGES)
var clock := 0.0
var echoes := {}                     # key -> {key, kind, at, pos, r, name, icon, spots, born, show, sharp, read, full, moves, ref}
var caches := {}                     # id -> {x, z (planet numbers), left (items), name, dug}: buried things he has read
var kaia_key := ""                   # the echo Kaia is reading
var kaia_t := 0.0
var sky: Array = []                  # the last forecast: [[from s, to s, id]], counted from sky_at
var sky_at := -999.0
var sky_ahead := 0.0
var last := {}                       # the last scan: {at, r, kind, t (clock), way}


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "Scan"


func info() -> Dictionary:
	return ScanKinds.of(kind)


func choose(k: String) -> void:
	kind = ScanKinds.of(k)["id"]
	chosen = true


# ------------------------------------------------------------------ what he scans with
func way() -> String:
	var rv = main.get("rover")
	if rv != null and rv.aboard:
		return "mast" if rv.mast_raised() else "rover"
	return "ship" if main.in_air() else "foot"


func cost(w: String) -> int:
	return int(ScanKinds.WAYS[w]["cost"])


func can(w: String) -> bool:
	return charge >= float(cost(w)) - 0.001


## takes the charges; "" = done, else why not
func spend(w: String) -> String:
	if not can(w):
		return "The scanner is still charging."
	charge -= float(cost(w))
	return ""


# ------------------------------------------------------------------ one scan
## at: where it is sent from; reach: m, before the weather takes its share; w: ScanKinds.WAYS; by: who reads what comes in
func ping(w: String, at: Vector2, reach: float, k := "", by := "") -> Dictionary:
	if k == "":
		k = kind
	var out := {"kind": k, "at": at, "r": reach, "t": play.world.hours(), "way": w, "found": [], "lines": [], "n": 0}
	if k == "weather":
		sky_ahead = float(ScanKinds.WAYS[w]["ahead"])
		sky = forecast(sky_ahead)
		sky_at = clock
		out["text"] = sky_words()
		out["lines"] = [out["text"]]
		last = {"at": at, "r": reach, "kind": k, "t": clock, "way": w}
		scanned.emit(out)
		return out
	if storm_here():
		reach *= 0.5
		out["r"] = reach
	play.world._mark_seen(at, reach)
	var got: Array = call("_gather_" + k, at, reach, w)
	got.sort_custom(func(a, b): return (a["at"] as Vector2).distance_squared_to(at) < (b["at"] as Vector2).distance_squared_to(at))
	got = got.slice(0, MAX)
	var ring_s := 4.0 if reach >= 100.0 else 1.6
	var same := 0
	for c in got:
		var d: float = (c["at"] as Vector2).distance_to(at)
		var e := _merge(c, at, d, w)
		if w in ["foot", "ship"]:       # (the rover's and the beacon's ring is already out)
			e["show"] = clock + ring_s * pow(clampf(d / reach, 0.0, 1.0), 1.7)
		if e["same"]:
			same += 1
		if e["sharp"] and by != "" and int(e["read"]) == 0:
			read(e["key"], 1, false)                       # whoever stands at the beacon reads what comes in clearly
		if e.get("news", false):
			out["found"].append("%s, %s %s" % [e["name"], V3World.dist_word(d), V3World.dir_word(c["at"] - at)])
		var v: Vector2 = e["pos"] - at
		var words: String = String(e["name"]) if e["sharp"] else "something"
		if e["kind"] == "ore" or e["kind"] == "life" and int(e["read"]) == 0 or words.begins_with("Something"):
			words = words.left(1).to_lower() + words.substr(1)
		out["lines"].append(words if d < 8.0 and e["sharp"] else "%s, %s%s %s" % [words, "" if e["sharp"] else "about ", V3World.dist_word(v.length() if e["sharp"] else snappedf(v.length(), 10.0)), V3World.dir_word(v)])
	out["n"] = got.size()
	var tag := "Scan"
	if got.is_empty():
		out["text"] = tag + ": nothing within %d m." % int(reach)
		if w == "foot":
			out["text"] += " Send Kaia with a beacon, or take the rover." if reach >= V3World.SCAN_R else " The storm eats the signal."
	else:
		out["text"] = tag + ": " + "; ".join(out["lines"].slice(0, 2)) + (". %d more on your map." % (got.size() - 2) if got.size() > 2 else ".")
		if same > 0 and same == got.size():
			out["text"] = "Same spot, same echo. Scan from somewhere else."
	last = {"at": at, "r": reach, "kind": k, "t": clock, "way": w}
	out["heard"] = _heard(at, reach)
	play.world.last_scan = {"mode": "surface", "kind": k, "found": out["found"], "at": at, "r": reach, "t": out["t"], "text": out["text"], "way": w}
	scanned.emit(out)
	return out


func storm_here() -> bool:
	return main.get("storm") != null and float(main.storm.here()) > 0.3


## how wide the circle is in which an echo lies, by how far off it is
static func blur(d: float, w := "foot") -> float:
	return 0.0 if d < SHARP_M else clampf(d * 0.3, 5.0, 110.0) * float(ScanKinds.WAYS[w]["fine"])


## how far the next scan has to be from the last one to tell him more
static func step_m(d: float) -> float:
	return clampf(d * 0.12, 11.0, 60.0)


func _merge(c: Dictionary, at: Vector2, d: float, w: String) -> Dictionary:
	var near := maxf(0.0, d - float(c.get("size", 0.0)))
	var u := 0.0 if c.get("clear", false) else blur(near, w)
	var e: Dictionary = echoes.get(c["key"], {})
	var same := false
	if e.is_empty():
		e = {"key": c["key"], "kind": c["kind"], "spots": [at], "read": 0, "full": {}, "r": u}
		echoes[c["key"]] = e
	elif e["sharp"] and not c.get("moves", false):
		u = 0.0                                          # once sharp, it stays so
	elif (e["spots"] as Array).any(func(s): return (s as Vector2).distance_to(at) < step_m(near)):
		same = u > 0.0
		u = minf(u, float(e["r"]))
	else:
		(e["spots"] as Array).append(at)
		u = minf(u, float(e["r"])) * 0.3
	e.merge(c, true)
	if int(e["read"]) > 0:
		e["name"] = e["full"]["title"]
	var sharp := u < maxf(5.0, near * 0.1)
	e["r"] = 0.0 if sharp else u
	e["same"] = same
	e["news"] = false
	if sharp and not e.get("sharp", false):
		_clear(e)
	e["sharp"] = sharp
	e["pos"] = c["at"] if sharp else _off(e)
	e["born"] = clock
	e["show"] = clock
	_chart(e)
	return e


## a rough echo's circle has the thing somewhere in it, never in its middle; each scan throws it a little differently
func _off(e: Dictionary) -> Vector2:
	var h := absi(hash(String(e["key"]) + str((e["spots"] as Array).size())))
	return (e["at"] as Vector2) + Vector2.from_angle(float(h % 628) / 100.0) * float(e["r"]) * (0.35 + 0.4 * float((h / 700) % 100) / 100.0)


## it just came in sharp: he knows what it is
func _clear(e: Dictionary) -> void:
	match String(e["kind"]):
		"place", "under":
			if e.has("place"):
				e["name"] = play.world.PLACES[e["place"]]["name"]
			if e.has("place") and not play.world.known.has(e["place"]):
				play.world.known[e["place"]] = play.world.hours()
				e["news"] = true
		"ore":
			if e.has("ore") and not e.get("known", false):
				play.ore.reveal(e["ore"])
				e["news"] = true


## unknown places keep their rough ring on the map when the echo is long gone (and in the save)
func _chart(e: Dictionary) -> void:
	if not e.has("place"):
		return
	if e["sharp"]:
		play.world.rough.erase(e["place"])
	else:
		play.world.rough[e["place"]] = {"pos": e["pos"], "r": e["r"], "name": "Hollow?" if e["kind"] == "under" else "Something?"}


# ------------------------------------------------------------------ what each kind looks for
func _c(key: String, k: String, at: Vector2, nm: String, icon: String, more := {}) -> Dictionary:
	var d := {"key": key, "kind": k, "at": at, "name": nm, "icon": icon}
	d.merge(more, true)
	return d


func _gather_place(at: Vector2, reach: float, _w: String) -> Array:
	var out := []
	var wd: V3World = play.world
	for id in wd.PLACES:
		var p: Dictionary = wd.PLACES[id]
		var d: float = (p["at"] as Vector2).distance_to(at)
		if d >= reach:
			continue
		if wd.known.has(id):
			wd.pings.append({"pos": p["at"], "t": wd.hours(), "name": p["name"]})
			if p.get("start", false):
				continue
		out.append(_c("place:" + id, "place", p["at"], p["name"], _place_icon(p["kind"]), {"place": id, "size": float(p.get("r", 30.0)) * 0.4, "clear": wd.known.has(id)}))
	return out


func _place_icon(k: String) -> String:
	return String(main.hud.device.PLACE_ICON.get(k, "waypoint")) if main.get("hud") != null else "waypoint"


func _gather_ore(at: Vector2, reach: float, w: String) -> Array:
	var out := []
	if play.on("ore"):
		for o in play.ore.near(at, reach):
			if w in ["rover", "mast", "ship"] and not o["big"] and not o["known"] or String(o["id"]).begins_with("wreck"):
				continue                         # from a vehicle only the big ones come back
			out.append(_c("ore:" + String(o["id"]), "ore", o["at"], V3Ore.NAMES[o["ore"]], "pick", {"ore": o["id"], "what": o, "known": o["known"], "clear": o["known"]}))
	# the nearest water and roots, and what is left along the old crash
	var near := {}
	var n := 12
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			var q := at + Vector2(i, j) * (reach / n)
			var dq := q.distance_to(at)
			if dq > reach:
				continue
			var k: Color = main.ground.kinds_at(q.x, q.y)
			var what := "water" if k.g > 0.06 else "roots" if k.r > 0.5 and dq > minf(10.0, reach * 0.4) else ""
			if what != "" and (not near.has(what) or dq < (near[what] as Vector2).distance_to(at)):
				near[what] = q
	for what: String in near:
		var q: Vector2 = near[what]
		var key := "%s:%d:%d" % [what, roundi(q.x / 40.0), roundi(q.y / 40.0)]
		for e in echoes.values():                # a second scan hears the same water, not the bank nearest this time
			if String(e.get("land", "")) == what and (e["at"] as Vector2).distance_to(q) < 80.0 and (e["at"] as Vector2).distance_to(at) <= reach:
				q = e["at"]
				key = e["key"]
				break
		var wk := WaterKind.at(main, q.x, q.y) if what == "water" else ""
		out.append(_c(key, "ore", q, ("Water" if wk == WaterKind.CLEAN else "Murky water" if wk == WaterKind.DIRTY else "Water, not to drink") if what == "water" else "Roots to dig", "water" if what == "water" else "eat", {"land": what}))
	var a := Vector2(260, -60)
	var b := ValleyMap.WRECK - Vector2(48, 14)
	var s := a.lerp(b, clampf((at - a).dot(b - a) / (b - a).length_squared(), 0.3, 1.0))
	if s.distance_to(at) < reach:
		var old: Array = echoes.values().filter(func(e): return String(e.get("land", "")) == "scrap" and (e["at"] as Vector2).distance_to(s) < 80.0 and (e["at"] as Vector2).distance_to(at) <= reach)
		if not old.is_empty():
			s = old[0]["at"]
		out.append(_c(old[0]["key"] if not old.is_empty() else "scrap:%d" % roundi(s.x / 40.0), "ore", s, "Scrap", "wrench", {"land": "scrap"}))
	# things to use (crates, finds, fixes, the job's things); on him SCAN lights those up where they stand
	if w != "foot":
		for m in play.markers():
			var key := String(m["key"])
			if key.begins_with("crew_") or key.begins_with("person_") or key.begins_with("kit_brask") or key in ["ore_rock", "scan_dig"]:
				continue
			var p := Vector2(m["pos"].x, m["pos"].z)
			if p.distance_to(at) > reach:
				continue
			var nm := String(m.get("name", m.get("title", "")))
			if nm == "":
				var its: Array = m.get("items", [])
				nm = String(its[0][0] if its[0] is Array else its[0].get("label", "")).capitalize() if not its.is_empty() else "Something useful"
			out.append(_c("use:" + key, "ore", p, nm, String(m.get("icon", "more")), {"land": "use"}))
	return out


func _gather_life(at: Vector2, reach: float, _w: String) -> Array:
	var pts := []                        # [pos, group, name or "", key]
	var cr = main.get("critters")
	if cr != null:
		for i in cr.animals.size():
			pts.append([Vector2(cr.animals[i]["pos"].x, cr.animals[i]["pos"].z), "animal", "", "a%d" % i])
	if main.folk != null:
		for i in main.folk.folk.size():
			var f: Dictionary = main.folk.folk[i]
			if (f["node"] as Node3D).visible:
				pts.append([f["p"], "people", "", "f%d" % i])
	if play.on("people"):
		for pr in play.people.people:
			if play.people.shown(pr):
				var p3: Vector3 = play.people.pos_of(pr)
				pts.append([Vector2(p3.x, p3.z), "people", String(pr["name"]), "p_" + String(pr["id"])])
	var ks: Dictionary = play.jobs.kesh if play.on("jobs") else {}
	if ks.get("state", "") == "lost":
		var kp: Vector3 = (ks["node"] as Node3D).global_position
		pts.append([Vector2(kp.x, kp.z), "lost", "", "kesh"])
	if play.on("combat"):
		for h in play.combat.hostiles():
			pts.append([Vector2(h["pos"].x, h["pos"].z), "armed", "", "r_" + str(h["id"])])
	# whoever stands together is one echo
	var wide := maxf(14.0, reach * 0.08)
	var groups := []
	for p in pts:
		if (p[0] as Vector2).distance_to(at) > reach:
			continue
		var put := false
		for g in groups:
			if g["g"] == p[1] and (g["at"] as Vector2).distance_to(p[0]) < wide:
				g["n"] += 1
				if p[2] != "":
					g["names"].append(p[2])
				put = true
				break
		if not put:
			groups.append({"g": p[1], "at": p[0], "n": 1, "names": [p[2]] if p[2] != "" else [], "key": p[3]})
	if main.get("fauna") != null:        # the animals of the land (pixel/fauna.gd): a herd is one echo, and it has a name
		for a in main.fauna.near(at, reach):
			groups.append({"g": "animal", "at": a[0], "n": a[2], "names": [], "key": "g%d" % a[4], "kind": a[1], "doing": a[3]})
	var out := []
	for g in groups:
		var nm: String = (FaunaKits.words(g["kind"], g["n"]) if g.has("kind") else "Animals" if g["n"] > 1 else "An animal") if g["g"] == "animal" else "People" if g["n"] > 1 else "One person"
		out.append(_c("life:" + String(g["key"]), "life", g["at"], nm, "eye" if g["g"] == "animal" else "person", {"moves": true, "who": g}))
	return out


func _gather_tech(at: Vector2, reach: float, w: String) -> Array:
	var out := []
	var add := func(key: String, p3: Vector3, nm: String, icon: String, line: String) -> void:
		var p := Vector2(p3.x, p3.z)
		if p.distance_to(at) < reach:
			out.append(_c("tech:" + key, "tech", p, nm, icon, {"line": line, "clear": line.begins_with("Yours")}))
	if main.landed() and w != "ship":
		add.call("ship", main._ship_at, main.sk.title, "ship", "Yours. Parked, systems on standby.")
	for i in main.fleet.standing().size():
		var s: Array = main.fleet.standing()[i]
		add.call("fleet%d" % i, s[0], s[1].title, "ship", "Yours too. %s." % ("Ramp down" if s[2] else "Shut and cold"))
	var rv = main.get("rover")
	if rv != null and not rv.aboard and rv.visible:
		add.call("rover", rv.global_position, "Rover", "rover", "Yours. %s." % ("Engine warm" if absf(rv.speed) > 0.1 else "Engine cold"))
	if main.land != null and main.land.traffic != null:
		for q in main.land.traffic.rounds:
			if q["truck"] != null and is_instance_valid(q["truck"]):
				add.call("truck_" + String(q["id"]), q["truck"].global_position, "Pickup" if String(q["kind"]).begins_with("p_") else "Truck", "rover",
					"Engine dead, somebody is stuck there." if q["broken"] else "On its round between the towns.")
	if play.on("combat") and not play.combat.alive().is_empty():
		add.call("camp", Vector3(V3Combat.CAMP.x, 0, V3Combat.CAMP.y), "Generator", "bolt", "Running, badly tuned. Somebody lives round it, and it isn't on any chart.")
	add.call("wreck", Vector3(ValleyMap.WRECK.x, 0, ValleyMap.WRECK.y), "Dead ship", "wreck", "A hauler. No power, a lot of metal." + _salvage())
	return out


func _salvage() -> String:
	if not play.on("ore"):
		return ""
	var n: int = play.ore.near(ValleyMap.WRECK, 70.0).filter(func(o): return String(o["id"]).begins_with("wreck")).size()
	return " %d piece%s worth cutting off." % [n, "" if n == 1 else "s"] if n > 0 else " Picked clean."


func _gather_under(at: Vector2, reach: float, _w: String) -> Array:
	var out := []
	var wd: V3World = play.world
	for id in wd.PLACES:
		var p: Dictionary = wd.PLACES[id]
		if p["kind"] == "cave" and (p["at"] as Vector2).distance_to(at) < reach:
			out.append(_c("under:" + id, "under", p["at"], "Hollow", "cave", {"place": id, "size": 8.0, "clear": wd.known.has(id)}))
	for b in _buried(at, reach):
		out.append(_c("cache:" + String(b["id"]), "under", b["at"], "Something buried", "box", {"cache": b["id"], "what": b, "clear": caches.has(b["id"])}))
	return out


# ------------------------------------------------------------------ buried things
func _origin() -> Vector2:
	return Vector2(main.ground.planet.origin) if main.ground.planet != null else Vector2.ZERO


## the same square of land always hides the same thing
func _buried(at: Vector2, reach: float) -> Array:
	var out := []
	var o := _origin()
	var m := ScanKinds.CACHE_M
	var a := (at + o - Vector2(reach, reach)) / m
	var b := (at + o + Vector2(reach, reach)) / m
	for j in range(floori(a.y), floori(b.y) + 1):
		for i in range(floori(a.x), floori(b.x) + 1):
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(Vector3i(i, j, 9151))
			var id := "%d_%d" % [i, j]
			if rng.randf() > 0.55 or caches.get(id, {}).get("dug", false):
				continue
			var q := Vector2(i + rng.randf_range(0.1, 0.9), j + rng.randf_range(0.1, 0.9)) * m - o
			var c: Dictionary = ScanKinds.CACHES[rng.randi() % ScanKinds.CACHES.size()]
			if q.distance_to(at) < reach and play.ore._spot_ok(q.x, q.y, 2.0):
				out.append({"id": id, "at": q, "name": c["name"], "items": c["items"]})
	return out


func cache_at(id: String) -> Vector2:
	return Vector2(float(caches[id]["x"]), float(caches[id]["z"])) - _origin()


func markers() -> Array:
	var out := []
	if caches.is_empty() or not main.captain.visible:
		return out
	var cp := Vector2(main.captain.global_position.x, main.captain.global_position.z)
	for id in caches:
		if caches[id]["dug"]:
			continue
		var p := cache_at(id)
		if p.distance_to(cp) < 40.0:
			out.append({"title": caches[id]["name"], "key": "scan_dig", "pos": Vector3(p.x, main.ground.height_at(p.x, p.y) + 0.5, p.y), "icon": "hand", "r": 2.2,
				"items": [["DIG", "scan_dig:" + id, true]]})
	return out


func dig(id: String) -> String:
	if not caches.has(id) or caches[id]["dug"]:
		return ""
	var left: Dictionary = caches[id]["left"]
	var got := []
	for k in left.keys():
		var n: int = play.kit.pack.add(k, int(left[k]))
		if n > 0:
			got.append(Items.name_of(k).to_lower() + (" x%d" % n if n > 1 else ""))
			left[k] = int(left[k]) - n
			if left[k] <= 0:
				left.erase(k)
	if got.is_empty():
		return "Your pack is full. It stays where it is."
	if left.is_empty():
		caches[id]["dug"] = true
		echoes.erase("cache:" + id)
		return "Dug up: %s." % ", ".join(got)
	return "Dug up: %s. The rest doesn't fit, it stays here." % ", ".join(got)


# ------------------------------------------------------------------ reading an echo
## by: 2 = he matched the wave himself (all of it), 1 = Kaia (less)
func read(key: String, by: int, tell := true) -> Dictionary:
	var e: Dictionary = echoes.get(key, {})
	if e.is_empty() or not e["sharp"]:
		return {}
	e["read"] = maxi(int(e["read"]), by)
	var all := _about(e)
	e["full"] = {"title": all[0], "lines": all.slice(1) if int(e["read"]) >= 2 else all.slice(1, 2)}
	if e.has("cache") and not caches.has(e["cache"]):
		var p: Vector2 = (e["at"] as Vector2) + _origin()
		caches[e["cache"]] = {"x": p.x, "z": p.y, "name": e["what"]["name"] if by >= 2 else "Something buried", "left": (e["what"]["items"] as Dictionary).duplicate(), "dug": false}
	if e.has("cache") and by >= 2:
		caches[e["cache"]]["name"] = e["what"]["name"]
	e["name"] = all[0] if int(e["read"]) >= 2 or not e.has("cache") else e["name"]
	if tell and by == 1:
		var nd: Node3D = play.crew.node_of("Kaia")
		if nd != null and main.get("hud") != null:
			main.hud.say(nd, "Kaia", "%s. %s" % [e["full"]["title"], " ".join(e["full"]["lines"])])
	return e["full"]


## [title, the line Kaia would give, and the rest only he gets by matching it himself]
func _about(e: Dictionary) -> Array:
	match String(e["kind"]):
		"ore":
			if e.has("ore"):
				var o: Dictionary = e["what"]
				return [V3Ore.NAMES[o["ore"]], "A big deposit, for the rover's laser." if o["big"] else "A rock you can cut by hand.",
					"%s grade, about %d pieces." % [String(V3Ore.GRADES[o["grade"]]).capitalize(), int(o["left"])]]
			return {"water": ["Water", "Fresh enough to fill a bottle."], "roots": ["Roots", "Edible, a handful or two."],
				"scrap": ["Scrap", "Loose pieces off the old crash.", "Worth a bag."], "use": [e["name"], "Something you can use."]}[e["land"]]
		"place":
			return _about_place(e)
		"life":
			var g: Dictionary = e["who"]
			match String(g["g"]):
				"animal":
					if g.has("kind"):
						var kd: Dictionary = FaunaKits.KINDS[g["kind"]]
						return [FaunaKits.words(g["kind"], g["n"]), "%d of them, %s." % [g["n"], g["doing"]] if g["n"] > 1 else "On its own, %s." % g["doing"], kd["note"]]
					return ["Shalebuck herd" if g["n"] > 1 else "A lone shalebuck", "%d of them, grazing." % g["n"] if g["n"] > 1 else "Grazing, away from its herd.", "They bolt at about fifteen paces."]
				"armed":
					return ["People" if g["n"] > 1 else "One person", "%d of them, and they don't move like townsfolk." % g["n"] if g["n"] > 1 else "Doesn't move like townsfolk.", "Armed. That's metal at the hip."]
				"lost":
					return ["One person", "Breathing, hardly moving.", "On the ground, one leg still. This is who you're looking for."]
			var names: Array = g["names"]
			return ["People" if g["n"] > 1 else (names[0] if not names.is_empty() else "One person"), "%d of them, going about their day." % g["n"] if g["n"] > 1 else "Going about the day.",
				"You know: %s." % ", ".join(names.slice(0, 3)) if not names.is_empty() else "Unarmed."]
		"tech":
			return [e["name"], e["line"]]
		"under":
			if e.has("cache"):
				var w: Dictionary = e["what"]
				return [w["name"], "Metal, under a metre of ground. You can dig it up.", "Inside: %s." % ", ".join((w["items"] as Dictionary).keys().map(func(k): return Items.name_of(k).to_lower()))]
			return [play.world.PLACES[e["place"]]["name"], "A cave, and it goes deep.", "Cold air comes out of the mouth. Take a lamp."]
	return [e["name"], ""]


func _about_place(e: Dictionary) -> Array:
	var p: Dictionary = play.world.PLACES[e["place"]]
	var at: Vector2 = p["at"]
	var by := []
	if play.on("combat"):
		var n: int = play.combat.hostiles().filter(func(h): return Vector2(h["pos"].x, h["pos"].z).distance_to(at) < 60.0).size()
		if n > 0:
			by.append("%d armed people" % n)
	if play.on("ore"):
		var o: Array = play.ore.near(at, 70.0)
		if not o.is_empty():
			by.append("%d thing%s worth cutting" % [o.size(), "" if o.size() == 1 else "s"])
	if not _buried(at, 80.0).is_empty():
		by.append("something buried")
	return [p["name"], {"water": "Open water, good to drink.", "cave": "A cave mouth.", "wreck": "A wreck, cold for a long time.", "camp": "People live here.",
		"hostile": "A camp that isn't on any chart.", "view": "You can see a long way from there."}.get(p["kind"], V3World.KIND_NAMES.get(p["kind"], "") + "."),
		("Round it: " + ", ".join(by) + ".") if not by.is_empty() else "Nobody about, nothing left lying round."]


func kaia_here() -> bool:
	if not play.on("crew") or play.crew.node_of("Kaia") == null:
		return false
	for s in play.crew.squad():
		if s["name"] == "Kaia":
			return not bool(s.get("down", false))
	return false


func kaia_read(key: String) -> void:
	if kaia_key == "" and echoes.has(key):
		kaia_key = key
		kaia_t = 0.0


func guide(key: String) -> String:
	var e: Dictionary = echoes.get(key, {})
	if e.is_empty():
		return ""
	play.world.waypoint = e["pos"]
	play.world.waypoint_name = e["name"] if e["sharp"] else "Echo"
	return "Heading for it: %s." % play.world.waypoint_line()


# ------------------------------------------------------------------ the weather ahead
## [[from s, to s, id], ...] within so many seconds, nothing = calm all the way
func forecast(ahead: float) -> Array:
	var st = main.get("storm")
	if st == null:
		return []
	var a := INF
	var b := INF
	var id := "sand"
	if st.on:
		a = st._arrive - st.t
		b = st._end + st.CLEAR_S - st.t
	elif st.rain_node.on:
		id = st.rain_node.kind
		var L: Dictionary = V3Rain.KINDS[id]
		a = float(L["in"]) * 0.35 - st.rain_node.t
		b = float(L["in"]) + st.rain_node._hold + float(L["out"]) - st.rain_node.t
	elif st.auto:
		id = st.next_kind()
		if id == "sand":
			a = st.next_in + st.AHEAD / st.SPEED
			b = a + float(st.LEVEL[1]["hold"])
		else:
			var L: Dictionary = V3Rain.KINDS[id]
			a = st.next_in + float(L["in"]) * 0.35
			b = st.next_in + float(L["in"]) + float(L["hold"])
	return [[maxf(a, 0.0), minf(b, ahead), id]] if a < ahead and b > 0.0 else []


static func clock_word(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]


func sky_words() -> String:
	var gone := clock - sky_at
	for e in sky:
		var nm: String = ScanKinds.SKY[e[2]][0]
		if float(e[0]) - gone > 1.0:
			return "%s in %s." % [nm, clock_word(float(e[0]) - gone)]
		if float(e[1]) >= sky_ahead - 1.0:
			return "%s, no end in sight." % nm
		if float(e[1]) - gone > 1.0:
			return "%s, clears in %s." % [nm, clock_word(float(e[1]) - gone)]
	var m := roundf(sky_ahead / 30.0) * 0.5
	return "Calm for the next %s minutes." % (str(int(m)) if is_equal_approx(m, floorf(m)) else "%.1f" % m)


# ------------------------------------------------------------------ who heard it
func _heard(at: Vector2, reach: float) -> bool:
	if not play.on("combat") or play.combat.cleared or String(play.story.scour()) == "pact":
		return false
	var far := minf(reach * 1.05, HEAR_M)
	var near: Array = play.combat.raiders.filter(func(r): return r["state"] == "calm" and (r["node"] as Node3D).visible and Vector2(r["node"].position.x, r["node"].position.z).distance_to(at) < far)
	near.sort_custom(func(p, q): return Vector2(p["node"].position.x, p["node"].position.z).distance_squared_to(at) < Vector2(q["node"].position.x, q["node"].position.z).distance_squared_to(at))
	for r in near.slice(0, 2):                          # two go and look, the rest keep their camp
		r["look"] = {"at": at, "t": LOOK_S, "left": 200.0}
	return not near.is_empty()


# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	if main == null:
		return
	clock += delta
	charge = minf(charge + delta * float(ScanKinds.WAYS[way()]["fill"]), float(ScanKinds.CHARGES))
	if kaia_key != "":
		kaia_t += delta
		if kaia_t >= KAIA_S:
			read(kaia_key, 1)
			kaia_key = ""
	for k in echoes.keys():
		var e: Dictionary = echoes[k]
		var age: float = clock - float(e["born"])
		if age > (MOVES_GONE if e.get("moves", false) else KEEP_S):
			echoes.erase(k)
		elif e.get("moves", false) and e["sharp"] and age > MOVES_S:
			e["sharp"] = false
			e["r"] = 14.0
			e["pos"] = _off(e)


## on screen in the land now
func live() -> Array:
	return echoes.values().filter(func(e): return clock >= float(e["show"]) and clock - float(e["show"]) < LIVE_S)


## on the chart
func charted() -> Array:
	return echoes.values().filter(func(e): return clock >= float(e["show"]))


## the planet's jumps
func shift(d: Vector2) -> void:
	for e in echoes.values():
		e["at"] += d
		e["pos"] += d
		e["spots"] = (e["spots"] as Array).map(func(s): return s + d)
	if last.has("at"):
		last["at"] += d


func save_state() -> Dictionary:
	return {"kind": kind, "chosen": chosen, "caches": caches.duplicate(true)}


func load_state(d) -> void:
	if not (d is Dictionary):
		return
	kind = ScanKinds.of(String(d.get("kind", kind)))["id"]
	chosen = bool(d.get("chosen", false))
	caches = (d.get("caches", {}) as Dictionary).duplicate(true)
