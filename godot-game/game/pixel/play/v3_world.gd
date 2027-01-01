class_name V3World
extends Node
## G6 of the gameplay port: what he knows of the valley (Version 2's WorldInfo rules): places found by sight (each by
## its own size: the Anvil from far off, a cave only when he has seen its mouth), by the device's scan or the rover's
## ping; the land he has seen (fog of the map, 16 m cells); the hand scanner's life and focused scans; the radar;
## Guide me (a waypoint); and the field guide: creatures, plants and places written up the first time he meets them.
## Clues stay words (V3People); nothing here draws in the live view. The device map reads places() and seen_image().

const CELL := 16.0
const GW := int(ValleyMap.W / CELL)
const GD := int(ValleyMap.D / CELL)
## the wide land round the valley (Grow the map 12-29) has its own coarser fog: 48 m cells over its 24.6 km square
const WCELL := 48.0
const WN := int(WideMap.SPAN / WCELL)
const SEE_FOOT := 60.0               # land he has seen round him on foot (cells)
## how far each scan reaches, in metres (Grigor 12-30 18:47Z: "different ranges of scanning for the different types of
## scans"): on him very small, Kaia's beacon a little bigger, the rover medium, the rover with her mast up the biggest.
## A scan finds what its ring passes over and nothing further out. The ship's own reaches as far as the mast, never more.
const SCAN_R := 20.0                 # its whole ring fits across a phone held upright
const BEACON_R := 50.0
const ROVER_R := 250.0
const MAST_R := 600.0
const SHIP_R := 600.0
const LIFE_R := BEACON_R             # the hand scanner, for living things
## the narrow scans the way he faces (hand scanner, Kaia's own): longer than a round one, still short of the rover's
const FOCUS_R := 160.0
const SURVEY_R := 240.0
const FOCUS := deg_to_rad(22.0)
const ARRIVE := 25.0
const CITY_R := 900.0                 # a large city is about 2 km across

## id -> {name, kind, at, see (m from which he notices it on foot), start known}
var PLACES := {
	"pad": {"name": "Sennet pad", "kind": "pad", "at": ValleyMap.PAD, "see": 0.0, "start": true},
	"halden": {"name": "Halden Flats", "kind": "town", "at": Vector2(108, -30), "see": 0.0, "start": true},
	"pool": {"name": "Seep pool", "kind": "water", "at": ValleyMap.POOL, "see": 60.0},
	"cave": {"name": "Lowhollow", "kind": "cave", "at": PixelPlay.cave_mouth(), "see": 32.0},
	"mesa": {"name": "The Anvil", "kind": "view", "at": ValleyMap.MESA, "see": 420.0},
	"wreck": {"name": "Crashed hauler", "kind": "wreck", "at": ValleyMap.WRECK, "see": 160.0},
	"clearing": {"name": "Fernhollow clearing", "kind": "camp", "at": ValleyMap.CLEARING, "see": 90.0},
	"arch": {"name": "Widow's Gate", "kind": "view", "at": Vector2(-260, -380), "see": 260.0},
	"balanced": {"name": "Balanced rock", "kind": "view", "at": Vector2(420, -330), "see": 140.0},
	"hoodoos": {"name": "The Chimneys", "kind": "view", "at": Vector2(140, -300), "see": 140.0},
	"scour": {"name": "Scour camp", "kind": "hostile", "at": V3Combat.HOME, "see": 70.0},
}
const KIND_NAMES := {"pad": "Landing pad", "town": "Town", "water": "Water", "cave": "Cave", "view": "Landmark", "wreck": "Wreck", "camp": "Camp", "hostile": "Raider camp", "city": "Large city"}
## field guide entries (Wren): id -> [title, group, text]
const GUIDE := {
	"shalebuck": ["Shalebuck", "creature", "Oryx-sized grazers that keep to the creek flats in small herds. They let you come to about fifteen paces, then the whole herd goes at once."],
	"rustcrow": ["Rust crow", "creature", "Black birds with a copper sheen. Where they circle, something has died or something has crashed."],
	"pine": ["Tessaly pine", "plant", "Tall, dark, slow-growing. Its needles hold the night's cold well into the morning."],
	"birch": ["Pale birch", "plant", "Thin white trunks in the wetter ground up the creek. The bark peels in sheets you can write on."],
	"reed": ["Creek reed", "plant", "Grows thick where the creek slows. Where the reeds are, the water is fit to drink."],
	"cactus": ["Barrel cactus", "plant", "Squat and ribbed. Holds water, but the flesh is bitter and makes you sick if you are not careful."],
	"bramble": ["Redcap bramble", "plant", "A low bush with red berries round the forest edge. The roots underneath are the part worth eating."],
}

