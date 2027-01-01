class_name V3Ore
extends Node
## Ore in the land (Grigor 2027-01-01: "implement it after that into the game"): where it lies, what he knows of it, what he
## and the rover carry, and the ship turning it into spare parts. The cutting itself is V3Mine (pixel/play/v3_mine.gd).
##   - five resources: iron, copper, salt, crystal, scrap. Three grades of rock: 1 rough (pale, crumbly), 2 good (dense, brown),
##     3 pure (dark, glassy): richer is harder to cut and makes better parts
##   - small rocks (6 pieces, crystal 4), middle ones (12, crystal 9) and big ones (50 to 60). Before he knows a rock it
##     stands there as a plain boulder; a scan shows what is in it, and so does standing beside it. The rover's scan finds
##     only the big ones, but far out. Wreck pieces at the crash are salvage (scrap, a working part when cut cleanly)
##   - his pack holds 8 pieces and slows him, the rover's bed 80. Unloaded at his ship they become spares at once:
##     iron clamps, copper coils, salt batteries or coolant, crystal fuses, scrap patches or filters
## The same square of land always holds the same ore, wherever the planet's numbers stand (Planet.origin).
##
## For the scans (V3World, "Choose what to scan for"):
##   near(at, reach) -> [{id, at, ore, left, grade, big, known}]     everything still worth cutting, nearest first
##   reveal(id)                                                     it shows its real look from now on

const CH := 128.0
const PACK := 8
const BED := 80
const SHOW := 100.0                  # m round the view in which the rocks stand
const HIDE := 135.0
const BACK_H := 120.0                # game hours until a spent rock's place has something again
const REACH := 2.3                   # m from a rock's edge: near enough to cut by hand
const ROVER_REACH := 6.5
const SHIP_R := 15.0                 # m from her ramp's foot
const NAMES := {"iron": "Iron", "copper": "Copper", "salt": "Salt", "crystal": "Crystal", "scrap": "Scrap", "part": "Part"}
const GRADES := ["", "rough", "good", "pure"]
const COL := {"iron": Color("c2603f"), "copper": Color("5cb892"), "salt": Color("eee6d6"), "crystal": Color("b277d6"), "scrap": Color("8fa3b3"), "part": Color("f4ac3c")}
## pieces for one spare, and which spare (two = the one the shelf has fewer of)
const MAKES := {"iron": [6, ["clamp"]], "copper": [5, ["coil"]], "salt": [5, ["battery", "coolant"]], "crystal": [2, ["fuse"]],
	"scrap": [3, ["patch", "filter"]], "part": [1, ["coil", "filter", "battery", "clamp"]]}
const HOLDS := {"s": 6, "m": 12, "b": 60}
## the plain boulder that stands there until he knows better: [piece, width of its opaque part (m)]; the same one the ore's
## picture was drawn from (blender/pixel_ore/ore.py), at the same size
const PLAIN := {"iron_s": ["rock_cluster", 3.2, false], "iron_m": ["rock_cluster", 4.6, false], "iron_b": ["boulder_cracked", 6.2, false],
	"copper_s": ["split_rock", 3.0, false], "copper_m": ["split_rock", 4.4, false], "copper_b": ["boulder_cracked", 5.8, true],
	"crystal_s": ["rock_cleft", 3.0, false], "crystal_m": ["rock_cleft", 4.3, false],
	"salt_s": ["rock_cleft", 2.8, false], "salt_m": ["rock_cluster", 4.2, true], "salt_b": ["boulder_cracked", 5.6, true]}
const OWN_W := {"rock_cluster": 3.84, "boulder_cracked": 3.44, "split_rock": 3.12, "rock_cleft": 3.44}
## what each land has in it
const LANDS := {"": {"iron": 4.0, "copper": 3.0, "crystal": 1.4, "salt": 0.5}, "salt": {"salt": 6.0, "crystal": 1.2, "iron": 0.5},
	"canyon": {"copper": 5.0, "iron": 2.5, "crystal": 1.2}, "lava": {"iron": 4.0, "crystal": 3.0, "copper": 1.0},
	"snow": {"crystal": 3.0, "iron": 3.0, "salt": 1.0}, "coast": {"salt": 3.0, "iron": 2.0, "copper": 1.0},
	"high": {"copper": 3.0, "crystal": 2.5, "iron": 2.0}, "dunes": {"salt": 2.0, "iron": 2.0, "crystal": 1.0}}
