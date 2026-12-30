class_name JobPlaces
extends RefCounted
## What a job asks of the world's places, and nothing more (the same three calls as the library's V3Places, "Make the game
## modular" 12-30: find, at / name_of / spot, people). Reads V3World.PLACES, so a place added there can be sent to, and
## a place with people living in it can give jobs, without a line of job code.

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


## q: {kind: [...], min, max, calm, not: [ids]}; only inside the land he has charted
func find(q: Dictionary, from: Vector2) -> Array:
	var out := []
	for id in play.world.PLACES:
		var p: Dictionary = play.world.PLACES[id]
		var d: float = from.distance_to(p["at"])
		if (q.get("not", []) as Array).has(id) or not (q["kind"] as Array).has(p["kind"]) or d < float(q.get("min", 0)) or d > float(q.get("max", INF)):
			continue
		if not play.world.charted(p["at"]) or (q.get("calm", false) and V3Combat.CAMP.distance_to(p["at"]) < 220.0):
			continue
		out.append(id)
	return out


## who lives there and can be out and about: [[id, name, group]]
func people(id: String) -> Array:
	if id != "halden":
		return []
	return play.people.people.filter(func(pr): return not pr["folk"].has("bld")).map(func(pr): return [pr["id"], pr["name"], pr["group"]])


## a spot by name, INF if the place has none
func spot(id: String, what: String) -> Vector2:
	if id == "halden":
		match what:
			"board":
				return V3Jobs.BOARD
			"stack":
				return V3Cargo.STACK
	return Vector2.INF


## "north-east, about 2.1 km"
func way(from: Vector2, to: Vector2) -> String:
	var d := from.distance_to(to)
	var word: String = {"N": "north", "NE": "north-east", "E": "east", "SE": "south-east", "S": "south", "SW": "south-west", "W": "west", "NW": "north-west"}[V3World.dir_word(to - from)]
	return "%s, about %s" % [word, ("%.1f km" % (d / 1000.0)) if d >= 1000.0 else "%d m" % (roundi(d / 50.0) * 50)]