var main: Node3D
var play: Node
var known := {}                       # place id -> game hour found
## the planet's large cities (PlanetRecipe), known from the start: {id, name, kind, at (kept to today's numbers), ll, what, built}
var cities: Array = []
var _in_city := ""
var guide := {}                       # guide id -> game hour first met
var seen := PackedByteArray()
var seen_dirty := false
var seen_wide := PackedByteArray()
var pings: Array = []                 # {pos: Vector2, t, name}
var waypoint = null                   # Vector2 or null
var waypoint_name := ""
var last_scan := {}
## Grigor NOTE 12-24 04:58Z: a rover scan that reports something leaves a rough mark at the spot, on the map only (the
## live view stays clean): a dashed ring round roughly where it is, with what Kaia called it. It goes once the place
## itself is found. id -> {pos: Vector2 (off-centre on purpose), r: m, name}
var rough := {}


func rough_mark(id: String, at: Vector2, name: String) -> void:
	if known.has(id) or rough.has(id):
		return
	var h := absi(hash(id))
	var off := Vector2(float(h % 97) / 97.0 - 0.5, float((h / 97) % 89) / 89.0 - 0.5) * 120.0
	rough[id] = {"pos": at + off, "r": 110.0, "name": name}
var _rover_pinging := false
var _t := 0.0


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	seen.resize(GW * GD)
	seen.fill(0)
	seen_wide.resize(WN * WN)
	seen_wide.fill(0)
	if main.get("land") != null and main.land.on:
		PLACES.merge(WideMap.PLACES)
	for id in PLACES:
		PLACES[id] = (PLACES[id] as Dictionary).duplicate()      # (their spots move with the game's numbers, shift())
		if PLACES[id].get("start", false):
			known[id] = 0.0
	if main.ground.planet != null and main.ground.planet.origin != Vector2i.ZERO:      # a game that starts far from home
		shift(main.ground.planet.home_at())
	if main.ground.planet != null:
		for e in main.ground.planet.cities():
			cities.append({"id": "city_" + String(e["id"]), "name": e["name"], "kind": "city", "ll": e["at"], "what": e["what"], "built": e.get("built", false), "at": Vector2.ZERO})
		_place_cities()


## where the cities lie in today's numbers, each by the shortest way round
func _place_cities() -> void:
	for e in cities:
		e["at"] = main.ground.planet.here_of(e["ll"], _here())


## the game's x, z were moved by d (Planet's jumps, far from home): what is written down in them goes along
func shift(d: Vector2) -> void:
	for id in PLACES:
		PLACES[id]["at"] = (PLACES[id]["at"] as Vector2) + d
	for e in cities:
		e["at"] = (e["at"] as Vector2) + d
	for l in [pings, finds, scans, rough.values()]:
		for e in l:
			e["pos"] = (e["pos"] as Vector2) + d
	if waypoint != null:
		waypoint = (waypoint as Vector2) + d


func hours() -> float:
	return play.people.game_hours()


func _here() -> Vector2:
	if main.aloft.on:
		return Vector2(main.where().x, main.where().z)
	var t: Node3D = main.captain if main.captain.visible else main.rig.target
	return Vector2(t.global_position.x, t.global_position.z)


func _alt() -> float:
	var f = main.get("flight")
	return float(f.alt) if f != null and main.in_air() else 0.0


static func dir_word(d: Vector2) -> String:
	return ValleyMap.dir_word(d)          # north = screen up (world thread 12-21, ValleyMap.NORTH)


