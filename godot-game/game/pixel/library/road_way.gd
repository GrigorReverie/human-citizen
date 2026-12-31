class_name RoadWay
extends RefCounted
## The way from anywhere to anywhere that keeps to the roads as far as they help: over open ground to the nearest good
## place on a road, along the roads and through the towns' streets, and off again where the goal is close. Whoever drives
## asks find() and gets the stretch of road; the open ground at both ends is the driver's own business.

const ROUGH := [4.0, 3.0, 2.2, 1.6]   # a metre of open ground counts as this many of road: the first that makes no silly detour
const BACK := 1.35                    # and a metre of back road as this many of main road: the bigger road where there is a choice
const LONGEST := 1.8                  # the whole way may be this much longer than straight across (+ 300 m)
const WORTH := 80.0                   # m of road that make it worth going there at all

var at := PackedVector2Array()        # the corners of the roads
var to: Array = []                    # and which others each one leads to
var _cost := {}                       # (one, the other) -> what that stretch costs
var _of := {}                         # corner -> its number


## streets = [[one end, other end]] of the towns the roads run into
func _init(roads: Roads, streets: Array) -> void:
	var ends := []
	for r in roads.list:
		var p: PackedVector2Array = r["pts"]
		if not Roads.KINDS[r["k"]]["wheels"] or r["wear"] < 0.3:
			continue
		for i in p.size() - 1:
			_link(p[i], p[i + 1], BACK if r["k"] == 1 else 1.0)
		ends.append_array([p[0], p[-1]])
	for s in streets:
		var p := RoadPlan.even(PackedVector2Array(s), 24.0)
		for i in p.size() - 1:
			_link(p[i], p[i + 1])
		for e in ends:
			for q in s:
				if e != q and e.distance_to(q) < 30.0:
					_link(e, q)


func _n(p: Vector2) -> int:
	var k := Vector2i((p * 4.0).round())
	if not _of.has(k):
		_of[k] = at.size()
		at.append(p)
		to.append([])
	return _of[k]


func _link(a: Vector2, b: Vector2, worth := 1.0) -> void:
	var i := _n(a)
	var j := _n(b)
	if i != j and not j in to[i]:
		to[i].append(j)
		to[j].append(i)
		_cost[Vector2i(i, j)] = a.distance_to(b) * worth
		_cost[Vector2i(j, i)] = a.distance_to(b) * worth


## the road part of the way from a to b, [] = straight across is better. shun: places where getting on or off did not work
func find(a: Vector2, b: Vector2, shun: Array = []) -> PackedVector2Array:
	var straight := a.distance_to(b)
	for rough in ROUGH:
		var line := _best(a, b, rough, shun)
		if line.is_empty():
			return line                    # (the less open ground costs, the less a road is worth)
		var road := long(line)
		if road < WORTH:
			return PackedVector2Array()
		if a.distance_to(line[0]) + road + line[-1].distance_to(b) <= straight * LONGEST + 300.0:
			return line
	return PackedVector2Array()


static func long(line: PackedVector2Array) -> float:
	var out := 0.0
	for i in line.size() - 1:
		out += line[i].distance_to(line[i + 1])
	return out


func _best(a: Vector2, b: Vector2, rough: float, shun: Array) -> PackedVector2Array:
	var cost := PackedFloat32Array()
	var from := PackedInt32Array()
	var done := PackedByteArray()
	cost.resize(at.size())
	from.resize(at.size())
	done.resize(at.size())
	from.fill(-1)
	var open := PackedByteArray()
	open.resize(at.size())
	for i in at.size():
		open[i] = 0 if shun.any(func(q): return q.distance_to(at[i]) < 150.0) else 1
		cost[i] = a.distance_to(at[i]) * rough if open[i] == 1 else INF
	var end := -1
	var top := a.distance_to(b) * rough
	# (every corner starts out reachable over open ground, so a plain sweep over the changed ones is quicker than a heap)
	var todo := range(at.size())
	while not todo.is_empty():
		var next := {}
		for i in todo:
			for j in to[i]:
				var c: float = cost[i] + _cost[Vector2i(i, j)]
				if c < cost[j] - 0.01:
					cost[j] = c
					from[j] = i
					next[j] = true
		todo = next.keys()
	for i in at.size():
		var c := cost[i] + at[i].distance_to(b) * rough
		if open[i] == 1 and c < top:
			top = c
			end = i
	var out := PackedVector2Array()
	while end >= 0:
		out.append(at[end])
		end = from[end]
	out.reverse()
	return out
