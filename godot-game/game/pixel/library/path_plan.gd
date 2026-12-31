class_name PathPlan
extends AStarGrid2D
## Finds where the ways of a land run, inside the valley and out (which places they join: WayRecipe): back roads (wheels), paths (carts, herds, people) and
## walking paths (one behind the other). They bend round what is steep, wet or standing there, wander a little, and use a
## way that is there already as long as it goes the right way: only what is new comes back, tied to the old at its ends.
## Run by tools/bake_paths.gd; the game only reads the finished lines (Roads).

const STEEP := [0.12, 0.16, 0.26, 0.4]       # what each kind (Roads.KINDS) climbs without a second thought

var ground: PixelGround
var ok: Callable                      # (x, z) -> is it open ground
var shut: Callable                    # (p) -> what it costs to go through there (towns, fields, camps)
var kind := 1
var c := 12.0
var o := Vector2.ZERO
var from := Vector2.ZERO
var goal := Vector2.ZERO
var h := {}
var here := {}
var net: Array = []                   # the lines there are: PackedVector2Array, points a few metres apart
var rolls: Array = []                 # and which of them carry wheels: a back road never runs along a path
var _by := {}                         # 32 m cell -> [line, point]
var wander := FastNoiseLite.new()


func _init() -> void:
	wander.seed = 5
	wander.frequency = 1.0 / 90.0
	diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS


func add(line: PackedVector2Array, wheels := false) -> void:
	var n := net.size()
	rolls.append(wheels)
	net.append(line)
	for i in line.size():
		_by.get_or_add(Vector2i((line[i] / 32.0).floor()), []).append([n, i])


## the point of the ways there are that lies nearest to p, INF = none within r
func near(p: Vector2, r := 40.0) -> Vector2:
	var best := Vector2.INF
	var d := r
	var k := Vector2i((p / 32.0).floor())
	var m := ceili(r / 32.0)
	for j in range(-m, m + 1):
		for i in range(-m, m + 1):
			for e in _by.get(k + Vector2i(i, j), []):
				var q: Vector2 = net[e[0]][e[1]]
				if q.distance_to(p) < d and (kind > 1 or rolls[e[0]]):
					d = q.distance_to(p)
					best = q
	return best


func _mid(q: Vector2i) -> Vector2:
	return o + (Vector2(q) + Vector2(0.5, 0.5)) * c


func _height(q: Vector2i) -> float:
	if not h.has(q):
		var p := _mid(q)
		h[q] = ground.height_at(p.x, p.y)
	return h[q]


func _estimate_cost(a: Vector2i, b: Vector2i) -> float:
	return Vector2(a - b).length() * 0.4


func _compute_cost(a: Vector2i, b: Vector2i) -> float:
	var d := Vector2(b - a).length()
	var up := absf(_height(b) - _height(a)) / (d * c)
	var most: float = STEEP[kind]
	return d * (_here(b) + (6.0 * up + 60.0 * maxf(up - most, 0.0) + 500.0 * maxf(up - most * 1.7, 0.0)))


func _here(q: Vector2i) -> float:
	if here.has(q):
		return here[q]
	var p := _mid(q)
	var out := 0.42
	if near(p, c * 0.8) == Vector2.INF:
		var k := ground.kinds_at(p.x, p.y)
		out = 1.0 + (0.8 if kind == 3 else 0.5) * (wander.get_noise_2d(p.x, p.y) + 0.5) + 0.3 * k.r + 1.5 * k.b + float(shut.call(p)) * smoothstep(30.0, 60.0, minf(p.distance_to(from), p.distance_to(goal)))
		for s in [Vector2.ZERO, Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -4)]:
			if ground.kinds_at(p.x + s.x, p.y + s.y).g > 0.015:
				out += 60.0
		if not ok.call(p.x, p.y):
			out += 14.0
	here[q] = out
	return out


