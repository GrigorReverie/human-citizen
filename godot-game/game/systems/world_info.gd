class_name WorldInfo
extends Node
## The map side of the world, ported from the old game's chart, scanner and world placement: points of interest and what
## he has found of them (pads known from the start, the rest by sight, scan or a clue's rough hint), stacks of crowded
## markers, the three scan modes (surface, air, life) and the focused scan, the radar, the weather chart, the town map
## with Guide me, outposts with their factions and territory, and mobile camps that move from day to day.
## Rules kept: clues are words and rough areas, never pins; a cave stays map-free until he has seen the mouth; big
## stations show from the start. The mobiGlas map and the Tactical window read poi_list(); drawing is the UI thread's.

const SIGHT := 32.0
const START_KNOWN_R := 60.0           # the pad area is handed to him on landing
const SCAN_RANGE := {"surface": 120.0, "air": 400.0, "life": 250.0}
const FOCUS := deg_to_rad(22.0)

var main: Node3D
var pois: Array = []                  # {id, name, kind, pos: Vector2, known, start, faction, mobile}
var factions := {}                    # name -> {color, home: Vector2, radius, group}
var camps: Array = []                 # {id, name, faction, base: Vector2, wander: float}
var last_scan := {}
var _day_seen := -1


func setup(m: Node3D) -> void:
	main = m
	var pl = m.get("place")
	var pad := Vector2(0, 0)
	_add("pad", "Halden pad", "outpost", pad, "Corrie Traders' Guild")
	_add("office", "Pad office", "building", Vector2(36.5, -31.0), "Corrie Traders' Guild")
	_add("board", "Job board", "service", Jobs.BOARD, "Corrie Traders' Guild")
	_add("shop", "Pad store", "service", Vector2(57.0, 6.0), "Corrie Traders' Guild")
	_add("crates", "Crate stack", "building", Vector2(-39.5, -11.5), "Locals")
	_add("fuel", "Fuel lines", "building", Vector2(-27.9, 27.4), "Locals")
	_add("south", "South edge", "view", Vector2(3.0, 44.5), "")
	if pl != null and pl.get("pond") != null:
		var pd = pl.pond
		_add("pond", "Seep pond", "water", pd.c, "")
	if m.has_method("_cave_lip") and pl != null and pl.get("cave_lip") != null:
		var cl: Vector3 = m._cave_lip()
		_add("cave", "Cave behind the red rock", "cave", Vector2(cl.x, cl.z), "")
	_add("wreck", "Old wreck", "ruin", Vector2(75.0, 18.0), "")
	factions = {
		"Corrie Traders' Guild": {"color": Color("b08a3a"), "home": Vector2(37.0, -33.0), "radius": 22.0, "group": "Corrie Traders' Guild"},
		"Locals": {"color": Color("8a6a3c"), "home": Vector2(-34.0, 0.0), "radius": 38.0, "group": "Locals"},
		"Union Watch": {"color": Color("5d7186"), "home": Vector2(0.0, 0.0), "radius": 48.0, "group": "Union Watch"},
		"Drifters": {"color": Color("5b5a4a"), "home": Vector2(-34.5, 20.0), "radius": 14.0, "group": "Drifters"},
		"Surveyors": {"color": Color("6b8a5a"), "home": Vector2(-120.0, 40.0), "radius": 25.0, "group": ""},
	}
	camps = [
		{"id": "survey", "name": "Surveyors' camp", "faction": "Surveyors", "base": Vector2(-120.0, 40.0), "wander": 24.0},
		{"id": "drift", "name": "Drifter camp", "faction": "Drifters", "base": Vector2(20.0, 80.0), "wander": 16.0},
	]
	for c in camps:
		_add("camp_" + c["id"], c["name"], "camp", c["base"], c["faction"], true)
	for p in pois:
		if (p["pos"] as Vector2).length() < START_KNOWN_R and p["kind"] != "cave":
			p["known"] = true
			p["start"] = true
	_move_camps()