static func dist_word(d: float) -> String:
	return ("%.1f km" % (d / 1000.0)) if d >= 1000.0 else ("%d m" % int(d))


# ------------------------------------------------------------------ places
func find(id: String, how := "") -> bool:
	rough.erase(id)
	if known.has(id) or not PLACES.has(id):
		return false
	known[id] = hours()
	var p: Dictionary = PLACES[id]
	play.note("Found: %s%s" % [p["name"], (" (" + how + ")") if how != "" else ""])
	return true


func places() -> Array:
	var out := []
	var here := _here()
	for id in PLACES:
		var p: Dictionary = PLACES[id]
		if not charted(p["at"]):
			continue
		var d: Vector2 = p["at"] - here
		out.append({"id": id, "name": p["name"], "kind": p["kind"], "at": p["at"], "known": known.has(id),
			"line": "%s · %s · %s %s" % [p["name"], KIND_NAMES.get(p["kind"], p["kind"]), dist_word(d.length()), dir_word(d)]})
	for e in cities:
		var d: Vector2 = e["at"] - here
		out.append({"id": e["id"], "name": e["name"], "kind": "city", "at": e["at"], "known": true,
			"line": "%s · %s · %s %s" % [e["name"], KIND_NAMES["city"], dist_word(d.length()), dir_word(d)]})
	return out


## the city with this id, {} = none
func city(id: String) -> Dictionary:
	for e in cities:
		if e["id"] == id:
			return e
	return {}


## inside the land he has set the map to (YOU > Map size)
func charted(at: Vector2) -> bool:
	return main.get("land") == null or main.land.rect.has_point(at)


func describe(id: String) -> String:
	for p in places():
		if p["id"] == id:
			return p["line"]
	return ""


# ------------------------------------------------------------------ the land he has seen
func _mark_seen(c: Vector2, r: float) -> void:
	var i0 := int(floor((c.x - r - ValleyMap.X0) / CELL))
	var i1 := int(floor((c.x + r - ValleyMap.X0) / CELL))
	var j0 := int(floor((c.y - r - ValleyMap.Z0) / CELL))
	var j1 := int(floor((c.y + r - ValleyMap.Z0) / CELL))
	var r2 := (r / CELL) * (r / CELL)
	var ci := (c.x - ValleyMap.X0) / CELL
	var cj := (c.y - ValleyMap.Z0) / CELL
	for j in range(maxi(j0, 0), mini(j1, GD - 1) + 1):
		for i in range(maxi(i0, 0), mini(i1, GW - 1) + 1):
			var di := float(i) + 0.5 - ci
			var dj := float(j) + 0.5 - cj
			if di * di + dj * dj <= r2 and seen[j * GW + i] == 0:
				seen[j * GW + i] = 255
				seen_dirty = true
	# the wide land, a row at a time (always a cell or two, or a walk on foot would leave no mark in it)
	var wr := maxf(r / WCELL, 1.1)
	var wi := (c.x - WideMap.X0) / WCELL
	var wj := (c.y - WideMap.Z0) / WCELL
	for j in range(maxi(int(wj - wr), 0), mini(int(wj + wr), WN - 1) + 1):
		var dj := float(j) + 0.5 - wj
		var half := sqrt(maxf(wr * wr - dj * dj, 0.0))
		for i in range(maxi(ceili(wi - half - 0.5), 0), mini(floori(wi + half - 0.5), WN - 1) + 1):
			if seen_wide[j * WN + i] == 0:
				seen_wide[j * WN + i] = 255
				seen_dirty = true


func seen_at(p: Vector2) -> bool:
	var i := int(floor((p.x - ValleyMap.X0) / CELL))
	var j := int(floor((p.y - ValleyMap.Z0) / CELL))
	if i < 0 or j < 0 or i >= GW or j >= GD:
		var a := int(floor((p.x - WideMap.X0) / WCELL))
		var b := int(floor((p.y - WideMap.Z0) / WCELL))
		return a >= 0 and b >= 0 and a < WN and b < WN and seen_wide[b * WN + a] > 0
	return seen[j * GW + i] > 0