## the first ones lie round Halden's pad, so there is something of each to try. [ore, size, grade, x, z, known from the start]
## (none on the way the parked rover drives off, (-70, 58) to (-104, -3), nor where the squad forms up round (-60, 40))
const FIRST := [["iron", "s", 1, -42.0, 22.0, true], ["copper", "m", 1, -72.0, -34.0, true], ["crystal", "s", 2, -120.0, 16.0, false],
	["salt", "s", 1, -40.0, -78.0, false], ["iron", "b", 2, -128.0, -22.0, false], ["copper", "b", 3, -150.0, 62.0, false],
	["salt", "b", 1, -262.0, -96.0, false], ["crystal", "m", 3, -196.0, 24.0, false], ["iron", "m", 3, -24.0, 92.0, false], ["salt", "m", 2, -228.0, -62.0, false]]
## what can still be cut off the crashed hauler: [piece, from ValleyMap.WRECK, mirrored, name] (as ValleyScatter sets them out)
const SALVAGE := [["wreck_pod", 38.0, -6.0, false, "Engine pod"], ["wreck_wing", -42.0, -15.0, false, "Broken wing"], ["wreck_cargo", 14.0, 24.0, false, "Cargo pod"],
	["wreck_plates", 33.0, 12.0, true, "Hull plates"], ["wreck_plates", -34.0, 4.0, false, "Hull plates"], ["wreck_tank", -27.0, 30.0, true, "Ruptured tank"]]

var main: Node3D
var play: Node
var touched := {}                     # id -> {left, known, gone (game hour), x, z}: all the save needs
var pack: Array = []                  # "iron2": ore and grade
var bed: Array = []
var stock := {}                       # "iron2" -> pieces in the ship, not yet made into anything
var rover_hp := 1.0                   # an exploding rock hurts her; his ship's ramp mends her
var _cells := {}                      # Vector2i (planet square) -> Array of rocks
var _by_id := {}
var _up := {}                         # id -> the rock, standing in the land now
var _dirty := false
var _t := 0.0
var _told := false
var _patch_said := false


func setup(m: Node3D, p: Node) -> void:
	main = m
	play = p
	name = "Ore"


func hours() -> float:
	return play.people.game_hours()


# ------------------------------------------------------------------ where it lies
func _origin() -> Vector2:
	return Vector2(main.ground.planet.origin) if main.ground.planet != null else Vector2.ZERO


## where a rock is in today's numbers
func at_of(d: Dictionary) -> Vector2:
	return (d["abs"] as Vector2) - _origin()


func pos3(d: Dictionary) -> Vector3:
	var p := at_of(d)
	return Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)


func land_of(x: float, z: float) -> String:
	if main.ground.planet_w(x, z) > 0.5:
		return String(main.ground.planet.land_at(x, z)["id"])
	if WideMap.in_valley(x, z):
		return "salt" if x < -215.0 and z < -40.0 else ""
	var t: float = main.ground.tint_at(x, z)
	return "salt" if t > 0.4 else "canyon" if t < -0.4 else ""


## dry, fairly level, off the roads and out of everybody's way
func _spot_ok(x: float, z: float, room: float) -> bool:
	var g = main.ground
	if g.planet_w(x, z) > 0.5:
		var w: Vector4 = g.planet.ground(x, z)
		if w.w > -0.4 or absf(w.y) + absf(w.z) > 0.42:
			return false
	else:
		if g.kinds_at(x, z).g > 0.02:
			return false
		var s := 3.0
		if absf(g.height_at(x + s, z) - g.height_at(x - s, z)) + absf(g.height_at(x, z + s) - g.height_at(x, z - s)) > 2.4:
			return false
	if WideMap.in_valley(x, z):
		if not main.scatter._ok(x, z, room):
			return false
	elif main.land != null and not main.land._clear(x, z, room + 6.0):
		return false
	if V3Combat.CAMP.distance_to(Vector2(x, z)) < 40.0 or ValleyMap.POOL.distance_to(Vector2(x, z)) < 24.0:
		return false
	if main.city != null and CityStreet.AT.distance_to(Vector2(x, z)) < 260.0:
		return false
	return true


