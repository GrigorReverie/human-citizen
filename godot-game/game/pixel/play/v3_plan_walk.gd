class_name V3PlanWalk
extends RefCounted
## WHERE NOBODY CAN WALK, for the plan map (Grigor 12-25 20:18Z: "in plan, I should be able to see anything that the squad
## members won't be able to go around"). It has no rules of its own: every answer is main.walk_open (v3_walk.gd), the same one their
## walking uses, so the map and their feet agree and whatever starts to block them shows here by itself.
##
## Asking for every half metre of the view would take a phone seconds, so it looks where things are first: at each thing
## the map knows, then on a 2 m lattice, then on a 1 m one, and spreads out from each shut cell it finds. A few
## milliseconds a frame; what is near the middle of the view is there at once.

const N := 320                        # cells a side
const CELL := 0.5                     # metres

var run: V3PlanRun
var tex: ImageTexture
var origin := Vector2.INF             # the picture's corner in the world
var _is := PackedByteArray()          # 0 = not looked at, 1 = open, 2 = shut
var _pic := PackedByteArray()         # what the shader gets: 255 = shut, and the map has no picture of its own for it
var _own := PackedByteArray()         # 1 = here the map draws a rock, a crate or a wall itself
var _todo: Array[Vector2i] = []       # cells next to a shut one
var _known: Array = []                # points inside the things the map knows
var _at := 0                          # the pass over the open ground: 2 m apart, 1 m apart, done
var _ring := 0
var _ring_k := 0
var _dirty := false


func _init(r: V3PlanRun) -> void:
	run = r
	_pic.resize(N * N)
	tex = ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_L8, _pic))


## start on the land round a point (solids: V3PlanSight.solids)
func find(at: Vector2, solids: Array) -> void:
	origin = ((at / CELL).round() - Vector2(N, N) * 0.5) * CELL
	_is = PackedByteArray()
	_is.resize(N * N)
	_pic = PackedByteArray()
	_pic.resize(N * N)
	_todo = []
	_known = []
	_at = 0
	_ring = 0
	_ring_k = 0
	_dirty = true
	_own = PackedByteArray()
	_own.resize(N * N)
	for b in solids:
		if b["kind"] == "thing":
			if b["first"]:
				for e in b["parts"]:
					_mark(e)
					_known.append(e["pos"])
			continue
		_mark(b)
		if b["kind"] != "wall":
			_known.append(b["pos"])
			continue
		var rc: Rect2 = b["rect"]             # a wall can be thinner than a cell: ask inside it, all along
		var nx := maxi(1, ceili(rc.size.x / CELL))
		var nz := maxi(1, ceili(rc.size.y / CELL))
		for i in nx:
			for j in nz:
				if i == 0 or j == 0 or i == nx - 1 or j == nz - 1:
					_known.append(rc.position + rc.size * Vector2((i + 0.5) / nx, (j + 0.5) / nz))
	_known.sort_custom(func(a, b): return at.distance_squared_to(a) > at.distance_squared_to(b))      # the nearest last: taken first


func done() -> bool:
	return _todo.is_empty() and _known.is_empty() and _at >= 2


## look on for this long; true when the picture changed
func step(usec: int) -> bool:
	if origin == Vector2.INF or done():
		return _show()
	var till := Time.get_ticks_usec() + usec
	while not done():
		for _k in 8:
			_one()
		if Time.get_ticks_usec() > till:
			break
	return _show()


func _one() -> void:
	if not _todo.is_empty():
		var c: Vector2i = _todo.pop_back()
		_ask(c, _mid(c))
	elif not _known.is_empty():
		var p: Vector2 = _known.pop_back()
		_ask(Vector2i(((p - origin) / CELL).floor()), p)
	elif _at < 2:
		# rings round the middle, first 2 m apart, then 1 m
		var gap := 4 if _at == 0 else 2
		var r := _ring * gap
		var side := 2 * _ring
		var c := Vector2i(N / 2, N / 2)
		if _ring > 0:
			var k := (_ring_k % side) * gap
			c += [Vector2i(k - r, -r), Vector2i(r, k - r), Vector2i(r - k, r), Vector2i(-r, r - k)][_ring_k / side]
		_ring_k += 1
		if _ring_k >= side * 4:
			_ring_k = 0
			_ring += 1
			if _ring * gap > N / 2:
				_ring = 0
				_at += 1
		_ask(c, _mid(c))


const BY := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


## is a cell beside this one hatched
func _near(c: Vector2i, what: int) -> bool:
	for d in BY:
		var q: Vector2i = c + d
		if q.x >= 0 and q.y >= 0 and q.x < N and q.y < N and _pic[q.y * N + q.x] == what:
			return true
	return false


## hatched, and with it any shut cells it touches that were left to the rock's own picture
func _hatch(c: Vector2i) -> void:
	var l: Array[Vector2i] = [c]
	while not l.is_empty():
		var q: Vector2i = l.pop_back()
		_pic[q.y * N + q.x] = 255
		for d in BY:
			var e: Vector2i = q + d
			if e.x >= 0 and e.y >= 0 and e.x < N and e.y < N and _is[e.y * N + e.x] == 2 and _pic[e.y * N + e.x] == 0:
				l.append(e)
	_dirty = true


## the map draws this thing itself: no hatching on top of it
func _mark(b: Dictionary) -> void:
	var rc: Rect2 = (b["rect"] as Rect2).grow(0.8) if b.get("kind", "") == "wall" else Rect2(b["pos"], Vector2.ZERO).grow(float(b["r"]) + 1.0)
	var a := Vector2i(((rc.position - origin) / CELL).floor()).clampi(0, N - 1)
	var e := Vector2i(((rc.end - origin) / CELL).floor()).clampi(0, N - 1)
	for j in range(a.y, e.y + 1):
		for i in range(a.x, e.x + 1):
			_own[j * N + i] = 1


func _mid(c: Vector2i) -> Vector2:
	return origin + (Vector2(c) + Vector2(0.5, 0.5)) * CELL


func _ask(c: Vector2i, p: Vector2) -> void:
	if c.x < 0 or c.y < 0 or c.x >= N or c.y >= N:
		return
	var i := c.y * N + c.x
	if _is[i] == 2:
		return
	if run.open_at(p):
		_is[i] = maxi(_is[i], 1)
		return
	_is[i] = 2
	if _own[i] == 0:
		_hatch(c)
	elif _near(c, 255):
		_hatch(c)                         # a rock that stands against something big is part of it
	for d in BY:
		var q: Vector2i = c + d
		if q.x >= 0 and q.y >= 0 and q.x < N and q.y < N and _is[q.y * N + q.x] == 0:
			_todo.append(q)


func _show() -> bool:
	if not _dirty:
		return false
	_dirty = false
	tex.update(Image.create_from_data(N, N, false, Image.FORMAT_L8, _pic))
	return true


## for the tests: is this point marked as shut
func shut(p: Vector2) -> bool:
	var c := Vector2i(((p - origin) / CELL).floor())
	return c.x >= 0 and c.y >= 0 and c.x < N and c.y < N and _is[c.y * N + c.x] == 2
