class_name WayRecipe
extends RefCounted
## Decides which places of a land are joined, and by what kind of way (Roads.KINDS). It knows nothing about Tessaly: give
## it the places, how hard the ground is, and the land's own habits, and it gives back the list of ways with the reason
## for each. PathPlan and RoadPlan then find where they run. (Grigor 12-31: "a logic that is reusable for future locations
## and future planets")
##
## The rules, in the order they are applied:
##   1  towns trade: all of them hang together by main roads, the easiest ones first
##   2  a second main road is worn where the way round is much longer than going straight
##   3  what lies too far to walk to gets a back road, from the nearest place wheels can reach already
##   4  what lies within a walk gets a path, or a walking path when it is only a stroll between two sights; to a cave it is
##      always a path, wheels stop before it
##   5  neighbours join up where the way round is silly: a back road when it is far, a path when it is a long walk, a
##      walking path when it is a short one
##   6  a camp moves on one day: one way out to it, from whatever stays, and nothing else ever leads by way of it
##   7  a place that has only just come up is no reason for a way: like a camp it gets the one that would form in time, marked
##      "new", and no other way counts on it (HABITS.settle)
## How much of each way shows, and how that changes with who goes there, is WayUse's.
## When a place moves (moved()): roads that pass through the old spot stay, and it is a crossroads now; what led only there
## grows over; the new spot is joined by the same rules as any other.
## Lookouts by a town and ties to a way that is older than all this are left to whoever knows the ground (tools/bake_paths.gd).

const MAIN := 0
const BACK := 1
const PATH := 2
const FOOT := 3

## how people get about in a land; another land or planet changes what is different there and keeps the rest
const HABITS := {
	"walk": 900.0,          # m, farther than this nobody goes on foot for no reason
	"stroll": 450.0,        # m, up to here one line of steps is enough
	"round_main": 1.7,      # how much longer the way round may be before the towns wear a second road
	"round_back": 2.4,
	"round_foot": 1.5,
	"far_back": 4200.0,     # m, no back road closes a gap wider than this
	"wheels": true,         # false: a land where nothing drives, everything goes on foot or by air
	"settle": 40.0,         # days a place has to stand before a way to it is a habit
	"lookouts": 2,          # worn paths up to a view, for each town
}
## lands of other kinds, to start from
const LANDS := {
	"desert": {},
	"mountains": {"walk": 700.0, "round_main": 2.6, "round_back": 3.2, "far_back": 2600.0, "lookouts": 3},      # few roads, they all go round
	"farmland": {"walk": 600.0, "round_main": 1.35, "round_back": 1.6, "round_foot": 1.3, "lookouts": 1},       # a net
	"jungle": {"walk": 1500.0, "round_main": 3.0, "round_back": 3.5, "far_back": 1800.0, "lookouts": 1},        # wheels are rare, feet go far
	"airless": {"walk": 350.0, "stroll": 150.0, "round_foot": 3.0, "lookouts": 0},                              # nobody walks where he need not
	"islands": {"wheels": false, "walk": 2500.0},
}