func _new(id: String, ore: String, size: String, grade: int, abs_at: Vector2) -> Dictionary:
	var d := {"id": id, "ore": ore, "size": size, "grade": grade, "abs": abs_at, "big": size == "b", "known": false, "st": 0.0, "cr": [], "lab": -99.0, "set": false}
	d["full"] = (9 if size == "m" else 4) if ore == "crystal" else 50 if ore == "salt" and size == "b" else int(HOLDS.get(size, 4))
	d["left"] = d["full"]
	d["piece"] = "ore_%s_%s%d" % [ore, size, grade]
	var t: Dictionary = touched.get(id, {})
	if t.has("gone") and hours() - float(t["gone"]) > BACK_H and not d.has("wreck"):
		touched.erase(id)
		t = {}
	d["left"] = int(t.get("left", d["left"]))
	d["known"] = bool(t.get("known", false))
	if t.has("x"):
		d["abs"] = Vector2(float(t["x"]), float(t["z"]))
		d["set"] = true
	_by_id[id] = d
	return d


func _cell(k: Vector2i) -> Array:
	if _cells.has(k):
		return _cells[k]
	var out := []
	_cells[k] = out
	var o := _origin()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(k.x, k.y, 4127))
	var home := Vector2.ZERO
	for i in 4:
		var roll := rng.randf()
		var big := i == 0
		var p := Vector2(k.x + rng.randf_range(0.06, 0.94), k.y + rng.randf_range(0.06, 0.94)) * CH
		var gr := rng.randf()
		var pick := rng.randf()
		var mid := rng.randf() < 0.35
		if roll > (0.34 if big else 0.62):
			continue
		var h := p - o
		if h.distance_to(ValleyMap.WRECK) < 75.0 or h.distance_to(home) < 170.0 or not _spot_ok(h.x, h.y, 5.0 if big else 3.0):
			continue
		var tab: Dictionary = LANDS.get(land_of(h.x, h.y), LANDS[""])
		var ore := "iron"
		var sum := 0.0
		for n in tab:
			sum += tab[n] if not (big and n == "crystal") else 0.0
		pick *= sum
		for n in tab:
			if big and n == "crystal":
				continue
			pick -= tab[n]
			if pick <= 0.0:
				ore = n
				break
		# (the far lands are richer than the ground round Halden)
		var far := clampf(h.length() / 6000.0, 0.0, 1.0)
		var grade := 3 if gr < lerpf(0.10, 0.28, far) else 2 if gr < lerpf(0.45, 0.70, far) else 1
		out.append(_new("%d_%d_%d" % [k.x, k.y, i], ore, "b" if big else "m" if mid else "s", grade, p))
	return out


var _first: Array = []
func _firsts() -> Array:
	if _first.is_empty():
		for i in FIRST.size():
			var e: Array = FIRST[i]
			var at := Vector2(e[3], e[4])
			for r in 14:
				var hit := false
				for a in (1 if r == 0 else 8):
					var q := Vector2(e[3], e[4]) + Vector2.from_angle(a * TAU / 8.0) * r * 5.0
					if _spot_ok(q.x, q.y, 2.0):
						at = q
						hit = true
						break
				if hit:
					break
			var d := _new("first_%d" % i, e[0], e[1], e[2], at)
			if e[5]:
				d["known"] = true
			_first.append(d)
		for i in SALVAGE.size():
			var e: Array = SALVAGE[i]
			var d := _new("wreck_%d" % i, "scrap", "w", 0, ValleyMap.WRECK + Vector2(e[1], e[2]))
			d.merge({"wreck": true, "piece": e[0], "flip": e[3], "name": e[4], "set": true, "known": true}, true)
			if touched.has(d["id"]):
				d["left"] = int(touched[d["id"]].get("left", 4))
			_first.append(d)
	return _first