## the fog picture for the device map: L8, one pixel per 16 m cell, 255 = seen (x east, y south, from X0, Z0)
func seen_image() -> Image:
	return Image.create_from_data(GW, GD, false, Image.FORMAT_L8, seen)


func seen_wide_image() -> Image:
	return Image.create_from_data(WN, WN, false, Image.FORMAT_L8, seen_wide)


func seen_share() -> float:
	var n := 0
	for b in seen:
		if b > 0:
			n += 1
	return float(n) / float(seen.size())


# ------------------------------------------------------------------ scans
## how far the scan under his thumb reaches: what he sits in decides it, on foot it is his own small one
func scan_reach() -> float:
	var rv = main.get("rover")
	if rv != null and rv.aboard:
		return rv.ping_range()
	return SHIP_R if main.in_air() else SCAN_R


## the device's scan (or the ship's own, by_ship): places and land within its reach
func scan(by_ship := false) -> Dictionary:
	if not _signal():
		return {"text": V3Cave.NO_SIGNAL, "found": []}
	var here := _here()
	var reach := SHIP_R if by_ship else scan_reach()
	if by_ship and main.landed():
		here = Vector2(main._ship_at.x, main._ship_at.z)
	_mark_seen(here, reach)
	if main.has_method("scan_ring"):
		main.scan_ring(here, reach, 1.6 if reach < 100.0 else 4.0)
	var found := []
	for id in PLACES:
		var p: Dictionary = PLACES[id]
		var d: Vector2 = p["at"] - here
		if d.length() < reach:
			pings.append({"pos": p["at"], "t": hours(), "name": p["name"]})
			if not known.has(id):
				known[id] = hours()
				found.append("%s, %s %s" % [p["name"], dist_word(d.length()), dir_word(d)])
	if play.on("ore"):
		found.append_array(play.ore.scanned(here, reach))
	last_scan = {"mode": "surface", "found": found, "at": here, "r": reach, "t": hours()}
	var text := ("Scan: " + "; ".join(found)) if not found.is_empty() else "Scan: nothing new within %d m." % int(reach)
	last_scan["text"] = text
	return last_scan


## Kaia's beacon scan (Grigor NOTE 12-25 15:53Z): "put a beacon, then the beacon has the scan ping and then Kaia reports
## back anything that seems worth checking. The scan also reveals resources and things that can be of use on the chart
## for about 5 mins". Looks round the beacon for water, roots, scrap, usable things (crates, finds, fixes), people with
## guns and places; each goes on the chart as a small mark for FIND_S seconds. Returns {lines: [words], n: count}.
const FIND_S := 300.0
var finds: Array = []                 # {pos: Vector2, name, icon, until (ms)}
var scans: Array = []                 # {pos: Vector2, r, until (ms)}: the scanned circle, faint on the chart

