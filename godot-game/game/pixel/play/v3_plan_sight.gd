class_name V3PlanSight
extends RefCounted
## WHAT THE RAIDERS SEE, for the plan map, its preview and the plan as it runs (Grigor 12-24 06:28Z: "I don't see the
## field of view and how would sneaking work. Like what stuff on the map obstructs field of view and provide cover").
##  - A calm raider looks one way, V3Combat.VIEW_HALF to each side. Someone crouched is noticed within NEAR m, someone
##    upright within FAR m (less at night). Behind his back he only hears: LOW m crouched, LOUD m running.
##  - The land and everything solid cut his view by height: an eye at 1.6 m looks over a low rock and sees an upright
##    man behind it, not a crouched one. Brush hides who crouches in it, unless he is close.
##  - Nobody has to be told to sneak: they crouch where an upright man would be seen, and RUSH never crouches.
## A view is a fan of RAYS rays; each holds where the first dead ground starts, where it ends, and where the view ends.

const NEAR := V3Combat.SIGHT_LOW
const FAR := V3Combat.SIGHT
const LOW := 3.0
const LOUD := 12.0
const RAYS := 64
const EYE := 1.6
const TOP := [1.44, 0.88]             # how high the top of someone is: upright, crouched (V3Combat.blocked: stance x 0.8)
const HIDES := 0.95                   # cover lower than this hides nobody
const TALL := 1.6                     # from here on it hides an upright man
const BUSH := 0.4                     # V3Props' hide of brush good enough to crouch in
const BUSH_NEAR := 6.0

var run: V3PlanRun
var solids: Array = []                # [{pos, r, h, kind, pts: PackedVector2Array (world), rect?}]
var bushes: Array = []                # [Vector2]
var _at := Vector2.INF
var blocks: Array = []                # what stops a look: the solids, with each log or wood pile as its round pieces
var _shapes := {}                     # a thing -> its outline
var _covers: Array = []               # covers(), and what it was worked out for
var _covers_of := ""
var _fans := {}                       # who|stance -> {pos, face, fan}


func _init(r: V3PlanRun) -> void:
	run = r


func calm(f: Dictionary) -> bool:
	return f["state"] in ["calm", "warn"]


# ------------------------------------------------------------------ what stands round here
## gathers everything within 95 m of a point (once, till the point is 30 m off)
func find(at: Vector2, again := false) -> void:
	if not again and at.distance_to(_at) < 30.0:
		return
	_at = at
	solids = []
	blocks = []
	bushes = []
	_fans = {}
	_covers_of = ""
	var reach := 95.0
	var cb = run.combat()
	if cb != null and at.distance_to(cb.CAMP) < reach + 20.0:
		for c in cb.cover:
			_round(c["pos"], c["r"], c["h"], "box")
	var props = run.play.props
	var things := {}                                 # logs, wood piles, camp gear: many round pieces each (v3_props.gd)
	if props != null:
		for e in props.near(at, reach):
			if at.distance_to(e["pos"]) > reach:
				continue
			if e.get("body", false):
				var key: String = (e["fkey"] as String).get_slice("#", 0)
				if not things.has(key):
					things[key] = []
				things[key].append(e)
				continue
			if e["cls"] in ["rock", "trunk"]:
				_round(e["pos"], e["r"], e["h"], e["cls"])
			elif float(e["hide"]) >= BUSH and not props.flat.has(e["fkey"]):
				bushes.append(e["pos"])
	for r in run.main.scatter.solids:
		var rc: Rect2 = r
		if at.distance_to(rc.get_center()) < reach:
			solids.append({"pos": rc.get_center(), "r": rc.size.length() * 0.5, "h": 9.0, "kind": "wall", "rect": rc,
				"pts": PackedVector2Array([rc.position, Vector2(rc.end.x, rc.position.y), rc.end, Vector2(rc.position.x, rc.end.y)])})
	blocks = solids.duplicate()
	for key in things:
		_thing(key, things[key])