## the new pieces of the way from a to b: [PackedVector2Array]
func way(a: Vector2, b: Vector2, kind_: int) -> Array:
	kind = kind_
	from = a
	goal = b
	c = 12.0 if kind < 2 else 8.0
	h = {}
	here = {}
	var room := clampf(a.distance_to(b) * 0.35, 120.0, 700.0)
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(room)
	o = box.position
	region = Rect2i(Vector2i.ZERO, Vector2i((box.size / c).ceil()))
	cell_size = Vector2(c, c)
	update()
	var cells := get_id_path(Vector2i(((a - o) / c).floor()), Vector2i(((b - o) / c).floor()))
	var out := []
	var run := PackedVector2Array()
	var last := Vector2.INF                    # the old way it left
	for i in cells.size():
		var p := _mid(cells[i])
		var old := near(p, c * 0.8)
		if old == Vector2.INF:
			if run.is_empty():
				run.append(last if last != Vector2.INF else a)
			run.append(p)
		else:
			if run.size() > 3:
				run.append(old)
				out.append(_soft(run))
			run = PackedVector2Array()
			last = old
	if run.size() > 3:
		run.append(b)
		out.append(_soft(run))
	for l in out:
		add(l, kind < 2)
	return out


## the grid's stairs out of it, and nobody walks a straight line for a kilometre; where that would climb too hard, less of it
func _soft(p: PackedVector2Array) -> PackedVector2Array:
	var best := PackedVector2Array()
	var least := INF
	for e in [[1.0, 1.0], [0.5, 0.6], [0.15, 0.4], [0.0, 0.25], [0.0, 0.1]]:
		var line := _eased(p, e[0], e[1])
		var up := steepest(line)
		if up < least - 0.01:
			least = up
			best = line
		if up < STEEP[kind] * 1.6:
			break
	return best


## the hardest climb along a line, over a rover's length and a half at a time
func steepest(line: PackedVector2Array) -> float:
	var q := RoadPlan.even(line, 12.0)
	var out := 0.0
	for i in q.size() - 1:
		out = maxf(out, absf(ground.height_at(q[i].x, q[i].y) - ground.height_at(q[i + 1].x, q[i + 1].y)) / maxf(q[i].distance_to(q[i + 1]), 6.0))
	return out


## what a metre costs on top of 1 where nothing is known yet, for WayRecipe
func toll(p: Vector2) -> float:
	var k := ground.kinds_at(p.x, p.y)
	var up := maxf(absf(ground.height_at(p.x + 12.0, p.y) - ground.height_at(p.x - 12.0, p.y)), absf(ground.height_at(p.x, p.y + 12.0) - ground.height_at(p.x, p.y - 12.0))) / 24.0
	return 0.6 * k.r + 1.5 * k.b + 6.0 * k.g + 3.0 * maxf(up - 0.08, 0.0) + 12.0 * maxf(up - 0.25, 0.0)


func _eased(p: PackedVector2Array, sway: float, much: float) -> PackedVector2Array:
	var bow := p.duplicate()
	for i in range(1, p.size() - 1):
		var far := minf(p[i].distance_to(p[0]), p[i].distance_to(p[-1]))
		var u := (p[i + 1] - p[i - 1]).normalized().orthogonal()
		var q := p[i] + u * (wander.get_noise_2d(p[i].x * 0.6 + 900.0, p[i].y * 0.6) * 34.0 + wander.get_noise_2d(p[i].x * 1.7, p[i].y * 1.7 + 700.0) * 9.0) * smoothstep(20.0, 140.0, far) * sway
		if _here(Vector2i(((q - o) / c).floor())) < 3.0:
			bow[i] = q
	p = bow
	for n in maxi(2, roundi((36 if kind < 2 else 16) * much)):
		var s := p.duplicate()
		for i in range(1, p.size() - 1):
			s[i] = p[i] * 0.5 + (p[i - 1] + p[i + 1]) * 0.25
		p = s
	return RoadPlan.even(p, 24.0 if kind < 2 else 9.0)


## as few points as draw the same line to within `most` metres; those in `keep` stay
static func lean(p: PackedVector2Array, keep: Dictionary, most := 0.6, longest := 90.0) -> PackedVector2Array:
	var out := PackedVector2Array([p[0]])
	var i := 0
	while i < p.size() - 1:
		var j := i + 1
		while j < p.size() - 1 and not keep.has(p[j]) and p[i].distance_to(p[j + 1]) < longest:
			var fits := true
			for k in range(i + 1, j + 1):
				if p[k].distance_to(Geometry2D.get_closest_point_to_segment(p[k], p[i], p[j + 1])) > most:
					fits = false
					break
			if not fits:
				break
			j += 1
		out.append(p[j])
		i = j
	return out