func scan_from(at3: Vector3) -> Dictionary:
	var at := Vector2(at3.x, at3.z)
	if not _signal():
		return {"lines": [], "n": 0, "text": V3Cave.NO_SIGNAL}
	_mark_seen(at, BEACON_R)
	var until := Time.get_ticks_msec() + int(FIND_S * 1000.0)
	finds = finds.filter(func(e): return int(e["until"]) > Time.get_ticks_msec() and (e["pos"] as Vector2).distance_to(at) > BEACON_R)
	scans = scans.filter(func(e): return int(e["until"]) > Time.get_ticks_msec())
	scans.append({"pos": at, "r": BEACON_R, "until": until})
	var got := []                         # [pos, name, icon, worth (lower first)]
	# the land: nearest water, a patch of roots, scrap from the old crash
	var water = null
	var roots = null
	var step := 8.0
	var x := -BEACON_R
	while x <= BEACON_R:
		var z := -BEACON_R
		while z <= BEACON_R:
			var q := at + Vector2(x, z)
			if q.distance_to(at) <= BEACON_R:
				var k: Color = main.ground.kinds_at(q.x, q.y)
				if k.g > 0.06 and (water == null or q.distance_to(at) < (water as Vector2).distance_to(at)):
					water = q
				elif k.r > 0.5 and q.distance_to(at) > 10.0 and (roots == null or q.distance_to(at) < (roots as Vector2).distance_to(at)):
					roots = q
			z += step
		x += step
	if water != null:
		got.append([water, "water", "water", 2])
	if roots != null:
		got.append([roots, "roots to dig", "eat", 3])
	var deb_a := Vector2(260, -60)
	var deb_b := ValleyMap.WRECK - Vector2(48, 14)
	var tt := clampf((at - deb_a).dot(deb_b - deb_a) / (deb_b - deb_a).length_squared(), 0.3, 1.0)
	var dq := deb_a.lerp(deb_b, tt)
	if dq.distance_to(at) < BEACON_R:
		got.append([dq, "scrap", "bolt", 3])
	# usable things: what wears a mark (crates, finds, fixes, the job's things), not people or crew
	for m in play.markers():
		var key := String(m["key"])
		if key.begins_with("crew_") or key.begins_with("person_") or key.begins_with("kit_brask"):
			continue
		var mp: Vector3 = m["pos"]
		var m2 := Vector2(mp.x, mp.z)
		if m2.distance_to(at) > BEACON_R:
			continue
		var nm := String(m.get("name", m.get("title", "")))
		if nm == "":
			var its: Array = m.get("items", [])
			nm = String(its[0][0] if its[0] is Array else its[0].get("label", "")) if not its.is_empty() else "something"
		got.append([m2, nm.to_lower(), String(m.get("icon", "more")), 1])
	# animals (food, later): the nearest few
	var crt = main.get("critters")
	if crt != null:
		var na := 0
		var first = null
		for a in crt.animals:
			var ap: Vector3 = a["pos"]
			if Vector2(ap.x, ap.z).distance_to(at) < BEACON_R:
				na += 1
				if first == null or Vector2(ap.x, ap.z).distance_to(at) < (first as Vector2).distance_to(at):
					first = Vector2(ap.x, ap.z)
		if first != null:
			got.append([first, "animals" if na > 1 else "an animal", "eye", 2])
	# people with guns
	if play.get("combat") != null:
		for h in play.combat.hostiles():
			var hn: Node3D = h.get("node")
			if hn == null:
				continue
			var hp := Vector2(hn.global_position.x, hn.global_position.z)
			if hp.distance_to(at) < BEACON_R:
				got.append([hp, "people with guns", "combat", 0])
	# places he does not know yet (a rough idea only: they become rough rings)
	for id in PLACES:
		var pp: Dictionary = PLACES[id]
		if (pp["at"] as Vector2).distance_to(at) < BEACON_R and not known.has(id):
			rough_mark(id, pp["at"], String(pp["name"]) + "?")
			got.append([pp["at"], "something out %s" % dir_word(pp["at"] - at), "more", 4])
	got.sort_custom(func(a, b): return int(a[3]) < int(b[3]) or int(a[3]) == int(b[3]) and (a[0] as Vector2).distance_to(at) < (b[0] as Vector2).distance_to(at))
	var lines := []
	for g in got:
		var gp: Vector2 = g[0]
		finds.append({"pos": gp, "name": String(g[1]), "icon": String(g[2]), "until": until})
		var d := gp.distance_to(at)
		lines.append(String(g[1]) if d < 8.0 else "%s, %s %s" % [g[1], dist_word(d), dir_word(gp - at)])
	if play.on("ore"):
		var guns: int = got.filter(func(g): return int(g[3]) == 0).size()
		for o in play.ore.scanned(at, BEACON_R):       # (right after the people with guns)
			lines.insert(guns, o)
			guns += 1
	return {"lines": lines, "n": got.size()}


func live_finds() -> Array:
	var now := Time.get_ticks_msec()
	return finds.filter(func(e): return int(e["until"]) > now)