## one thing made of round pieces: drawn, searched and hidden behind as a whole, looked past piece by piece
func _thing(key: String, es: Array) -> void:
	var box := Rect2(es[0]["pos"], Vector2.ZERO)
	var h := 0.0
	for e in es:
		box = box.expand(e["pos"])
		h = maxf(h, e["h"])
		blocks.append({"pos": e["pos"], "r": e["r"], "h": e["h"], "kind": "part"})
	var mid := box.get_center()
	if solids.any(func(b): return b["kind"] == "wall" and (b["rect"] as Rect2).has_point(mid)):
		return                                         # the map shows it already, as that wall or building
	var r := 0.0
	for e in es:
		r = maxf(r, mid.distance_to(e["pos"]) + float(e["r"]))
	key += "#%d" % es.size()
	if not _shapes.has(key):
		_shapes[key] = outline(es)
	for pts in _shapes[key]:
		solids.append({"pos": mid, "r": r, "h": h, "kind": "thing", "pts": pts, "parts": es, "first": pts == _shapes[key][0]})


## the outline(s) of round pieces: the simple shape round all of them, or their true edge when that would cover open ground
static func outline(es: Array) -> Array:
	var all := PackedVector2Array()
	var union: Array = []
	for e in es:
		var o := PackedVector2Array()
		for i in 8:
			o.append((e["pos"] as Vector2) + Vector2.from_angle(TAU * (i + 0.5) / 8) * maxf(float(e["r"]) * 1.12, 0.35))
		all.append_array(o)
		# joined with every shape so far that it touches
		var rest: Array = []
		for u in union:
			var m := Geometry2D.merge_polygons(o, u).filter(func(q): return not Geometry2D.is_polygon_clockwise(q))
			if m.size() == 1:
				o = m[0]
			else:
				rest.append(u)
		union = rest + [o]
	var hull := Geometry2D.convex_hull(all)
	hull.remove_at(hull.size() - 1)                  # it repeats the first point
	var area := 0.0
	for u in union:
		area += _area(u)
	return [hull] if _area(hull) < area * 1.35 else union


static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		a += p[i].cross(p[(i + 1) % p.size()])
	return absf(a) * 0.5


## metres from a point to the edge of this thing (below zero = in it)
static func gap(b: Dictionary, p: Vector2) -> float:
	var d := p.distance_to(b["pos"]) - float(b["r"])
	if b["kind"] == "thing" and d < 12.0:
		d = INF
		for e in b["parts"]:
			d = minf(d, p.distance_to(e["pos"]) - float(e["r"]))
	return d


## metres from its middle to its edge this way
static func edge(b: Dictionary, way: Vector2) -> float:
	if b["kind"] != "thing" or way == Vector2.ZERO:
		return b["r"]
	var out := 0.0
	for e in b["parts"]:
		var d: Vector2 = e["pos"] - b["pos"]
		if absf(d.cross(way)) < float(e["r"]) + 0.4:
			out = maxf(out, d.dot(way) + float(e["r"]))
	return out


func _round(p: Vector2, r: float, h: float, kind: String) -> void:
	var pts := PackedVector2Array()
	var n := {"rock": 7, "trunk": 6, "box": 4}[kind] as int
	var a0 := fposmod(p.x * 1.7 + p.y * 0.9, TAU)
	for i in n:
		var k := 1.0 if kind != "rock" else 0.86 + 0.22 * sin(i * 2.4 + p.y)
		pts.append(p + Vector2.from_angle((PI * 0.25 if kind == "box" else a0) + TAU * i / n) * maxf(r, 0.35) * k)
	solids.append({"pos": p, "r": r, "h": h, "kind": kind, "pts": pts})