## every rock within reach of a spot (today's numbers), spent ones too
func _all(at: Vector2, reach: float) -> Array:
	var o := _origin()
	var out := []
	for d in _firsts():
		if at_of(d).distance_to(at) < reach:
			out.append(d)
	var a := (at + o - Vector2(reach, reach)) / CH
	var b := (at + o + Vector2(reach, reach)) / CH
	for j in range(floori(a.y), floori(b.y) + 1):
		for i in range(floori(a.x), floori(b.x) + 1):
			for d in _cell(Vector2i(i, j)):
				if at_of(d).distance_to(at) < reach:
					out.append(d)
	return out


func near(at: Vector2, reach: float) -> Array:
	var out := []
	for d in _all(at, reach):
		if int(d["left"]) > 0:
			out.append({"id": d["id"], "at": at_of(d), "ore": d["ore"], "left": d["left"], "grade": maxi(int(d["grade"]), 1), "big": d["big"], "known": d["known"]})
	out.sort_custom(func(p, q): return (p["at"] as Vector2).distance_squared_to(at) < (q["at"] as Vector2).distance_squared_to(at))
	return out


func reveal(id: String) -> void:
	var d: Dictionary = _by_id.get(id, {})
	if d.is_empty():
		return
	d["lab"] = Time.get_ticks_msec() / 1000.0
	if not d["known"]:
		d["known"] = true
		keep(d)
		_dirty = true


## what has changed about a rock goes into the save
func keep(d: Dictionary) -> void:
	var t := {"left": d["left"], "known": d["known"]}
	if d["set"] and not d.has("wreck"):
		t["x"] = snappedf(d["abs"].x, 0.01)
		t["z"] = snappedf(d["abs"].y, 0.01)
	if int(d["left"]) <= 0:
		t["gone"] = hours()
	touched[d["id"]] = t


## today's scans show ore too, each in its own reach. by: "" on foot or the beacon, "rover": only the big ones, but far.
## Returns what to say of it. (The choice of what to scan for will take this hook's place.)
func scanned(at: Vector2, reach: float, by := "") -> Array:
	var said := {}
	var first := {}
	for e in near(at, reach):
		if by == "rover" and not e["big"]:
			continue
		if _by_id[e["id"]].has("wreck"):
			continue
		reveal(e["id"])
		said[e["ore"]] = int(said.get(e["ore"], 0)) + 1
		if not first.has(e["ore"]):
			first[e["ore"]] = e
		if play.world != null:
			play.world.finds.append({"pos": e["at"], "name": "%s, %s" % [NAMES[e["ore"]].to_lower(), GRADES[e["grade"]]], "icon": "box", "until": Time.get_ticks_msec() + int(V3World.FIND_S * 1000.0)})
	var out := []
	for o in first:
		var v: Vector2 = first[o]["at"] - at
		out.append("%s%s, %s %s" % ["big " if first[o]["big"] else "", NAMES[o].to_lower(), V3World.dist_word(v.length()), V3World.dir_word(v)])
	return out


# ------------------------------------------------------------------ the rocks in the land
func _view() -> Vector2:
	var t: Node3D = main.captain if main.captain.visible else main.rig.target
	return Vector2(t.global_position.x, t.global_position.z)


func _process(delta: float) -> void:
	if main == null:
		return
	_t -= delta
	_ramp(delta)
	if _t <= 0.0:
		_t = 0.35
		_look()
	if _dirty:
		_redraw()


func _look() -> void:
	if main.aloft.on or main.in_air() and float(main.flight.alt) > 60.0:
		if not _up.is_empty() and main.in_air():
			_up.clear()
			_dirty = true
		return
	var c := _view()
	for id in _up.keys():
		if at_of(_up[id]).distance_to(c) > HIDE:
			_up.erase(id)
			_dirty = true
	for d in _all(c, SHOW):
		if not _up.has(d["id"]) and not d.has("wreck") and _set_down(d):
			_up[d["id"]] = d
			_dirty = true
	# beside it he sees what it is
	if main.captain.visible or main.rover != null and main.rover.aboard:
		for d in _up.values():
			if not d["known"] and int(d["left"]) > 0 and _edge(d, c) < (3.0 if main.captain.visible else 5.0):
				reveal(d["id"])