## places: id -> {"at": Vector2, "role": "town" | "sight" | "cave" | "camp", "since": days it has stood (left out: always)}, hard(p) -> what a metre costs there on top of 1 (0 =
## open ground), habits: what differs from HABITS, laid: ways that are there already ({a, b, k}), which stay whatever comes
## later. Gives the new ones: [{a, b, k, why}]
static func ways(places: Dictionary, hard := Callable(), habits := {}, laid := []) -> Array:
	var way: Dictionary = HABITS.merged(habits, true)
	var camps := places.keys().filter(func(id): return places[id]["role"] == "camp" or places[id]["role"] != "town" and _young(places[id], way))
	if not camps.is_empty():
		return _with_camps(places, camps, hard, way, laid)
	var ids := places.keys()
	ids.sort()                                     # the same land always gets the same ways
	var cost := {}
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			cost[[ids[i], ids[j]]] = _hard_going(places[ids[i]]["at"], places[ids[j]]["at"], hard)
	var out := laid.duplicate()
	var wheels := {}                               # places wheels can reach
	var towns := ids.filter(func(id): return places[id]["role"] == "town")
	var all_joined := {}
	if ids.is_empty():
		return out
	var first: String = towns[0] if not towns.is_empty() else ids[0]
	_join(first, laid, all_joined, wheels, true)
	# 1
	while towns.any(func(id): return not all_joined.has(id)):
		var e := _next(all_joined, towns, cost)
		out.append({"a": e[0], "b": e[1], "k": MAIN if way["wheels"] else PATH, "why": "towns trade"})
		_join(e[1], laid, all_joined, wheels, true)
	# 2
	_rounds(out, places, towns, cost, way["round_main"], func(_a, _b, _m): return MAIN if way["wheels"] else PATH, INF)
	# 3 and 4
	while all_joined.size() < ids.size():
		var near := _next(all_joined, ids, cost)
		var id: String = near[1]
		var roll := _next(wheels, [id], cost)
		var cave: bool = places[id]["role"] == "cave"
		if cave or not way["wheels"] or places[roll[0]]["at"].distance_to(places[id]["at"]) <= way["walk"]:
			var m: float = places[near[0]]["at"].distance_to(places[id]["at"])
			var little: bool = m <= way["stroll"] and not cave and places[near[0]]["role"] != "town"
			out.append({"a": near[0], "b": id, "k": FOOT if little else PATH, "why": "a cave" if cave else ("a stroll" if little else "within a walk")})
		else:
			out.append({"a": roll[0], "b": id, "k": BACK, "why": "too far to walk"})
			wheels[id] = true
		_join(id, laid, all_joined, wheels, wheels.has(id))
	# 5
	var kind := func(a: String, b: String, m: float) -> int:
		if m > way["walk"]:
			return BACK if way["wheels"] and (wheels.has(a) or wheels.has(b)) and places[a]["role"] != "cave" and places[b]["role"] != "cave" else -1
		return FOOT if m <= way["stroll"] else PATH
	_rounds(out, places, ids, cost, way["round_back"], kind, way["far_back"], BACK, wheels)
	_rounds(out, places, ids, cost, way["round_foot"], kind, way["walk"], FOOT)
	return out.slice(laid.size())


## a place is somewhere else now. places: as they are after it, was: where it stood. Gives {"new": ways to lay, "stay": ways
## that stay, "fade": ways that grow over, "crossroads": "" or the id its old spot goes by from now on}
static func moved(id: String, was: Vector2, places: Dictionary, laid: Array, hard := Callable(), habits := {}) -> Dictionary:
	var touch := laid.filter(func(w): return id in [w["a"], w["b"]])
	var through: bool = touch.filter(func(w): return w["k"] <= BACK).size() > 1
	var cross := ""
	var all := places.duplicate()
	var stay := []
	var fade := []
	if through:
		var n := 1
		while all.has("%s_was%d" % [id, n]):
			n += 1
		cross = "%s_was%d" % [id, n]
		all[cross] = {"at": was, "role": "sight"}
	for w in laid:
		if not id in [w["a"], w["b"]]:
			stay.append(w)
		elif through and w["k"] <= BACK:
			var c: Dictionary = w.duplicate()
			c["a" if w["a"] == id else "b"] = cross
			stay.append(c)
		else:
			fade.append(w)
	return {"new": ways(all, hard, habits, stay), "stay": stay, "fade": fade, "crossroads": cross}


## first the land as if nobody camped in it, then one way out to each camp
static func _with_camps(places: Dictionary, camps: Array, hard: Callable, way: Dictionary, laid: Array) -> Array:
	var firm := {}
	for id in places:
		if not id in camps:
			firm[id] = places[id]
	var out := ways(firm, hard, way, laid.filter(func(w): return not w["a"] in camps and not w["b"] in camps))
	var wheels := {}
	for w in laid + out:
		if w["k"] <= BACK:
			wheels[w["a"]] = true
			wheels[w["b"]] = true
	camps.sort()
	for id in camps:
		if firm.is_empty() or laid.any(func(w): return id in [w["a"], w["b"]]):
			continue
		var at: Vector2 = places[id]["at"]
		var near := _nearest(at, firm.keys(), places, hard)
		var roll := _nearest(at, firm.keys().filter(func(o): return wheels.has(o)), places, hard)
		if places[near]["at"].distance_to(at) <= way["walk"] or not way["wheels"] or roll == "":
			out.append({"a": near, "b": id, "k": PATH, "why": "a camp within a walk"})
		else:
			out.append({"a": roll, "b": id, "k": BACK, "why": "a camp, as long as it stands"})
		if _young(places[id], way):
			out[-1]["new"] = true
			if places[id]["role"] != "camp":
				out[-1]["k"] = PATH if places[id]["role"] == "cave" or places[out[-1]["a"]]["at"].distance_to(at) > way["stroll"] else FOOT
				out[-1]["why"] = "only if people keep going there"
	return out


