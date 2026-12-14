extends RefCounted
class_name WalkRoute
## Tap to move (round 1): the captain's own way across open ground. A* on a 1 m grid that only looks at the
## world where it searches: each cell asks the physics world once whether a body his size fits there (rocks, trees,
## the cliff, the parked ships, sheds) and whether the ground is too steep (over 42 deg, his floor limit). Water is
## allowed but costs more, so he takes the dry way round when it is not much longer. Answers are kept until
## clear() (the parked ship moved, or a route got stuck).
## Use from _physics_process only (the physics world is read directly).

const MAX_EXPAND := 4000        # cells looked at per search: ~60 m of twisting way; open ground needs far fewer
const STEEP := 0.85             # metres of rise over 1 m (about 40 deg) = a wall for him
const CLEAR := 0.5              # the body test starts this far above the ground (steps and pebbles are fine)
const SNEAK_OPEN := 3.0         # sneaking: a step in the open costs this much more than one in full cover

var space: PhysicsDirectSpaceState3D
var height_fn: Callable         # (x, z) -> ground y
var depth_fn: Callable          # (Vector3) -> water depth over the bed, or an invalid Callable
var exclude: Array[RID] = []
var forced := {}                # Vector2i -> true: cells that are solid whatever the physics says (people: the ramp, props)
var max_depth := INF            # water deeper than this is a wall (people; the captain swims)
var shelter_fn: Callable        # (x, z) -> 0..1 how hidden a crouching body is there (sneak routes), or invalid
var looked := 0                 # cells tested by the last search (tests read it)
var _solid := {}                # Vector2i -> bool
var _shelter := {}              # Vector2i -> 0..1
var _wet := {}                  # Vector2i -> water cost factor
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
	_shelter.clear()
	_wet.clear()


static func cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x), floori(p.y))


static func centre(c: Vector2i) -> Vector2:
	return Vector2(c.x + 0.5, c.y + 0.5)


func blocked(c: Vector2i) -> bool:
	if forced.has(c):
		return true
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
	elif max_depth < INF and depth_fn.is_valid() and float(depth_fn.call(Vector3(x, y, z))) > max_depth:
		b = true
	else:
		_q.transform = Transform3D(Basis(), Vector3(x, y + CLEAR + 0.625, z))
		_q.exclude = exclude
		b = not space.intersect_shape(_q, 1).is_empty()
	_solid[c] = b
	return b


func _cost(c: Vector2i, sneak := false) -> float:
	var k := 1.0
	var x := c.x + 0.5
	var z := c.y + 0.5
	if depth_fn.is_valid():
		if _wet.has(c):
			k = _wet[c]
		else:
			var d: float = depth_fn.call(Vector3(x, height_fn.call(x, z), z))
			if d > 1.3:
				k = 5.0             # swimming
			elif d > 0.3:
				k = 3.0             # wading
			_wet[c] = k
	if sneak:
		# open ground costs up to SNEAK_OPEN times more than a cell in full cover, so a sneak takes the way
		# along the bushes and rocks unless it is far longer
		var sh: float
		if _shelter.has(c):
			sh = _shelter[c]
		else:
			sh = clampf(float(shelter_fn.call(x, z)), 0.0, 1.0)
			_shelter[c] = sh
		k *= 1.0 + (SNEAK_OPEN - 1.0) * (1.0 - sh)
	return k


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
## sneak: favour cells in cover (bushes, rocks), see shelter_fn.
func find(a: Vector2, b: Vector2, partial := true, sneak := false, max_expand := MAX_EXPAND) -> PackedVector2Array:
	var s := begin(a, b, partial, sneak, max_expand)
	while not s.step(1 << 40):
		pass
	return s.result


## the same search, spread over frames: call step(usec) once a frame until it returns true, then read .result
## (round 3: a long tap on a phone no longer stalls a frame)
func begin(a: Vector2, b: Vector2, partial := true, sneak := false, max_expand := MAX_EXPAND) -> Search:
	looked = 0
	var s := Search.new()
	s.w = self
	s.a = a
	s.b = b
	s.partial = partial
	s.sneak = sneak and shelter_fn.is_valid()
	s.max_expand = max_expand
	s.hw = 2.0 if s.sneak else 1.0
	s.start = cell(a)
	var gv: Variant = nearest_free(b)
	if gv == null:
		s.done = true
		return s
	s.goal = gv
	if blocked(s.start):
		var sv: Variant = nearest_free(a, 2)
		if sv == null:
			s.done = true
			return s
		s.start = sv
	if s.start == s.goal:
		s.result.append(b if not blocked(cell(b)) else centre(s.goal))
		s.done = true
		return s
	s.g[s.start] = 0.0
	_push(s.heap, [_h(s.start, s.goal), s.start])
	s.best = s.start
	s.best_h = _h(s.start, s.goal)
	return s