## the hand scanner (in the pack): life signs round him, or a long narrow surface scan the way he faces
func scan_life() -> Dictionary:
	if not _signal():
		return {"text": V3Cave.NO_SIGNAL}
	if play.kit.pack.count("scanner") <= 0:
		return {"text": "Needs the hand scanner. It is in the ship's gear locker."}
	var here := _here()
	var animals := 0
	var people := 0
	var cr = main.get("critters")
	if cr != null:
		for a in cr.animals:
			var ap: Vector3 = a["pos"]
			if Vector2(ap.x, ap.z).distance_to(here) < LIFE_R:
				animals += 1
	if main.folk != null:
		for e in main.folk.folk:
			if (e["node"] as Node3D).visible and (e["p"] as Vector2).distance_to(here) < LIFE_R:
				people += 1
	var bits := []
	if animals > 0:
		bits.append("%d animal%s" % [animals, "" if animals == 1 else "s"])
	if people > 0:
		bits.append("%d %s" % [people, "person" if people == 1 else "people"])
	last_scan = {"mode": "life", "animals": animals, "people": people, "at": here, "t": hours(),
		"text": ("Life scan: " + ", ".join(bits) + " within %d m." % int(LIFE_R)) if not bits.is_empty() else "Life scan: nothing living within %d m." % int(LIFE_R)}
	return last_scan


func scan_focus() -> Dictionary:
	if not _signal():
		return {"text": V3Cave.NO_SIGNAL}
	if play.kit.pack.count("scanner") <= 0:
		return {"text": "Needs the hand scanner. It is in the ship's gear locker."}
	var here := _here()
	var face: Vector2 = main.captain.facing
	var found := []
	for id in PLACES:
		var p: Dictionary = PLACES[id]
		var d: Vector2 = p["at"] - here
		if d.length() < FOCUS_R and absf(face.angle_to(d)) < FOCUS:
			pings.append({"pos": p["at"], "t": hours(), "name": p["name"]})
			if not known.has(id):
				known[id] = hours()
				found.append("%s, %s" % [p["name"], dist_word(d.length())])
	last_scan = {"mode": "focus", "found": found, "at": here, "t": hours(),
		"text": ("Focused scan: " + "; ".join(found)) if not found.is_empty() else "Focused scan: nothing new that way."}
	return last_scan


# ------------------------------------------------------------------ radar
## contacts round him: people, animals, his crew, the ship, the rover, known places; bearing from north in degrees
## under the rock (Lowhollow) the device has no signal: no scans, no radar, no waypoint line
func _signal() -> bool:
	return play.cave == null or play.cave.signal_ok()


func radar(rng := 300.0) -> Array:
	if not _signal():
		return []
	var c := _here()
	var out := []
	var add := func(pos: Vector2, nm: String, kind: String) -> void:
		var d := pos - c
		if d.length() <= rng:
			out.append({"name": nm, "kind": kind, "dist": d.length(), "bearing": ValleyMap.bearing(d), "pos": pos})
	for pr in play.people.people:
		if play.people.shown(pr):
			var p3: Vector3 = play.people.pos_of(pr)
			add.call(Vector2(p3.x, p3.z), pr["name"], "person")
	for n in play.crew.members():
		var nd: Node3D = play.crew.node_of(n)
		if nd and nd.visible:
			add.call(Vector2(nd.global_position.x, nd.global_position.z), n, "crew")
	var cr = main.get("critters")
	if cr != null:
		for h in cr.herds:
			add.call(h["centre"], "Shalebuck herd", "animal")
	if main.landed():
		add.call(Vector2(main._ship_at.x, main._ship_at.z), main.sk.title, "ship")
	for e in main.fleet.standing():
		add.call(Vector2(e[0].x, e[0].z), e[1].title, "ship")
	var r = main.get("rover")
	if r != null and not r.aboard:
		add.call(Vector2(r.global_position.x, r.global_position.z), "Rover", "rover")
	for id in known:
		add.call(PLACES[id]["at"], PLACES[id]["name"], "place")
	return out