func _add(id: String, nm: String, kind: String, pos: Vector2, faction: String, mobile := false) -> void:
	pois.append({"id": id, "name": nm, "kind": kind, "pos": pos, "known": false, "start": false, "faction": faction, "mobile": mobile})


func poi(id: String) -> Dictionary:
	for p in pois:
		if p["id"] == id:
			return p
	return {}


## who he knows of, at their place now
func poi_list(known_only := true) -> Array:
	return pois.filter(func(p): return p["known"] or not known_only)


func reveal(id: String) -> bool:
	var p := poi(id)
	if p.is_empty() or p["known"]:
		return false
	p["known"] = true
	return true


func reveal_near(at: Vector2, r: float) -> Array:
	var out := []
	for p in pois:
		if not p["known"] and (p["pos"] as Vector2).distance_to(at) < r:
			p["known"] = true
			out.append(p["name"])
	return out


# ------------------------------------------------------------------ mobile camps
func _move_camps() -> void:
	var day := int(main.systems.clock.days) if main.systems and main.systems.clock else 0
	if day == _day_seen:
		return
	_day_seen = day
	for c in camps:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(hash(c["id"])) + day * 977
		var pos: Vector2 = (c["base"] as Vector2) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * float(c["wander"])
		poi("camp_" + c["id"])["pos"] = pos
		if factions.has(c["faction"]):
			factions[c["faction"]]["home"] = pos if c["faction"] == "Surveyors" else factions[c["faction"]]["home"]


# ------------------------------------------------------------------ stacks (markers that crowd fold into one)
## points: [{pos: Vector2, name}] in metres; cell: how close counts as crowded (metres at this zoom)
static func fold(points: Array, cell: float) -> Array:
	var out := []
	for p in points:
		var hit: Dictionary = {}
		for g in out:
			if (g["pos"] as Vector2).distance_to(p["pos"]) < cell:
				hit = g
				break
		if hit.is_empty():
			out.append({"pos": p["pos"], "items": [p]})
		else:
			hit["items"].append(p)
			var c := Vector2.ZERO
			for it in hit["items"]:
				c += it["pos"]
			hit["pos"] = c / float(hit["items"].size())
	for g in out:
		g["stack"] = g["items"].size() > 1
	return out


# ------------------------------------------------------------------ the scanner
func scan(mode: String, at: Vector2, facing := Vector2.ZERO) -> Dictionary:
	var rng: float = SCAN_RANGE.get(mode, 120.0)
	var focused := facing != Vector2.ZERO
	if focused:
		rng *= 1.6
	var res := {"mode": mode, "focused": focused, "found": [], "text": ""}
	var sy: GameSystems = main.systems
	match mode:
		"surface":
			for p in pois:
				if p["kind"] in ["outpost", "building", "service", "view"]:
					continue
				var d: Vector2 = (p["pos"] as Vector2) - at
				if d.length() > rng or (focused and absf(facing.angle_to(d)) > FOCUS):
					continue
				if not p["known"]:
					p["known"] = true
				res["found"].append({"name": p["name"], "dist": d.length(), "kind": p["kind"]})
				sy.marks.add("ping", p["pos"], sy.now_hours(), "scanner", p["name"])
			res["text"] = "Surface scan: %d found." % res["found"].size() if not res["found"].is_empty() else "Surface scan: nothing within %d m." % int(rng)
		"life":
			var n := 0
			var intel = main.get("intel")
			if intel:
				n = intel.scan_from(at, rng)
				for b in intel.blips:
					sy.marks.add("ping", b["pos"], sy.now_hours(), "scanner", "life")
			res["found"] = [{"name": "life signs", "count": n}] if n > 0 else []
			res["text"] = "Life scan: %d contact%s." % [n, "" if n == 1 else "s"]
		"air":
			var wx = main.get("weather")
			if wx:
				var c := chart(at)
				res["found"] = [c]
				res["text"] = "Air scan: %s" % c["text"]
			else:
				res["text"] = "Air scan: still air."
	last_scan = res
	return res