## a rock's first time in the land: it takes the nearest clear ground, among trees and stones that stand there already
func _set_down(d: Dictionary) -> bool:
	if d["set"]:
		return true
	var p := at_of(d)
	if play.on("props") and play.props._more or not main.pieces.chunks.has(Vector2i(floori(p.x / CH), floori(p.y / CH))):
		return false                          # the land round it is still being set out
	var room := width(d) * 0.5 + 0.5
	for r in 9:
		for a in (1 if r == 0 else 6 + r):
			var q := p + Vector2.from_angle(a * TAU / (6.0 + r) + r) * r * 2.5
			if _free(q, room) and (r == 0 or _spot_ok(q.x, q.y, 1.0)):
				d["abs"] = q + _origin()
				d["set"] = true
				return true
	d["set"] = true
	d["left"] = 0                            # no room at all: nothing here
	return false


func _free(q: Vector2, room: float) -> bool:
	var p3 := Vector3(q.x, main.ground.height_at(q.x, q.y), q.y)
	for o in [Vector3.ZERO, Vector3(room, 0, 0), Vector3(-room, 0, 0), Vector3(0, 0, room), Vector3(0, 0, -room)]:
		if main._solid(p3 + o):
			return false
	if Vector2(main.captain.position.x, main.captain.position.z).distance_to(q) < room + 2.0:
		return false
	if main.rover != null and Vector2(main.rover.position.x, main.rover.position.z).distance_to(q) < room + 5.0:
		return false
	if main.landed() and Vector2(main._ship_at.x, main._ship_at.z).distance_to(q) < main.sk.near + 8.0:
		return false
	# (what stands between it and the eye would hide the cut)
	for e in play.props.near(q + Vector2(-2.2, 2.2), room + 5.0):
		if e["cls"] != "brush" and (e["pos"] as Vector2).distance_to(q) < float(e["r"]) + room + 0.4:
			return false
		if e["cls"] == "trunk" and (e["pos"] as Vector2).distance_to(q + Vector2(-2.6, 2.6)) < 3.4:
			return false
	return true


func piece_w(id: String) -> float:
	var d: Dictionary = main.pieces.piece(id)
	return float(d["rect"][2]) * float(d["m_per_px"]) if not d.is_empty() else 3.0


func width(d: Dictionary) -> float:
	return piece_w(d["piece"])


## metres from a spot to the rock's edge
func _edge(d: Dictionary, c: Vector2) -> float:
	return at_of(d).distance_to(c) - width(d) * 0.42


func _redraw() -> void:
	_dirty = false
	var pc = main.pieces
	pc.drop_chunk("ore")
	if _up.is_empty():
		return
	pc.begin_chunk("ore")
	for d in _up.values():
		var p := pos3(d)
		if int(d["left"]) <= 0:
			if touched.has(d["id"]):
				pc.add("rubble_pile", p, width(d) / 3.2 * 0.62, hash(d["id"]) % 2 == 0)
		elif d["known"]:
			pc.add(d["piece"], p)
		else:
			var e: Array = PLAIN["%s_%s" % [d["ore"], d["size"]]]
			pc.add(e[0], p, float(e[1]) / float(OWN_W[e[0]]), e[2])
	pc.end_chunk()


func changed() -> void:
	_dirty = true


# ------------------------------------------------------------------ carrying
func pack_room() -> int:
	return PACK - pack.size()


func bed_room() -> int:
	return BED - bed.size()


func rover_by() -> bool:
	var rv = main.get("rover")
	return rv != null and rv.visible and not rv.aboard and main.captain.visible and _view().distance_to(Vector2(rv.position.x, rv.position.z)) < 9.0


## one piece goes where there is room: into the rover's bed when she cuts or stands by, else his pack. "" = nowhere
func store(what: String, by_rover: bool) -> String:
	if (by_rover or rover_by()) and bed_room() > 0:
		bed.append(what)
		return "bed"
	if not by_rover and pack_room() > 0:
		pack.append(what)
		return "pack"
	return ""


func room(by_rover: bool) -> int:
	return bed_room() if by_rover else pack_room() + (bed_room() if rover_by() else 0)


## a full pack slows him to six tenths of his pace, a full bed the rover by a quarter; so does a blast she took
func speed_factor() -> float:
	return 1.0 - 0.4 * float(pack.size()) / PACK


