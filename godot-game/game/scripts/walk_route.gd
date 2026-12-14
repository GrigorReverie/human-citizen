extends RefCounted
class_name WalkRoute
## Tap to move (round 1): the captain's own way across open ground. A* on a 1 m grid that only looks at the
## world where it searches: each cell asks the physics world once whether a body his size fits there (rocks, trees,
## the cliff, the parked ships, sheds) and whether the ground is too steep (over 42 deg, his floor limit). Water is
## allowed but costs more, so he takes the dry way round when it is not much longer. Answers are kept until
## clear() (the parked ship moved, or a route got stuck).
## Use from _physics_process only (the physics world is read directly).

const MAX_EXPAND := 5000        # cells looked at per search: ~70 m of twisting way; open ground needs far fewer
const STEEP := 0.85             # metres of rise over 1 m (about 40 deg) = a wall for him
const CLEAR := 0.5              # the body test starts this far above the ground (steps and pebbles are fine)

var space: PhysicsDirectSpaceState3D
var height_fn: Callable         # (x, z) -> ground y
var depth_fn: Callable          # (Vector3) -> water depth over the bed, or an invalid Callable
var exclude: Array[RID] = []
var looked := 0                 # cells tested by the last search (tests read it)
var _solid := {}                # Vector2i -> bool
var _q: PhysicsShapeQueryParameters3D


func _init() -> void:
	var sh := CapsuleShape3D.new()
	sh.radius = 0.32
	sh.height = 1.25
	_q = PhysicsShapeQueryParameters3D.new()
	_q.shape = sh
	_q.collide_with_areas = false


func clear() -> void:
	_solid.clear()


static func cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x), floori(p.y))


static func centre(c: Vector2i) -> Vector2:
	return Vector2(c.x + 0.5, c.y + 0.5)


func blocked(c: Vector2i) -> bool:
	if _solid.has(c):
		return _solid[c]
	var x := c.x + 0.5
	var z := c.y + 0.5
	var y: float = height_fn.call(x, z)
	var b := false
	var rise := maxf(absf(float(height_fn.call(x + 0.5, z)) - float(height_fn.call(x - 0.5, z))),
			absf(float(height_fn.call(x, z + 0.5)) - float(height_fn.call(x, z - 0.5))))
	if rise > STEEP:
		b = true
	else:
		_q.transform = Transform3D(Basis(), Vector3(x, y + CLEAR + 0.625, z))
		_q.exclude = exclude
		b = not space.intersect_shape(_q, 1).is_empty()
	_solid[c] = b
	return b


func _cost(c: Vector2i) -> float:
	if not depth_fn.is_valid():
		return 1.0
	var x := c.x + 0.5
	var z := c.y + 0.5
	var d: float = depth_fn.call(Vector3(x, height_fn.call(x, z), z))
	if d > 1.3:
		return 5.0             # swimming
	if d > 0.3:
		return 3.0             # wading
	return 1.0


## nearest free cell to p within r metres (a tap on a rock = stand beside it)
func nearest_free(p: Vector2, r := 5) -> Variant:
	var c := cell(p)
	if not blocked(c):
		return c
	var best: Variant = null
	var bd := INF
	for k in range(1, r + 1):
		for dz in range(-k, k + 1):
			for dx in range(-k, k + 1):
				if absi(dx) != k and absi(dz) != k:
					continue
				var q := c + Vector2i(dx, dz)
				if blocked(q):
					continue
				var d := centre(q).distance_to(p)
				if d < bd:
					bd = d
					best = q
		if best != null:
			return best
	return null


## a way from a to b (world x, z). Returns the corner points after a (the last one is b itself when b is free),
## or an empty array when there is no way. partial: if b cannot be reached, go as close as the search got.
func find(a: Vector2, b: Vector2, partial := true) -> PackedVector2Array:
	looked = 0
	var out := PackedVector2Array()
	var start := cell(a)
	var gv: Variant = nearest_free(b)
	if gv == null:
		return out
	var goal: Vector2i = gv
	if blocked(start):
		var sv: Variant = nearest_free(a, 2)
		if sv == null:
			return out
		start = sv
	if start == goal:
		out.append(b if not blocked(cell(b)) else centre(goal))
		return out
	# A*: a binary heap of [f, cell]
	var heap: Array = []
	var g := {start: 0.0}
	var from := {}
	var closed := {}
	_push(heap, [_h(start, goal), start])
	var best: Vector2i = start
	var best_h := _h(start, goal)
	var found := false
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
			Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	while not heap.is_empty():
		var top: Array = _pop(heap)
		var c: Vector2i = top[1]
		if closed.has(c):
			continue
		closed[c] = true
		looked += 1
		if c == goal:
			found = true
			break
		var hc := _h(c, goal)
		if hc < best_h:
			best_h = hc
			best = c
		if looked > MAX_EXPAND:
			break
		for d in dirs:
			var n: Vector2i = c + d
			if closed.has(n) or blocked(n):
				continue
			var step := 1.0
			if d.x != 0 and d.y != 0:
				if blocked(Vector2i(c.x + d.x, c.y)) or blocked(Vector2i(c.x, c.y + d.y)):
					continue          # no cutting a corner
				step = 1.4142
			var ng: float = g[c] + step * _cost(n)
			if ng < g.get(n, INF):
				g[n] = ng
				from[n] = c
				_push(heap, [ng + _h(n, goal), n])
	var end := goal if found else best
	if not found and (not partial or best == start):
		return out
	var cells: Array[Vector2i] = []
	var k := end
	while k != start:
		cells.push_front(k)
		k = from[k]
	# pull the string: keep only the corners he must turn at
	var pts: Array[Vector2] = [a]
	for c2 in cells:
		pts.append(centre(c2))
	if found and not blocked(cell(b)):
		pts[-1] = b
	var i := 0
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not clear_line(pts[i], pts[j]):
			j -= 1
		out.append(pts[j])
		i = j
	return out


## nothing solid along a straight walk from p to q (his shoulders included)
func clear_line(p: Vector2, q: Vector2) -> bool:
	var d := q - p
	var n := d.length()
	if n < 0.01:
		return true
	var side := Vector2(-d.y, d.x) / n * 0.3
	var steps := int(ceil(n / 0.4))
	var last_cost := _cost(cell(p))
	for s in range(1, steps + 1):
		var m := p + d * (float(s) / steps)
		if blocked(cell(m)) or blocked(cell(m + side)) or blocked(cell(m - side)):
			return false
		if _cost(cell(m)) > last_cost:
			return false        # don't cut a straight line through water the search walked round
	return true


static func _h(c: Vector2i, goal: Vector2i) -> float:
	var dx := absi(c.x - goal.x)
	var dz := absi(c.y - goal.y)
	return maxi(dx, dz) + 0.4142 * mini(dx, dz)


static func _push(heap: Array, item: Array) -> void:
	heap.append(item)
	var i := heap.size() - 1
	while i > 0:
		var p := (i - 1) >> 1
		if heap[p][0] <= heap[i][0]:
			break
		var t: Array = heap[p]
		heap[p] = heap[i]
		heap[i] = t
		i = p


static func _pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var last: Array = heap.pop_back()
	if heap.is_empty():
		return top
	heap[0] = last
	var i := 0
	var n := heap.size()
	while true:
		var l := i * 2 + 1
		var r := l + 1
		var m := i
		if l < n and heap[l][0] < heap[m][0]:
			m = l
		if r < n and heap[r][0] < heap[m][0]:
			m = r
		if m == i:
			break
		var t: Array = heap[m]
		heap[m] = heap[i]
		heap[i] = t
		i = m
	return top
