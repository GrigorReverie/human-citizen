class_name RoadPlan
extends AStarGrid2D
## Finds a road between two places of the wide land the way people wear one: round hills instead of over them, through
## trees only where there is a ride already, never through water, wide of what stands there, and along a road that is
## already there when it leads the right way. Run by tools/bake_roads.gd; the game only reads the finished lines (Roads).

const C := 24.0                       # one cell = one texel of the land's own pictures

var h: PackedFloat32Array
var k: Image
var cost_of := {}                     # cell -> what it costs to be there, worked out when first asked
var used := {}                        # cells of the roads made so far
var ends: Array[Vector2] = []


func setup(rect: Rect2) -> void:
	h = WideMap.heights()[1]
	k = WideMap.picture(WideMap.K_BIN)
	region = Rect2i(_cell(rect.position), Vector2i(rect.size / C))
	cell_size = Vector2(C, C)
	diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
	jumping_enabled = false
	update()


static func _cell(p: Vector2) -> Vector2i:
	return Vector2i(((p - Vector2(WideMap.X0, WideMap.Z0)) / C).floor())


static func _mid(c: Vector2i) -> Vector2:
	return Vector2(WideMap.X0, WideMap.Z0) + (Vector2(c) + Vector2(0.5, 0.5)) * C


func _height(c: Vector2i) -> float:
	return h[clampi(c.y, 0, WideMap.N - 1) * WideMap.N + clampi(c.x, 0, WideMap.N - 1)]


func _estimate_cost(a: Vector2i, b: Vector2i) -> float:
	return Vector2(a - b).length() * 0.55


func _compute_cost(a: Vector2i, b: Vector2i) -> float:
	var d := Vector2(b - a).length()
	var up := absf(_height(b) - _height(a)) / (d * C)                        # along the road
	var side := Vector2i(b.y - a.y, a.x - b.x)
	var lean := absf(_height(b + side) - _height(b - side)) / (2.0 * d * C)      # and across it
	return d * ((0.6 if used.has(b) else 1.0) + 14.0 * up + 160.0 * maxf(up - 0.12, 0.0) + 900.0 * maxf(up - 0.22, 0.0) + 8.0 * lean + _here(b))


func _here(c: Vector2i) -> float:
	if cost_of.has(c):
		return cost_of[c]
	var out := 0.0
	var p := _mid(c)
	for j in [-1, 0, 1]:
		for i in [-1, 0, 1]:
			var q := k.get_pixel(clampi(c.x + i, 0, WideMap.N - 1), clampi(c.y + j, 0, WideMap.N - 1))
			if q.g > 0.02:
				out += 200.0
			out += 0.25 * smoothstep(0.32, 0.5, q.r) * (4.0 if i == 0 and j == 0 else 1.0) + 0.6 * q.b
	if WideMap.outside(p.x, p.y) < 40.0:            # the valley is drawn by hand: a road stops at its edge
		out += 400.0
	for id in WideMap.PLACES:
		var e: Dictionary = WideMap.PLACES[id]
		var r := float(e["r"]) + 40.0
		if e.has("flat"):
			r = maxf(r, float(e["flat_r"]) + 30.0)
		if (e["at"] as Vector2).distance_to(p) < r and not ends.any(func(q): return q.distance_to(p) < 90.0):
			out += 30.0
	cost_of[c] = out
	return out


## the road from a to b as points about `gap` metres apart. ua, ub: the way it leaves a and the way it comes into b
func road(a: Vector2, ua: Vector2, b: Vector2, ub: Vector2, gap := 26.0) -> PackedVector2Array:
	cost_of.clear()
	ends = [a, b]
	var a2 := a + ua * 60.0
	var b2 := b - ub * 60.0
	var cells := get_id_path(_cell(a2), _cell(b2))
	var raw := PackedVector2Array([a, a + ua * 30.0])
	for c in cells:
		used[c] = true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			used[c + d] = true
		raw.append(_mid(c))
	raw.append_array([b - ub * 30.0, b])
	# the stairs of the grid out of it, then even steps
	for n in 45:
		var s := raw.duplicate()
		for i in range(2, raw.size() - 2):
			s[i] = raw[i] * 0.5 + (raw[i - 1] + raw[i + 1]) * 0.25
		raw = s
	return _round(even(raw, gap))