func can_run() -> bool:
	return pack.size() < PACK


func rover_factor() -> float:
	return (1.0 - 0.25 * float(bed.size()) / BED) * lerpf(0.55, 1.0, clampf(rover_hp, 0.0, 1.0))


# ------------------------------------------------------------------ at his ship
func at_ship() -> bool:
	if not main._parked or main.aloft.on:
		return false
	var rv = main.get("rover")
	var r: Vector3 = play.kit.ramp()
	if rv != null and rv.aboard:
		return Vector2(rv.position.x, rv.position.z).distance_to(Vector2(r.x, r.z)) < SHIP_R + 6.0
	return play.kit.brask_near()


func _rover_at_ship() -> bool:
	var rv = main.get("rover")
	if rv == null or not main._parked:
		return false
	var r: Vector3 = play.kit.ramp()
	return main.in_ship(rv.position) != "" or Vector2(rv.position.x, rv.position.z).distance_to(Vector2(r.x, r.z)) < SHIP_R + 6.0


func _ramp(delta: float) -> void:
	if rover_hp < 1.0 and _rover_at_ship():
		if not _patch_said:
			_patch_said = true
			play.note("Tomas sets to the rover's dents.")
		rover_hp = minf(1.0, rover_hp + delta * 0.08)
	elif rover_hp >= 1.0:
		_patch_said = false


## what would come off him (and the rover beside her) at the ship
func to_unload() -> int:
	return pack.size() + (bed.size() if _rover_at_ship() else 0)


func count(ore: String) -> int:
	var n := 0
	for g in 4:
		n += int(stock.get("%s%d" % [ore, g], 0))
	return n


func can_make() -> bool:
	for o in MAKES:
		if count(o) >= int(MAKES[o][0]) and not _spare_for(o) == "":
			return true
	return false


## the spare this ore becomes next: of two, the one the shelf has fewer of. "" = no room on it
func _spare_for(ore: String) -> String:
	var sh: Items.Store = play.kit.brask.supplies
	var best := ""
	for id in MAKES[ore][1]:
		if sh.room_for(id) > 0 and (best == "" or sh.count(id) < sh.count(best)):
			best = id
	return best


func unload() -> String:
	var n := to_unload()
	var from := pack.duplicate()
	pack.clear()
	if _rover_at_ship():
		from.append_array(bed)
		bed.clear()
	for w in from:
		stock[w] = int(stock.get(w, 0)) + 1
	var made := make()
	var t := "%d piece%s aboard. " % [n, "" if n == 1 else "s"] if n > 0 else ""
	if not made.is_empty():
		var bits := []
		for id in made:
			bits.append("%d %s" % [made[id], Items.name_of(id).to_lower()])
		t += "The workbench makes " + ", ".join(bits) + "."
	elif MAKES.keys().any(func(o): return count(o) >= int(MAKES[o][0])):
		t += "The spares shelf is full: the ore waits."
	elif n > 0:
		t += "Not enough for a part yet: " + stock_line() + "."
	return t


## the workbench: as many spares as the ore gives and the shelf takes, the best ore first
func make() -> Dictionary:
	var made := {}
	for o in MAKES:
		var need: int = MAKES[o][0]
		while count(o) >= need:
			var id := _spare_for(o)
			if id == "":
				break
			var left := need
			var sum := 0
			for g in [3, 2, 1, 0]:
				var k := "%s%d" % [o, g]
				var n := mini(left, int(stock.get(k, 0)))
				if n > 0:
					stock[k] = int(stock[k]) - n
					if stock[k] <= 0:
						stock.erase(k)
					left -= n
					sum += n * g
			var q := clampi(roundi(float(sum) / need) - 1, 0, 2)
			if play.wear != null and play.wear.has_method("stock"):
				play.wear.stock(id, 1, q)
			else:
				play.kit.brask.supplies.add(id, 1)
			made[id] = int(made.get(id, 0)) + 1
	return made


func held_line(list: Array) -> String:
	var n := {}
	for w in list:
		var o := String(w).trim_suffix(String(w).right(1))
		n[o] = int(n.get(o, 0)) + 1
	var bits := []
	for o in n:
		bits.append("%d %s" % [n[o], NAMES[o].to_lower()])
	return ", ".join(bits)