# ------------------------------------------------------------------ radar
## contacts around a centre: people he cannot be sure of, watchers, the ship, known places; bearing from north in degrees
func radar(centre: Vector2, rng: float) -> Array:
	var out := []
	for p in main.people.everyone:
		if p.visible and p.mode == "world" and not main.people.squad.has(p):
			out.append(_contact(centre, Vector2(p.world_pos().x, p.world_pos().z), p.first, "person"))
	for w in main.get("watchers") if main.get("watchers") != null else []:
		out.append(_contact(centre, Vector2(w.global_position.x, w.global_position.z), w.name, "watcher"))
	if main.get("t20") != null:
		out.append(_contact(centre, main.t20.pos, "T-20", "ship"))
	for p in poi_list():
		out.append(_contact(centre, p["pos"], p["name"], "place"))
	return out.filter(func(c): return c["dist"] <= rng)


func _contact(centre: Vector2, pos: Vector2, nm: String, kind: String) -> Dictionary:
	var d := pos - centre
	return {"name": nm, "kind": kind, "dist": d.length(), "bearing": fposmod(rad_to_deg(atan2(d.x, -d.y)), 360.0), "pos": pos}


# ------------------------------------------------------------------ the weather chart
func chart(pos: Vector2) -> Dictionary:
	var wx = main.get("weather")
	if wx == null:
		return {"text": "No weather data.", "kind": "clear"}
	var c := {"kind": wx.kind, "wind": wx.wind_now, "rain": wx.cur["rain"], "dust": wx.cur["dust"], "fog": wx.cur["fog"], "storm": wx.cur["storm"],
		"sight": wx.sight_factor(), "text": wx.readout()}
	c["trend"] = ""
	if wx.front_on:
		var ahead: float = wx.front - pos.dot(wx.wind_dir)
		if ahead > 0.0:
			c["trend"] = "A front arrives in about %d s." % int(ahead / maxf(wx.wind_now, 2.0))
		else:
			c["trend"] = "The front has passed."
	elif wx.live:
		c["trend"] = "Changes about every %d s." % 60
	return c


# ------------------------------------------------------------------ the town map and Guide me
func town_list() -> Array:
	return poi_list().filter(func(p): return (p["pos"] as Vector2).length() < 110.0 and p["kind"] != "camp")


func guide_me(id: String) -> String:
	var p := poi(id)
	if p.is_empty() or not p["known"]:
		return "You do not know that place yet."
	var cap = main.captain
	if cap.mode != "world":
		return "Guide me works on foot, outside."
	cap.go_to("world", p["pos"], false)
	return "Guiding you to %s." % p["name"]


# ------------------------------------------------------------------ factions and territory
func standing(faction: String) -> float:
	var sum := 0.0
	var n := 0
	for p in main.people.pad:
		if p.group == faction:
			sum += p.tie
			n += 1
	return sum / float(n) if n > 0 else 0.0


func territory_at(pos: Vector2) -> String:
	var best := ""
	var bd := 1e9
	for k in factions:
		var f: Dictionary = factions[k]
		var d := pos.distance_to(f["home"])
		if d < float(f["radius"]) and d < bd:
			bd = d
			best = k
	return best


func hostile_ground(pos: Vector2) -> bool:
	var t := territory_at(pos)
	return t != "" and standing(t) <= -30.0


func _process(_dt: float) -> void:
	if Engine.get_process_frames() % 30 != 0:
		return
	var c: Vector3 = main.captain.global_position
	var wx = main.get("weather")
	var sight: float = SIGHT * (wx.sight_factor() if wx else 1.0)
	reveal_near(Vector2(c.x, c.z), sight)
	_move_camps()