# ------------------------------------------------------------------ guide me
func guide_me(id: String) -> String:
	if not _signal():
		return V3Cave.NO_SIGNAL
	var ct := city(id)
	if not ct.is_empty():
		waypoint = ct["at"]
		waypoint_name = ct["name"]
		return "Heading for %s, the %s: %s." % [waypoint_name, ct["what"], describe(id).get_slice(" · ", 2)]
	if not PLACES.has(id) or not known.has(id):
		return "You do not know that place yet."
	waypoint = PLACES[id]["at"]
	waypoint_name = PLACES[id]["name"]
	return "Heading for %s: %s." % [waypoint_name, describe(id).get_slice(" · ", 2)]


func waypoint_line() -> String:
	if waypoint == null:
		return ""
	if not _signal():
		return "%s · no signal" % waypoint_name
	var d: Vector2 = (waypoint as Vector2) - _here()
	return "%s · %s %s" % [waypoint_name, dist_word(d.length()), dir_word(d)]


# ------------------------------------------------------------------ field guide
func meet(id: String) -> void:
	if guide.has(id) or not GUIDE.has(id):
		return
	guide[id] = hours()
	play.note("Field guide: %s" % GUIDE[id][0])


func field_guide() -> Array:
	var out := []
	for id in GUIDE:
		if guide.has(id):
			out.append({"id": id, "title": GUIDE[id][0], "group": GUIDE[id][1], "text": GUIDE[id][2]})
	return out


# ------------------------------------------------------------------ per frame (twice a second)
func _process(delta: float) -> void:
	if main == null or play.people == null:
		return
	_t += delta
	_watch_rover()
	if _t < 0.5:
		return
	_t = 0.0
	var here := _here()
	var alt := minf(_alt(), 1200.0)          # (higher up the land gets smaller, not clearer)
	var on_foot: bool = main.captain.visible
	_mark_seen(here, SEE_FOOT + alt * 1.6)
	# places come into view, each by its own size; from the air everything shows further
	for id in PLACES:
		if known.has(id):
			continue
		var p: Dictionary = PLACES[id]
		var see: float = float(p["see"]) * (1.0 + alt / 60.0)
		if p["kind"] == "cave" and not on_foot:
			continue                         # a slot-canyon mouth in the butte is not seen from the air
		if (p["at"] as Vector2).distance_to(here) < see:
			if main.aloft == null or main.aloft.out_k < 0.5:      # (he sees nothing of it from inside, or in the dark)
				find(id)
	_near_city(here)
	if waypoint != null and here.distance_to(waypoint) < ARRIVE:
		if _in_city == "":                   # (a city has said so already)
			play.note("You are at %s." % waypoint_name)
		waypoint = null
	# pings fade after a day
	var now := hours()
	pings = pings.filter(func(e): return now - float(e["t"]) < 24.0)
	if on_foot:
		_meet_life(here)


func _meet_life(here: Vector2) -> void:
	var cr = main.get("critters")
	if cr != null:
		for a in cr.animals:
			var ap: Vector3 = a["pos"]
			if Vector2(ap.x, ap.z).distance_to(here) < 40.0:
				meet("shalebuck")
				break
		for b in cr.birds:
			if (b["centre"] as Vector2).distance_to(here) < 70.0:
				meet("rustcrow")
				break
	var k: Color = main.ground.kinds_at(here.x, here.y)
	if k.r > 0.5:
		meet("pine")
		if here.distance_to(ValleyMap.CLEARING) < 160.0:
			meet("birch")
	if k.r > 0.25 and here.distance_to(ValleyMap.CLEARING) < 80.0:
		meet("bramble")
	if k.g > 0.04:
		meet("reed")
	if here.distance_to(ValleyMap.PAD) > 150.0 and k.r < 0.1 and k.g < 0.02 and k.b < 0.3:
		meet("cactus")


func _watch_rover() -> void:
	var r = main.get("rover")
	if r == null:
		return
	var pinging: bool = float(r._ping_t) >= 0.0
	if _rover_pinging and not pinging:
		var c := Vector2(r.global_position.x, r.global_position.z)
		_mark_seen(c, r._ping_r)
		for id in PLACES:
			if (PLACES[id]["at"] as Vector2).distance_to(c) < r._ping_r:
				find(id, "rover ping")
	_rover_pinging = pinging