## metres along a ray till it is well into this thing (its own near side stays lit), 0 = it misses
static func ray(o: Vector2, dir: Vector2, b: Dictionary) -> float:
	var d: Vector2 = b["pos"] - o
	if b["kind"] != "wall":
		var along := d.dot(dir)
		return along + float(b["r"]) * 0.5 if along > 0.0 and absf(d.cross(dir)) < float(b["r"]) * 0.85 else 0.0
	var rc: Rect2 = b["rect"]
	var t0 := 0.0
	var t1 := INF
	for ax in 2:
		if absf(dir[ax]) < 0.0001:
			if o[ax] < rc.position[ax] or o[ax] > rc.end[ax]:
				return 0.0
			continue
		var a := (rc.position[ax] - o[ax]) / dir[ax]
		var c := (rc.end[ax] - o[ax]) / dir[ax]
		t0 = maxf(t0, minf(a, c))
		t1 = minf(t1, maxf(a, c))
	return (t0 + t1) * 0.5 if t1 > t0 else 0.0


# ------------------------------------------------------------------ a raider's view
func reach(low: bool) -> float:
	return (NEAR if low else FAR) * run.combat().range_k()


## his fan for people upright or crouched: [Vector3(dead ground from, to, end of view)] left to right
func fan(who: String, pos: Vector2, face: Vector2, low: bool) -> PackedVector3Array:
	var key := who + ("|low" if low else "|up")
	var had = _fans.get(key)
	if had != null and (had["pos"] as Vector2).distance_to(pos) < 0.4 and (had["face"] as Vector2).dot(face) > 0.998:
		return had["fan"]
	find(pos if _at == Vector2.INF else _at)
	var ground = run.main.ground
	var top: float = TOP[1 if low else 0]
	var far := reach(low)
	var y0: float = ground.height_at(pos.x, pos.y) + EYE
	var out := PackedVector3Array()
	var dirs := PackedVector2Array()
	var half := deg_to_rad(run.combat().VIEW_HALF)
	var a0 := face.angle() - half
	for i in RAYS:
		var dir := Vector2.from_angle(a0 + half * 2.0 * (i + 0.5) / RAYS)
		dirs.append(dir)
		var end := far
		var rise := -INF
		var s := 3.0
		while s < far:                               # past a rise of the land
			var p := pos + dir * s
			var h: float = ground.height_at(p.x, p.y) - y0
			if (h + top) / s < rise:
				end = s - 1.5
				break
			rise = maxf(rise, h / s)
			s += 3.0
		out.append(Vector3(end, end, end))
	for b in blocks:
		var d: Vector2 = b["pos"] - pos
		var L := d.length()
		var r: float = b["r"]
		var h: float = b["h"]
		if h < HIDES or h <= top or L - r > far or L < r + 0.4:
			continue
		var side := asin(clampf(r / L, 0.0, 1.0))
		var mid := wrapf(d.angle() - a0 - half, -PI, PI) + half
		var from := maxi(0, floori((mid - side) / (half * 2.0) * RAYS))
		var to := mini(RAYS - 1, ceili((mid + side) / (half * 2.0) * RAYS))
		for i in range(from, to + 1):
			var hit := ray(pos, dirs[i], b)
			var v := out[i]
			if hit <= 0.0 or hit >= v.z:
				continue
			# he sees over it again further on
			var over := INF if h >= TALL else hit * (EYE - top) / (EYE - h)
			if over >= v.z:
				v.z = hit
				v.x = minf(v.x, hit)
				v.y = minf(v.y, hit)
			elif v.x >= v.y:
				v.x = hit
				v.y = over
			else:
				v.x = minf(v.x, hit)
				v.y = maxf(v.y, over)
			out[i] = v
	_fans[key] = {"pos": pos, "face": face, "fan": out}
	return out


## does this raider notice someone here (he must be calm: once they know, they look everywhere)
func sees(who: String, pos: Vector2, face: Vector2, p: Vector2, low: bool) -> bool:
	var d := p.distance_to(pos)
	if d < (LOW if low else LOUD):
		return true
	if d > reach(low):
		return false
	var half := deg_to_rad(run.combat().VIEW_HALF)
	var a := face.angle_to(p - pos)
	if absf(a) >= half:
		return false
	var v := fan(who, pos, face, low)[clampi(int((a + half) / (half * 2.0) * RAYS), 0, RAYS - 1)]
	if d >= v.z or d >= v.x and d <= v.y:
		return false
	return not (low and d > BUSH_NEAR and bushes.any(func(b): return p.distance_to(b) < 1.3))


