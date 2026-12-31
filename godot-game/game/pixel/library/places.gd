class_name V3Places
extends RefCounted
## Every place in the world, however it came about: Halden, the places drawn by hand (WideLand.BUILD) and the generated ones
## (TownGen). Whatever needs a place asks here and never names one: a job, a story, somebody with an errand.
##   find(query, from)   ids that fit, nearest first     at, name_of
##   people(id)          who lives there                 spot(id, what)   where in it something is

var main: Node3D
var play: Node


func _init(m: Node3D, p: Node) -> void:
	main = m
	play = p


func has(id: String) -> bool:
	return play.world.PLACES.has(id)


func at(id: String) -> Vector2:
	return play.world.PLACES[id]["at"]


func name_of(id: String) -> String:
	return play.world.PLACES[id]["name"]


## the planet all this stands on: its people come from there and wear its clothes (FolkLooks)
func planet() -> String:
	return "tessaly"


## q, all of it optional: {kind: [...], min, max: metres, calm: not beside the Scour, not: [ids], people: somebody lives there,
## has: an item that stands there ("it_sawmill", or a list of them), pur: what it lives from}; only inside the land he has charted
func find(q: Dictionary, from: Vector2) -> Array:
	var out := []
	for id in play.world.PLACES:
		var p: Dictionary = play.world.PLACES[id]
		var d: float = from.distance_to(p["at"])
		if (q.get("not", []) as Array).has(id) or q.has("kind") and not (q["kind"] as Array).has(p["kind"]) or d < float(q.get("min", 0)) or d > float(q.get("max", INF)):
			continue
		if not play.world.charted(p["at"]) or (q.get("calm", false) and V3Combat.CAMP.distance_to(p["at"]) < 220.0):
			continue
		if q.get("people", false) and people(id).is_empty() or q.has("pur") and made(id).get("pur", "") != q["pur"]:
			continue
		if q.has("has") and not (q["has"] if q["has"] is Array else [q["has"]]).all(func(i): return not item(id, i).is_empty()):
			continue
		out.append([d, id])
	out.sort()
	return out.map(func(e): return e[1])


## the recipe behind a generated place, {} for any other
func made(id: String) -> Dictionary:
	return main.land.made(id) if main.get("land") != null else {}


## the first item of a place whose name begins so: [id, x, z, ...] from its middle, [] = none
func item(id: String, begins: String) -> Array:
	if main.get("land") == null or not WideLand.BUILD.has(id):
		return []
	for e in main.land.parts(id):
		if String(e[0]).begins_with(begins):
			return e
	return []


## who lives there and can be out and about: [[id, name, group, role]]
func people(id: String) -> Array:
	if id != "halden":
		return PlaceFolk.world().get(id, []).map(func(e): return [e["id"], e["name"], e["group"], e["role"]])
	return play.people.people.filter(func(pr): return not pr.has("place") and not pr["folk"].has("bld")).map(func(pr): return [pr["id"], pr["name"], pr["group"], pr["role"]])


## the items a named spot is found by, best first
const SPOTS := {"board": ["mkt_notice"], "stack": ["pad_netting", "pd2_pallets", "it_planks"], "fire": ["yd_cooker", "camp_fire", "cmp_stove", "gnd_firering"],
	"store": ["town_store"], "seat": ["st_bench", "for_logbench", "cmp_chair", "trl_seat"], "water": ["it_well", "st_tap", "it_trough"], "gate": ["it_gate", "trl_distpost"]}


## open ground at a spot by name ("pad" = the middle of the landing field), INF if the place has none
var _spots := {}                   # found once each, while the place stands
func spot(id: String, what: String) -> Vector2:
	var k := id + ":" + what
	if _spots.has(k):
		return _spots[k]
	var p := _spot(id, what)
	if id != "halden" and main.get("land") != null and main.land._up.has(id):
		_spots[k] = p
	return p


func _spot(id: String, what: String) -> Vector2:
	if id == "halden":
		match what:
			"board":
				return V3Jobs.BOARD
			"stack":
				return V3Cargo.STACK
			"pad":
				return Vector2.ZERO
		return Vector2.INF
	if what == "pad":
		return at(id) + made(id)["pad"] if not made(id).is_empty() else Vector2.INF
	for i in SPOTS.get(what, [what]):
		var e := item(id, i)
		if e.is_empty():
			continue
		var fm: Array = main.pieces.piece(e[0]).get("footprint_m", [])
		return PlaceFolk.beside(main, at(id) + Vector2(e[1], e[2]), 0.5 + (float(fm[1]) * 0.5 if fm.size() == 2 else 0.4))
	return Vector2.INF


## "north-east, about 2.1 km"
func way(from: Vector2, to: Vector2) -> String:
	var d := from.distance_to(to)
	var word: String = {"N": "north", "NE": "north-east", "E": "east", "SE": "south-east", "S": "south", "SW": "south-west", "W": "west", "NW": "north-west"}[V3World.dir_word(to - from)]
	return "%s, about %s" % [word, ("%.1f km" % (d / 1000.0)) if d >= 1000.0 else "%d m" % (roundi(d / 50.0) * 50)]