# ------------------------------------------------------------------ interface
func self_items() -> Array:
	var out := []
	if play.kit.pack.count("scanner") > 0 and main.captain.visible:
		out.append(["LIFE SCAN", "scan_life", false])
		out.append(["FOCUSED SCAN", "scan_focus", false])
	return out


func press(id: String) -> String:
	var a := id.split(":")
	match a[0]:
		"scan":
			var rv = main.get("rover")
			if rv != null and rv.aboard:          # in the rover, SCAN is the rover's scan: Kaia says what it found
				rv.scan()
				return ""
			return String(scan()["text"])
		"scan_ship": return String(scan(true)["text"])
		"scan_life": return String(scan_life()["text"])
		"scan_focus": return String(scan_focus()["text"])
		"guide": return guide_me(a[1] if a.size() > 1 else "")
		"guide_off":
			waypoint = null
			return "Waypoint cleared."
	return ""


func save_state() -> Dictionary:
	var packed := seen.compress(FileAccess.COMPRESSION_DEFLATE)
	var rs := {}
	for k in rough:
		rs[k] = [rough[k]["pos"].x, rough[k]["pos"].y, rough[k]["r"], rough[k]["name"]]
	return {"rough": rs, "known": known.duplicate(), "guide": guide.duplicate(), "seen": Marshalls.raw_to_base64(packed), "seen_n": seen.size(),
		"seen_wide": Marshalls.raw_to_base64(seen_wide.compress(FileAccess.COMPRESSION_DEFLATE)),
		"wp": [waypoint.x, waypoint.y, waypoint_name] if waypoint != null else []}


## what he finds where a city stands: until it is built that is plain ground, and the game says so
func _near_city(here: Vector2) -> void:
	if cities.is_empty():
		return
	_place_cities()
	for e in cities:
		var d := here.distance_to(e["at"])
		if _in_city == e["id"]:
			if d > CITY_R * 2.0:
				_in_city = ""
		elif d < CITY_R:
			_in_city = e["id"]
			play.note("You are at %s." % e["name"] if e["built"] else "This is where %s will stand. It isn't built yet, there is only the land." % e["name"])


func load_state(d) -> void:
	if not (d is Dictionary):
		return
	known = (d.get("known", known) as Dictionary).duplicate()
	rough = {}
	var rg = d.get("rough", {})
	if rg is Dictionary:
		for k in rg:
			var e = rg[k]
			if e is Array and e.size() >= 4:
				rough[k] = {"pos": Vector2(float(e[0]), float(e[1])), "r": float(e[2]), "name": String(e[3])}
	guide = (d.get("guide", {}) as Dictionary).duplicate()
	var s: String = d.get("seen", "")
	if s != "":
		var raw := Marshalls.base64_to_raw(s).decompress(int(d.get("seen_n", GW * GD)), FileAccess.COMPRESSION_DEFLATE)
		if raw.size() == GW * GD:
			seen = raw
			seen_dirty = true
	var sw: String = d.get("seen_wide", "")
	if sw != "":
		var rw := Marshalls.base64_to_raw(sw).decompress(WN * WN, FileAccess.COMPRESSION_DEFLATE)
		if rw.size() == WN * WN:
			seen_wide = rw
			seen_dirty = true
	# places known from the start that came with a newer map than his save
	for id in PLACES:
		if PLACES[id].get("start", false) and not known.has(id):
			known[id] = 0.0
	# Grigor 12-31: only the large cities are known, the rest is found. Saves from before that had four towns on the map
	# from the start (marked at hour 0): those he has never been near go back to unknown
	var home: Vector2 = main.ground.planet.home_at() if main.ground.planet != null else Vector2.ZERO
	for id in known.keys():
		if float(known[id]) == 0.0 and not (PLACES.get(id, {}) as Dictionary).get("start", false) and PLACES.has(id) and not seen_at(PLACES[id]["at"] - home):
			known.erase(id)
	var wp: Array = d.get("wp", [])
	if wp.size() == 3:
		waypoint = Vector2(float(wp[0]), float(wp[1]))
		waypoint_name = String(wp[2])