static func _young(p: Dictionary, way: Dictionary) -> bool:
	return float(p.get("since", INF)) < way["settle"]


static func _nearest(at: Vector2, from: Array, places: Dictionary, hard: Callable) -> String:
	var best := ""
	var least := INF
	for o in from:
		var c := _hard_going(places[o]["at"], at, hard)
		if c < least:
			least = c
			best = o
	return best


## id belongs now, and with it whatever is tied to it already
static func _join(id: String, laid: Array, joined: Dictionary, wheels: Dictionary, rolling: bool) -> void:
	joined[id] = true
	if rolling:
		wheels[id] = true
	for w in laid:
		if id in [w["a"], w["b"]]:
			var o: String = w["b"] if w["a"] == id else w["a"]
			if not joined.has(o):
				_join(o, laid, joined, wheels, rolling and w["k"] <= BACK)


## the easiest tie between what is joined and what is not
static func _next(joined: Dictionary, from: Array, cost: Dictionary) -> Array:
	var best := []
	var least := INF
	for b in from:
		if joined.has(b):
			continue
		for a in joined:
			var c: float = cost[[a, b] if a < b else [b, a]]
			if c < least:
				least = c
				best = [a, b]
	return best


## ways between neighbours where the way round is more than `most` times as long
static func _rounds(out: Array, places: Dictionary, ids: Array, cost: Dictionary, most: float, kind: Callable, far: float, only := -1, wheels := {}) -> void:
	var pairs := []
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: String = ids[i]
			var b: String = ids[j]
			if places[a]["at"].distance_to(places[b]["at"]) <= far and _neighbours(a, b, places, ids):
				pairs.append([cost[[a, b]], a, b])
	pairs.sort_custom(func(x, y): return x[0] < y[0] or x[0] == y[0] and x[1] + x[2] < y[1] + y[2])
	for e in pairs:
		var k: int = kind.call(e[1], e[2], places[e[1]]["at"].distance_to(places[e[2]]["at"]))
		if k < 0 or only == BACK and k != BACK or only == FOOT and k == BACK:
			continue
		var rolling := k == MAIN or k == BACK and wheels.has(e[1]) and wheels.has(e[2])      # a sight feet reach is a way round too
		if _round(e[1], e[2], out, cost, rolling) > e[0] * most:
			if k == BACK:
				wheels[e[1]] = true
				wheels[e[2]] = true
			out.append({"a": e[1], "b": e[2], "k": k, "why": "the way round is long"})


## nothing else lies between the two: no third place inside the circle they span
static func _neighbours(a: String, b: String, places: Dictionary, ids: Array) -> bool:
	var mid: Vector2 = (places[a]["at"] + places[b]["at"]) * 0.5
	var r: float = places[a]["at"].distance_to(mid) * 0.98
	return not ids.any(func(c): return c != a and c != b and places[c]["at"].distance_to(mid) < r)


## how hard the shortest way from a to b is along the ways there are
static func _round(a: String, b: String, ways_: Array, cost: Dictionary, rolling: bool) -> float:
	var at := {a: 0.0}
	var done := {}
	while true:
		var n := ""
		var least := INF
		for q in at:
			if not done.has(q) and at[q] < least:
				least = at[q]
				n = q
		if least == INF or n == b:
			return least
		done[n] = true
		for w in ways_:
			if rolling and w["k"] > BACK or not n in [w["a"], w["b"]]:
				continue
			var o: String = w["b"] if w["a"] == n else w["a"]
			at[o] = minf(at.get(o, INF), least + cost[[n, o] if n < o else [o, n]])
	return INF


static func _hard_going(a: Vector2, b: Vector2, hard: Callable) -> float:
	var m := a.distance_to(b)
	if not hard.is_valid():
		return m
	var n := clampi(ceili(m / 60.0), 4, 80)
	var sum := 0.0
	for i in n:
		sum += 1.0 + hard.call(a.lerp(b, (i + 0.5) / n))
	return m * sum / n
