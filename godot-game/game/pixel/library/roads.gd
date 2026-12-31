class_name Roads
extends RefCounted
## The worn roads between the places of the wide land (found by RoadPlan, kept in pixel/wide/roads.json): where the nearest
## one runs, what stands clear of it, and the few stretches near him handed to the ground, which draws the wear and the ruts.

const FILE := "res://pixel/wide/roads.json"
const SHOWN := 20                     # stretches the ground shader draws at a time (ground.gdshader road_seg)
const HALF := 3.0                     # half its worn width
const CELL := 160.0

static var _all: Array = []

var list: Array = []                  # {a, b, pts: PackedVector2Array}
var segs: Array = []                  # [from, to]
var _grid := {}                       # cell -> stretches near it
var _near := Vector2(INF, INF)
var _far := 0.0                       # how far out the last asking looked, m


static func all() -> Array:
	if _all.is_empty() and FileAccess.file_exists(FILE):
		for r in JSON.parse_string(FileAccess.get_file_as_string(FILE)):
			var p := PackedVector2Array()
			for q in r["pts"]:
				p.append(Vector2(q[0], q[1]))
			_all.append({"a": r["a"], "b": r["b"], "pts": p})
	return _all


func _init() -> void:
	list = all()
	for r in list:
		var p: PackedVector2Array = r["pts"]
		for i in p.size() - 1:
			add(p[i], p[i + 1])


## one more stretch kept clear and (shown) drawn
func add(a: Vector2, b: Vector2) -> void:
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(12.0)
	var n := segs.size()
	segs.append([a, b])
	for x in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
		for z in range(floori(box.position.y / CELL), floori(box.end.y / CELL) + 1):
			_grid.get_or_add(Vector2i(x, z), []).append(n)


## metres from the middle of the nearest road (99 = none within a dozen)
func off(p: Vector2) -> float:
	var best := 99.0
	for n in _grid.get(Vector2i((p / CELL).floor()), []):
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, segs[n][0], segs[n][1])))
	return best


## the way from one place to another along one road ([] = no road joins them)
func between(a: String, b: String) -> PackedVector2Array:
	for r in list:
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
	for s in segs:
		var d: float = focus.distance_squared_to(Geometry2D.get_closest_point_to_segment(focus, s[0], s[1]))
		if d < _far * _far:
			by.append([d, s])
	by.sort_custom(func(x, y): return x[0] < y[0])
	var v := PackedVector4Array()
	for i in SHOWN:
		v.append(Vector4(by[i][1][0].x, by[i][1][0].y, by[i][1][1].x, by[i][1][1].y) if i < by.size() else Vector4())
	for m in mats:
		m.set_shader_parameter("road_n", mini(by.size(), SHOWN))
		m.set_shader_parameter("road_seg", v)
