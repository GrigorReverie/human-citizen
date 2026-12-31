class_name TessalyWays
extends RefCounted
## What the road recipe and the wear on its ways have to know about the places of the charted land: where, what they are, who
## goes there, and since when they have been there. Another land brings a list like this one and nothing else.

const CHARTED := 8000.0               # places farther out than this are beyond the charted land: nobody goes there yet
const VALLEY := {
	"halden": {"at": Vector2(108, -30), "r": 90.0, "role": "town", "people": 60.0},
	"pool": {"at": ValleyMap.POOL, "r": 100.0, "role": "sight", "people": 9.0},          # water
	"cave": {"at": ValleyMap.CAVE + Vector2(-11, 8), "r": 0.0, "role": "cave"},
	"mesa": {"at": ValleyMap.MESA, "r": 130.0, "role": "sight"},
	"wreck": {"at": ValleyMap.WRECK, "r": 80.0, "role": "sight", "people": 0.0, "since": 3.0},      # it came down days ago: nobody has a habit of going there
	"clearing": {"at": ValleyMap.CLEARING, "r": 44.0, "role": "sight"},
	"arch": {"at": Vector2(-260, -380), "r": 24.0, "role": "sight", "people": 3.0},
	"balanced": {"at": Vector2(420, -330), "r": 24.0, "role": "sight"},
	"hoodoos": {"at": Vector2(140, -300), "r": 30.0, "role": "sight"},
}
const PEOPLE := {"water": 7.0, "wreck": 2.5}      # by kind, where WayUse.USUAL does not fit


static func places() -> Dictionary:
	var out := VALLEY.duplicate(true)
	for id in WideMap.PLACES:
		var e: Dictionary = WideMap.PLACES[id]
		if e["at"].length() < CHARTED:
			var d: Dictionary = e.duplicate(true)
			d["role"] = "town" if WideLand.BUILD.has(id) and WideLand.BUILD[id].has("gen") else ("cave" if e["kind"] == "cave" else "sight")
			if PEOPLE.has(e["kind"]) and d["role"] != "town":
				d["people"] = PEOPLE[e["kind"]]
			out[id] = d
	return out
