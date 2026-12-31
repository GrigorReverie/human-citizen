class_name Roads
extends RefCounted
## The worn ways between the places of the land, kept in pixel/wide/roads.json: main roads (found by RoadPlan), back roads, paths
## and walking paths (PathPlan). Where the nearest one runs, what stands clear of it, and the few stretches near him handed
## to the ground, which draws the wear and the ruts.

## what each kind is: half its worn width (m), how far off it is still drawn, may something with wheels follow it
const KINDS := [{"name": "main road", "half": 3.0, "far": 900.0, "wheels": true}, {"name": "back road", "half": 2.1, "far": 700.0, "wheels": true},
	{"name": "path", "half": 1.2, "far": 420.0, "wheels": false}, {"name": "walking path", "half": 0.55, "far": 260.0, "wheels": false}]

const FILE := "res://pixel/wide/roads.json"
const SHOWN := 20                     # stretches the ground shader draws at a time (ground.gdshader road_seg)
const CELL := 160.0

static var _all: Array = []

var list: Array = []                  # {a, b, k: which of KINDS, pts: PackedVector2Array}
var segs: Array = []                  # [from, to, kind]
var shown: Array = []                 # the same with the nearly straight ones in one piece, for the ground to draw
var _grid := {}                       # cell -> stretches near it
var _near := Vector2(INF, INF)
var _far := 0.0                       # how far out the last asking looked, m


static func all() -> Array:
	if _all.is_empty() and FileAccess.file_exists(FILE):
		for r in JSON.parse_string(FileAccess.get_file_as_string(FILE)):
			var p := PackedVector2Array()
			for q in r["pts"]:
				p.append(Vector2(q[0], q[1]))
			_all.append({"a": r["a"], "b": r["b"], "k": int(r.get("k", 0)), "old": r.get("old", false), "seat": r.get("seat", false), "of": r.get("of", ""), "new": r.get("new", false), "wear": 0.0 if r.get("new", false) else 1.0, "pts": p, "box": Array(p).reduce(func(b, q): return b.expand(q), Rect2(p[0], Vector2.ZERO)).grow(1.0)})
		for r in _all.filter(func(e): return e["k"] == 0):                    # where one ends on another
			for q in _all:
				if q != r and q["k"] == 0 and (q["pts"] as PackedVector2Array).has(r["pts"][-1]):
					r["joins"] = true
	return _all


func _init() -> void:
	list = all()
	for r in list:
		if r["old"]:                      # the valley's own ground shows that one
			continue
		var p: PackedVector2Array = r["pts"]
		if not r["new"]:                  # (things grow and lie where there may be a way one day)
			for i in p.size() - 1:
				add(p[i], p[i + 1], r["k"], false)
		p = PathPlan.lean(p, {}, 0.7, 220.0)
		for i in p.size() - 1:
			shown.append([p[i], p[i + 1], r["k"], r])


func clear() -> void:
	segs.clear()
	shown.clear()
	_grid.clear()


## one more stretch kept clear and (shown) drawn
func add(a: Vector2, b: Vector2, k := 0, draw := true) -> void:
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(12.0)
	var n := segs.size()
	segs.append([a, b, k])
	if draw:
		shown.append(segs[-1])
	for x in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
		for z in range(floori(box.position.y / CELL), floori(box.end.y / CELL) + 1):
			_grid.get_or_add(Vector2i(x, z), []).append(n)


## metres from the middle of the nearest road that wheels made, or of any way up to that kind (99 = none within a dozen)
func off(p: Vector2, most := 1) -> float:
	var best := 99.0
	for n in _grid.get(Vector2i((p / CELL).floor()), []):
		if segs[n][2] <= most:
			best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, segs[n][0], segs[n][1])))
	return best


## metres from the worn edge of the nearest way of any kind, less than 0 = on it
func edge(p: Vector2) -> float:
	var best := 99.0
	for n in _grid.get(Vector2i((p / CELL).floor()), []):
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, segs[n][0], segs[n][1])) - KINDS[segs[n][2]]["half"])
	return best


## the cairns and seats beside the small ways inside a box: [where, true = a seat with a view]
func marks(box: Rect2) -> Array:
	var out := []
	for r in list:
		if r["k"] < 2 or r["old"] or r["wear"] < 0.4:         # (nobody keeps stones piled where nobody goes)
			continue
		var p: PackedVector2Array = r["pts"]
		for e in [[p[0], p[1], false], [p[-1], p[-2], r["seat"]]]:
			if e[2]:
				var side := (e[0] - e[1] as Vector2).normalized()
				if box.has_point(e[0] + side * 1.6):
					out.append([e[0] + side * 1.6, true])
				continue
			if e[0].distance_to(e[1]) < 1.0:
				continue
			var u: Vector2 = (e[1] - e[0]).normalized()
			var q: Vector2 = e[0] + u * 6.5 + u.orthogonal() * (KINDS[r["k"]]["half"] + 0.8)
			if box.has_point(q) and edge(q) > 0.3 and not out.any(func(o): return o[0].distance_to(q) < 12.0):
				out.append([q, false])
		if r["k"] == 2:                       # and a few stones on top of each other now and then, so nobody loses a path in the sand
			var gone := 0.0
			for i in p.size() - 1:
				var l := p[i].distance_to(p[i + 1])
				var u := (p[i + 1] - p[i]) / maxf(l, 0.01)
				if gone + l > 130.0 and l > 1.0:
					var q := p[i] + u * minf(130.0 - gone, l) + u.orthogonal() * (KINDS[2]["half"] + 0.9) * (1.0 if i % 2 else -1.0)
					if box.has_point(q) and edge(q) > 0.3:
						out.append([q, false])
					gone = 0.0
				else:
					gone += l
	return out