## any calm raider of these: id -> {pos, face, state}
func seen(foes: Dictionary, p: Vector2, low: bool) -> bool:
	for id in foes:
		var f: Dictionary = foes[id]
		if calm(f) and sees(id, f["pos"], f["face"], p, low):
			return true
	return false


# ------------------------------------------------------------------ cover to go to
## the side of this thing they can't see
func behind(b: Dictionary) -> Vector2:
	var foe := Vector2.INF
	for id in run.foes():
		var q: Vector2 = run.spotted[id]["pos"]
		if q.distance_to(b["pos"]) < foe.distance_to(b["pos"]):
			foe = q
	if foe == Vector2.INF:
		return b["pos"]
	var way := ((b["pos"] as Vector2) - foe).normalized()
	return b["pos"] + way * (edge(b, way) + 0.7)


## can someone crouch behind this? (walls count as walls, not as cover to go to)
static func usable(b: Dictionary) -> bool:
	return float(b["h"]) >= 1.1 and b["kind"] != "wall" and float(b["r"]) >= 0.5 and b.get("first", true)


## all the cover round here with room to stand behind it: [{b, way}], way = towards the side the raiders can't see
## (zero while nobody knows of any raider: then every side is as good). Worked out again only when a raider moved.
func covers() -> Array:
	var of := str(_at)
	for id in run.foes():
		of += "%s%s" % [id, (run.spotted[id]["pos"] as Vector2).round()]
	if of != _covers_of:
		_covers_of = of
		_covers = []
		for b in solids:
			if not usable(b):
				continue
			var spot := behind(b)
			var way: Vector2 = (spot - (b["pos"] as Vector2)).normalized()
			if way == Vector2.ZERO or run.crew()._open(run._v3(spot)):
				_covers.append({"b": b, "way": way})
	return _covers


## something to crouch behind, its edge within `far` of a point; null = none
func cover_at(p: Vector2, far: float, taken := []) -> Variant:
	var best = null
	for b in solids:
		var d := gap(b, p)
		if d < far and usable(b) and not b in taken:
			far = d
			best = b
	return best


## a good place to wait near p: how much of the sentry's round looks at it, then how far it is. Behind something, in
## brush, or further away from the raiders (`out` points away from them).
func hide_near(p: Vector2, out: Vector2, round_: Array, not_near: Array) -> Vector2:
	var best := p
	var bw := INF
	var spots := []
	for b in solids:
		if usable(b) and p.distance_to(b["pos"]) < 11.0:
			spots.append(behind(b))
	spots += bushes.filter(func(b): return p.distance_to(b) < 8.0)
	var open_from := spots.size()
	for k in 8:
		spots.append(p + out * 1.5 * k)
	for k in spots.size():
		var q: Vector2 = spots[k]
		if not_near.any(func(o): return q.distance_to(o) < 2.5) or not run.crew()._open(run._v3(q)):
			continue
		var w := p.distance_to(q) * 0.12
		for i in round_.size():
			var o: Vector2 = round_[i]["pos"]
			var face: Vector2 = round_[i]["face"]
			# in the open only distance counts: a crate's thin shadow is gone two steps further on his
			# round. Behind cover it must hide them a little to each side too, for the same reason.
			var side := (q - o).normalized().orthogonal() * 0.45
			if [q, q + side, q - side].any(func(e): return sees("round%d" % i, o, face, e, true)) if k < open_from else (o.distance_to(q) < reach(true) + 1.0 and absf(face.angle_to(q - o)) < 1.1):
				w += 3.0
		for id in run.foes():
			var f: Dictionary = run.spotted[id]
			if f["round"].is_empty() and sees(id, f["pos"], f["face"], q, true):
				w += 6.0
		if w < bw:
			bw = w
			best = q
	return best