## Mountain roads are cut and banked: where the line climbs harder than `most`, the land under it is eased to that and
## runs out into the hill on both sides. Changes h (tools/bake_roads.gd writes it back); gives back how many places moved.
func grade(line: PackedVector2Array, most := 0.15) -> int:
	var y := PackedFloat32Array()
	for p in line:
		y.append(_at(p))
	var was := y.duplicate()
	for n in 4000:
		var calm := true
		for i in y.size() - 1:
			var up := y[i + 1] - y[i]
			var over := absf(up) - most * line[i].distance_to(line[i + 1])
			if over > 0.02:
				calm = false
				var a := 0.0 if i == 0 else (1.0 if i == y.size() - 2 else 0.5)      # (both ends stay: a street, a road)
				y[i] += signf(up) * over * a
				y[i + 1] -= signf(up) * over * (1.0 - a)
		if calm:
			break
	var near := {}                                 # texel -> [metres off the road, the road's height there, how much it moved]
	var moved := 0
	for i in line.size() - 1:
		var f := maxf(absf(y[i] - was[i]), absf(y[i + 1] - was[i + 1]))
		if f < 0.05:
			continue
		moved += 1
		var c := _cell(line[i])
		for dj in range(-5, 6):
			for di in range(-5, 6):
				var t := c + Vector2i(di, dj)
				var m := _mid(t)
				var q := Geometry2D.get_closest_point_to_segment(m, line[i], line[i + 1])
				var d := m.distance_to(q)
				if d < 100.0 and (not near.has(t) or d < near[t][0]):
					near[t] = [d, lerpf(y[i], y[i + 1], line[i].distance_to(q) / line[i].distance_to(line[i + 1])), minf(1.0, f / 0.5)]
	for t in near:
		var e: Array = near[t]
		var k2: int = t.y * WideMap.N + t.x
		h[k2] = lerpf(h[k2], e[1], (1.0 - smoothstep(30.0, 100.0, e[0])) * e[2])
	return moved


## the height between the texels
func _at(p: Vector2) -> float:
	var q := (p - Vector2(WideMap.X0, WideMap.Z0)) / C - Vector2(0.5, 0.5)
	var c := Vector2i(q.floor())
	var f := q - q.floor()
	return lerpf(lerpf(_height(c), _height(c + Vector2i(1, 0)), f.x), lerpf(_height(c + Vector2i(0, 1)), _height(c + Vector2i(1, 1)), f.x), f.y)


## a sharp corner (a road that comes to a street's end from beside it) as an arc a long truck can take
static func _round(line: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array([line[0]])
	for i in range(1, line.size() - 1):
		var u := (line[i] - line[i - 1]).normalized()
		var v := (line[i + 1] - line[i]).normalized()
		var turn := u.angle_to(v)
		if absf(turn) < deg_to_rad(80.0):
			out.append(line[i])
			continue
		var cut := minf(line[i].distance_to(line[i - 1]), line[i].distance_to(line[i + 1])) * 0.5
		var c := line[i] - u * cut + u.orthogonal() * -signf(turn) * cut / tan(absf(turn) * 0.5)
		for j in 5:
			out.append(c + (line[i] - u * cut - c).rotated(turn * j / 4.0))
	out.append(line[-1])
	return out


## where two roads meet (at `at`): the corner drawn wide enough for a long truck, the rest of the line as it was
static func eased(line: PackedVector2Array, at: Vector2) -> PackedVector2Array:
	var p := PackedVector2Array()
	for q in even(line, 6.0):
		if q.distance_to(at) > 42.0:
			p.append(q)
	p = even(p, 6.0)
	for n in 20:
		var s := p.duplicate()
		for i in range(1, p.size() - 1):
			var k := 0.5 * (1.0 - smoothstep(60.0, 95.0, p[i].distance_to(at)))
			s[i] = p[i] * (1.0 - k) + (p[i - 1] + p[i + 1]) * 0.5 * k
		p = s
	return p


static func even(line: PackedVector2Array, gap: float) -> PackedVector2Array:
	var len := 0.0
	for i in line.size() - 1:
		len += line[i].distance_to(line[i + 1])
	var n := maxi(1, roundi(len / gap))
	var out := PackedVector2Array([line[0]])
	var left := len / n
	for i in line.size() - 1:
		var a := line[i]
		var d := a.distance_to(line[i + 1])
		while d >= left and out.size() < n:
			a = a.move_toward(line[i + 1], left)
			d -= left
			left = len / n
			out.append(a)
		left -= d
	out.append(line[-1])
	return out