## the way from one place to another: along one road, or along one and then the road it runs into ([] = neither)
func between(a: String, b: String) -> PackedVector2Array:
	var p := _direct(a, b)
	if not p.is_empty():
		return p
	for r in list:                        # a road that ends on another one instead of in a town ("halden" -> the dunes' road)
		if r["k"] > 0 or not r.get("joins", false) or not r["a"] in [a, b]:
			continue
		var mine: PackedVector2Array = r["pts"]
		for q in list:
			if q == r or q["k"] > 0 or not (q["a"] in [a, b] or q["b"] in [a, b]):
				continue
			var o: PackedVector2Array = q["pts"]
			var k := o.find(mine[-1])
			if k < 0:
				continue
			var out := mine.slice(0, -1)
			var far: String = b if r["a"] == a else a
			var on := o.slice(k) if q["b"] == far else o.slice(0, k + 1)
			if q["b"] != far:
				on.reverse()
			out.append_array(on)
			out = RoadPlan.eased(out, mine[-1])
			if r["a"] != a:
				out.reverse()
			return out
	return PackedVector2Array()


func _direct(a: String, b: String) -> PackedVector2Array:
	for r in list:
		if r["k"] > 0 or r.get("joins", false):
			continue
		if r["a"] == a and r["b"] == b:
			return r["pts"]
		if r["a"] == b and r["b"] == a:
			var p: PackedVector2Array = r["pts"].duplicate()
			p.reverse()
			return p
	return PackedVector2Array()


## the stretches nearest to where he looks, for the ground
## the ground asks every stretch it is given about every pixel, so it only gets the ones that can be in the picture:
## none at all on open land, two or three on foot by a road, all twenty from high up
func show(focus: Vector2, mats: Array, reach := 900.0) -> void:
	var far := clampf(reach + 40.0, 60.0, 900.0)
	if focus.distance_to(_near) < 12.0 and far <= _far and far > _far * 0.7:
		return
	_near = focus
	_far = far * 1.1
	var by := []
	for s in shown:
		var d: float = focus.distance_squared_to(Geometry2D.get_closest_point_to_segment(focus, s[0], s[1]))
		if d < _far * _far and d < KINDS[s[2]]["far"] * KINDS[s[2]]["far"] and (far < 400.0 or s[2] < 3) and (far < 700.0 or s[2] < 2):
			if s.size() > 3 and s[3]["wear"] < WayUse.SEEN:
				continue
			by.append([d * (1.0 if s[2] < 2 else 4.0), s])           # the big ones first where there are too many
	by.sort_custom(func(x, y): return x[0] < y[0])
	var v := PackedVector4Array()
	var kinds := PackedFloat32Array()
	var worn := PackedFloat32Array()
	for i in SHOWN:
		v.append(Vector4(by[i][1][0].x, by[i][1][0].y, by[i][1][1].x, by[i][1][1].y) if i < by.size() else Vector4())
		kinds.append(float(by[i][1][2]) if i < by.size() else 0.0)
		worn.append(by[i][1][3]["wear"] if i < by.size() and by[i][1].size() > 3 else 1.0)
	for m in mats:
		m.set_shader_parameter("road_n", mini(by.size(), SHOWN))
		m.set_shader_parameter("road_seg", v)
		m.set_shader_parameter("road_kind", kinds)
		m.set_shader_parameter("road_wear", worn)


## the wear has changed: hand the ground the stretches again next time
func worn() -> void:
	_near = Vector2(INF, INF)


## which of the ways he is on, -1 = none. The nearest one that is no farther from its middle than its kind is wide
func under(p: Vector2) -> int:
	var best := -1
	var least := INF
	for n in list.size():
		var r: Dictionary = list[n]
		if r["old"] or not (r["box"] as Rect2).grow(4.0).has_point(p):
			continue
		var pts: PackedVector2Array = r["pts"]
		for i in pts.size() - 1:
			var d: float = p.distance_to(Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])) - KINDS[r["k"]]["half"]
			if d < minf(least, 3.0):          # (one that is not there yet he can only follow by and large)
				least = d
				best = n
	return best