func stock_line() -> String:
	var bits := []
	for o in MAKES:
		var n := count(o)
		if n > 0:
			bits.append("%s %d of %d" % [NAMES[o].to_lower(), n, MAKES[o][0]])
	return ", ".join(bits)


# ------------------------------------------------------------------ what he can press
func title(d: Dictionary) -> String:
	if d.has("wreck"):
		return d["name"]
	return "%s %s · %d left" % [GRADES[d["grade"]].capitalize(), NAMES[d["ore"]].to_lower(), d["left"]]


## the rock he (or the rover) could cut now, {} = none
func in_reach() -> Dictionary:
	var rv = main.get("rover")
	var riding: bool = rv != null and rv.aboard
	if not riding and not main.captain.visible or main.in_air() or main.aloft.on:
		return {}
	var c := Vector2(rv.position.x, rv.position.z) if riding else _view()
	var best := {}
	var bd := ROVER_REACH if riding else REACH
	for d in (_up.values() + _first.filter(func(e): return e.has("wreck"))):
		if int(d["left"]) <= 0 or riding and d.has("wreck"):
			continue
		var e := _edge(d, c)
		if e < bd:
			bd = e
			best = d
	return best


func markers() -> Array:
	var d := in_reach()
	if d.is_empty() or play.mine.on:
		return []
	return [{"title": title(d), "key": "ore_rock", "pos": pos3(d) + Vector3(0, minf(width(d) * 0.55, 2.6), 0), "icon": "wrench" if d.has("wreck") else "pick", "r": width(d) * 0.5 + REACH + 0.6,
		"items": [["SALVAGE" if d.has("wreck") else "CUT", "ore_cut", true]]}]


## at the ship's marker and on his own ring
func ship_items() -> Array:
	var n := to_unload()
	if n > 0:
		return [["UNLOAD ORE · %d" % n, "ore_unload", false]]
	return [["MAKE SPARES", "ore_unload", false]] if can_make() else []


func self_items() -> Array:
	return [["DROP THE ORE · %d" % pack.size(), "ore_drop", false]] if not pack.is_empty() else []


## the thumb's buttons (valley_main.ui_actions)
func actions() -> Array:
	var out := []
	if play.mine.on:
		return out
	var rv = main.get("rover")
	var riding: bool = rv != null and rv.aboard
	var d := in_reach()
	if not d.is_empty() and (not riding or absf(rv.speed) < 0.6 and rv.auto_to == null):
		out.append({"id": "p:ore_cut", "label": "Salvage" if d.has("wreck") else "Mine", "icon": "wrench" if d.has("wreck") else "pick", "main": not riding})
	if at_ship() and (to_unload() > 0):
		out.append({"id": "p:ore_unload", "label": "Unload", "icon": "crate"})
	return out


func press(id: String) -> String:
	match id:
		"ore_cut":
			var d := in_reach()
			if d.is_empty():
				return ""
			var riding: bool = main.rover != null and main.rover.aboard
			if room(riding) < (5 if d.has("wreck") else 1):
				return "You need room for five pieces." if d.has("wreck") and room(riding) > 0 else "%s is full. Take it to the ship." % ("The rover's bed" if riding else "Your pack")
			return play.mine.begin(d, riding)
		"ore_unload":
			return unload() if at_ship() else ""
		"ore_bed":
			return "In the rover's bed: " + held_line(bed) + "."
		"ore_drop":
			pack.clear()
			return "You empty the pack."
	return ""


# ------------------------------------------------------------------ the save
func save_state() -> Dictionary:
	return {"touched": touched, "pack": pack, "bed": bed, "stock": stock, "rover_hp": rover_hp}


func load_state(d) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	touched = Dictionary(d.get("touched", {})).duplicate(true)
	pack = Array(d.get("pack", [])).duplicate()
	bed = Array(d.get("bed", [])).duplicate()
	stock = Dictionary(d.get("stock", {})).duplicate()
	rover_hp = float(d.get("rover_hp", 1.0))
	_cells.clear()
	_by_id.clear()
	_first.clear()
	_up.clear()
	_dirty = true
