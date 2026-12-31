class_name WayUse
extends RefCounted
## How worn each way is, from who goes there. WayRecipe says what is joined to what; this says how much of it shows today:
## a way widens while people use it, breaks up into bits of track when they stop, and is gone after a while; to a place that
## has only just come up there is none yet, until somebody keeps going there. Knows nothing about Tessaly: any land's places
## and ways will do. (Grigor 12-31: "Paths should be forming up, expanding and retracting over time. Expanding with traffic
## and retracting if there's nobody going to them")
##
## places: id -> {"at", "role": as in WayRecipe, and if it differs from USUAL: "people": how many live there or come by in a day,
##   "since": days it had stood on day 1}
## ways: [{"a", "b", "k", "of": the town a way to a view belongs to, "wear": 0 gone .. 1 as wide as its kind .. MOST}]

const MOST := 1.3
const SEEN := 0.16                    # less than this and nobody could tell there was a way
const GROW := 0.22                    # how much of the wear a way still lacks it gets in a day,
const FADE := 0.12                    # and how much of what is too much it loses
const USUAL := {"town": 25.0, "sight": 5.0, "cave": 3.0, "camp": 4.0}       # people a day
const NEED := [36.0, 9.0, 6.0, 5.0] # people a day that keep each kind (Roads.KINDS) as wide as it was made
const TREAD := [0.0, 0.05, 0.08, 0.12]                                     # what going along all of it once adds, by kind

var places: Dictionary
var ways: Array
var _goal := []                       # wear each way is on its way to
var _day := -1                        # the day that was worked out for
var _at := -1.0                       # up to when it has all been worn (days)


func _init(places_: Dictionary, ways_: Array) -> void:
	places = places_
	ways = ways_


## as it all lies on this day if nothing out of the ordinary happened before
func settle(now: float) -> void:
	_plan(int(now))
	for i in ways.size():
		ways[i]["wear"] = _goal[i]
	_at = now


## time goes by (days, whole and parts). true = something looks different now
func to(now: float) -> bool:
	if _at < 0.0 or now < _at - 0.5:
		_at = now
	if now - _at < 1.0 / 24.0:
		return false
	var left := minf(now - _at, 40.0)
	_at = now
	if _day != int(now):
		_plan(int(now))
	for i in ways.size():
		var w: float = ways[i]["wear"]
		ways[i]["wear"] = _goal[i] + (w - _goal[i]) * pow(1.0 - (GROW if w < _goal[i] else FADE), left)
		if _goal[i] == 0.0 and ways[i]["wear"] < 0.02:
			ways[i]["wear"] = 0.0
	return true


## somebody went `part` of the length of way n (1 = all of it): himself, his squad, a truck
func tread(n: int, part: float) -> void:
	var w: Dictionary = ways[n]
	w["wear"] = maxf(w["wear"], minf(w["wear"] + TREAD[w["k"]] * part, 1.0))


## more or fewer people from now on (a camp breaks up: 0)
func people(id: String, n: float) -> void:
	places[id]["people"] = n
	_day = -1


## how many people have a reason to go there on this day
static func visits(id: String, p: Dictionary, day: int) -> float:
	var n: float = p.get("people", USUAL[p["role"]])
	# news takes a while, then a habit has to form
	n *= smoothstep(1.0, 2.0, (float(p.get("since", 9999.0)) + day) / WayRecipe.HABITS["settle"])
	if p["role"] == "town":
		return n
	# a place is talked about for some days, then for some days it is not
	var h := absi(hash(id))
	return n * (1.0 + 0.55 * sin(TAU * (day / (9.0 + h % 7) + (h / 7 % 100) * 0.01)))


## people a day on each of the ways
static func traffic(places_: Dictionary, ways_: Array, day: int) -> Array:
	var on := []
	on.resize(ways_.size())
	on.fill(0.0)
	var v := {}
	var next := {}                                  # place -> [[other end, metres, ways between them]]
	for id in places_:
		v[id] = visits(id, places_[id], day)
		next[id] = {}
	for i in ways_.size():
		var w: Dictionary = ways_[i]
		if w.get("of", "") != "":                     # up to the view: whoever lives there, now and then
			on[i] += v.get(w["of"], 0.0) * 0.12
			continue
		if not v.has(w["a"]) or not v.has(w["b"]) or w["a"] == w["b"]:
			continue
		if not next[w["a"]].has(w["b"]):
			var m: float = places_[w["a"]]["at"].distance_to(places_[w["b"]]["at"]) * [0.6, 0.8, 1.0, 1.05][w["k"]]
			next[w["a"]][w["b"]] = [m, []]
			next[w["b"]][w["a"]] = [m, []]
			if places_[w["a"]]["role"] != "town" and places_[w["b"]]["role"] != "town":
				var stroll := minf(v[w["a"]], v[w["b"]]) * 0.6     # who has seen the one goes on to the other
				next[w["a"]][w["b"]].append(stroll)
		(next[w["a"]][w["b"]][1] as Array).append(i)
		(next[w["b"]][w["a"]][1] as Array).append(i)
		on[i] += next[w["a"]][w["b"]][2] if next[w["a"]][w["b"]].size() > 2 else (next[w["b"]][w["a"]][2] if next[w["b"]][w["a"]].size() > 2 else 0.0)
	for id in places_:
		if v[id] <= 0.0:
			continue
		# out from here, the nearest first
		var far := {id: 0.0}
		var by := {}
		var done := {}
		var town: bool = places_[id]["role"] == "town"
		while true:
			var n := ""
			var least := INF
			for q in far:
				if not done.has(q) and far[q] < least:
					least = far[q]
					n = q
			if n == "":
				break
			done[n] = true
			if n != id and places_[n]["role"] == "town":
				var go: float = minf(v[id], v[n]) * exp(-least / 9000.0) * 0.5 if town else v[id]
				var q := n
				while q != id:
					for i in next[q][by[q]][1]:
						on[i] += go
					q = by[q]
				if not town:                                    # they all come from the nearest town
					break
			for o in next[n]:
				var c: float = least + next[n][o][0]
				if c < far.get(o, INF):
					far[o] = c
					by[o] = n
	return on


func _plan(day: int) -> void:
	_day = day
	_goal = []
	var on := traffic(places, ways, day)
	for i in ways.size():
		var g := minf(sqrt(on[i] / NEED[ways[i]["k"]]), MOST)
		if ways[i].get("old", false):       # part of the land itself (drawn into the ground): it stays as it is
			g = 1.0
		_goal.append(g if g > SEEN * 1.5 else 0.0)


func save_state() -> Dictionary:
	var d := {}
	for i in ways.size():
		d[_key(i)] = snappedf(ways[i]["wear"], 0.01)
	return {"at": _at, "wear": d}


func load_state(d) -> void:
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("wear")) != TYPE_DICTIONARY:
		return
	for i in ways.size():
		ways[i]["wear"] = clampf(float(d["wear"].get(_key(i), ways[i]["wear"])), 0.0, MOST)
	_at = float(d.get("at", _at))


func _key(i: int) -> String:
	var p: Vector2 = ways[i]["pts"][0] if ways[i].has("pts") else Vector2(i, 0)
	return "%s %s %d %d" % [ways[i]["a"], ways[i]["b"], roundi(p.x), roundi(p.y)]