class Search:
	extends RefCounted
	const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
			Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	var w: WalkRoute
	var a: Vector2
	var b: Vector2
	var partial := true
	var sneak := false
	var max_expand := MAX_EXPAND
	var hw := 1.0                   # heuristic weight: a sneak's steps cost 1-3, so it aims on 2 (much less looking)
	var start: Vector2i
	var goal: Vector2i
	var heap: Array = []
	var g := {}
	var from := {}
	var closed := {}
	var best: Vector2i
	var best_h := 0.0
	var found := false
	var done := false
	var looked := 0
	var frames := 0
	var result := PackedVector2Array()

	## carry on for up to usec microseconds; true once the way (or the lack of one) is known
	func step(usec: int) -> bool:
		if done:
			return true
		frames += 1
		var t_end := Time.get_ticks_usec() + usec
		while not heap.is_empty():
			if Time.get_ticks_usec() > t_end:
				return false
			var top: Array = WalkRoute._pop(heap)
			var c: Vector2i = top[1]
			if closed.has(c):
				continue
			closed[c] = true
			looked += 1
			w.looked = looked
			if c == goal:
				found = true
				break
			var hc := WalkRoute._h(c, goal)
			if hc < best_h:
				best_h = hc
				best = c
			if looked > max_expand:
				break
			for d in DIRS:
				var n: Vector2i = c + d
				if closed.has(n) or w.blocked(n):
					continue
				var stp := 1.0
				if d.x != 0 and d.y != 0:
					if w.blocked(Vector2i(c.x + d.x, c.y)) or w.blocked(Vector2i(c.x, c.y + d.y)):
						continue          # no cutting a corner
					stp = 1.4142
				var ng: float = g[c] + stp * w._cost(n, sneak)
				if ng < g.get(n, INF):
					g[n] = ng
					from[n] = c
					WalkRoute._push(heap, [ng + WalkRoute._h(n, goal) * hw, n])
		_finish()
		return true

	func _finish() -> void:
		done = true
		if not found and (not partial or best == start):
			return
		result = path_from(a)

	## the way so far (to the goal once found, else to the closest cell reached yet), pulled tight from p, which
	## should be on or near it (he set off early along peek(): he picks it up where he is)
	func path_from(p: Vector2) -> PackedVector2Array:
		var out := PackedVector2Array()
		var end := goal if found else best
		var cells: Array[Vector2i] = []
		var k := end
		while k != start:
			cells.push_front(k)
			k = from[k]
		if cells.is_empty():
			return out
		var at := 0
		if p != a:
			var bd := INF
			for i in cells.size():
				var d := WalkRoute.centre(cells[i]).distance_to(p)
				if d < bd:
					bd = d
					at = i
			if at < cells.size() - 1:
				at += 1
		# pull the string: keep only the corners he must turn at. Sneaking, a short cut must not cost more than
		# the bends it replaces (cost = steps x how open the ground is), so it keeps to the cover the search found.
		var pts: Array[Vector2] = [p]
		var gs: Array[float] = [float(g[cells[at]]) - w._cost(cells[at], sneak) * p.distance_to(WalkRoute.centre(cells[at]))]
		for i in range(at, cells.size()):
			pts.append(WalkRoute.centre(cells[i]))
			gs.append(float(g[cells[i]]))
		if found and not w.blocked(WalkRoute.cell(b)):
			pts[-1] = b
		var run_len: Array[float] = [0.0]
		for i in range(1, pts.size()):
			run_len.append(run_len[-1] + pts[i - 1].distance_to(pts[i]))
		# from each corner, look ahead in doubling steps, then halve back to the furthest point in plain sight
		# (a few long checks per corner instead of one per point: a 200 m route stays well under a millisecond)
		var i2 := 0
		var n := pts.size()
		while i2 < n - 1:
			var good := i2 + 1
			var stp := 2
			var bad := -1
			while good + stp - 1 < n:
				var j := mini(i2 + stp, n - 1)
				if _sight(pts, gs, run_len, i2, j):
					good = j
					if j == n - 1:
						break
					stp *= 2
				else:
					bad = j
					break
			if bad < 0 and good < n - 1 and i2 + stp >= n:
				if _sight(pts, gs, run_len, i2, n - 1):
					good = n - 1
				else:
					bad = n - 1
			while bad > good + 1:
				var mid := (good + bad) >> 1
				if _sight(pts, gs, run_len, i2, mid):
					good = mid
				else:
					bad = mid
			out.append(pts[good])
			i2 = good
		return out

	func _sight(pts: Array[Vector2], gs: Array[float], run_len: Array[float], i: int, j: int) -> bool:
		if j <= i + 1:
			return true
		if not w.clear_line(pts[i], pts[j], not sneak):
			return false
		if not sneak:
			return true
		# sneaking: as hidden per metre as the bends it replaces (the bends' cost per metre of their own length)
		var per := (gs[j] - gs[i]) / maxf(run_len[j] - run_len[i], 0.01)
		var d := pts[i].distance_to(pts[j])
		return w.line_cost(pts[i], pts[j]) / maxf(d, 0.01) <= per * 1.03

	## where the search has got to so far, for setting off before it ends
	func peek(p: Vector2) -> PackedVector2Array:
		if best == start:
			return PackedVector2Array()
		return path_from(p)


## nothing solid along a straight walk from p to q (his shoulders included)
## what a straight walk costs (sneak costs: steps in the open count more)
func line_cost(p: Vector2, q: Vector2) -> float:
	var n := p.distance_to(q)
	var steps := maxi(1, int(ceil(n / 0.4)))
	var tot := 0.0
	for s in steps:
		tot += _cost(cell(p.lerp(q, (s + 0.5) / steps)), true)
	return tot * n / steps


## nothing solid along a straight walk from p to q (his shoulders included). water: also no cutting straight
## through water the search walked round.
func clear_line(p: Vector2, q: Vector2, water := true) -> bool:
	var d := q - p
	var n := d.length()
	if n < 0.01:
		return true
	var side := Vector2(-d.y, d.x) / n * 0.3
	var steps := int(ceil(n / 0.4))
	var last_cost := _cost(cell(p)) if water else 0.0
	for s in range(1, steps + 1):
		var m := p + d * (float(s) / steps)
		if blocked(cell(m)) or blocked(cell(m + side)) or blocked(cell(m - side)):
			return false
		if water and _cost(cell(m)) > last_cost + 0.25:
			return false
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
