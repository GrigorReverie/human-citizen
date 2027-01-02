extends RefCounted
## Everyone who walks finds their way with this one helper (Grigor 12-25 20:18Z: "Path finding for npc and needs to
## be better"; 12-30 05:17Z: "pathing for when I tap a place to go to to be better and not have my character run into
## walls ... And npc should be the same"): the captain's taps, the squad, the raiders, Kesh and the town's people. One answer to
## "can someone stand here" (open), shared with the plan map, so what the map shows shut is what they walk round.
##   open(p)            the ground at p takes a person: nothing solid there, not deep water
##   clear(a, b)        a straight walk from a to b crosses nothing
##   route(a, b)        the whole way round, now: the corners where the line turns, [] when there is none close by
##   steer(id, p, goal) where to head now: the goal when the way is clear, else the next corner of a route planned
##                      ahead (before they walk into the rock, not after), re-planned when the goal moves, they stray
##                      or something (the rover, a tent) comes to stand in the way
##   lead(p, goal)      the same for the captain, with his own rules (too steep, swimming, the cave's drops): {aim, left, wait}
## How: A* on a half-metre grid (a door leaves 0.76 m for his middle: a 1 m grid missed it one time in four). Walls cost a
## little to brush past, wading and steep ground cost more, so the way keeps to the middle of an alley and takes the bridge.
## Phone cost: what stands on a cell is asked once and remembered (_tiles) until something solid changes; searches run a
## slice a frame (SLICE_US for everybody together, CAP_US for his), one after the other.

var main: Node3D
const C := 0.5                   ## m, one grid cell
const WIN := 144.0               ## m, the widest piece of land one search looks at; further goals are walked in stretches
const STRETCH := 55.0            ## m of a long walk planned at a time
const ROOM := 18.0               ## m to the sides a way round may use
const SEEN := 9000               ## cells looked at before giving up
const SLICE_US := 1200           ## a frame, for all the searches of the squad and the others
const CAP_US := 9000             ## a frame, for the captain's (he stands waiting for it)
const RECHECK := 0.25            ## s between straight-line checks per walker
const REPLAN_GOAL := 1.5         ## m the goal may move before the route is planned again
const RETRY := 2.0               ## s before a way that wasn't there is looked for again
const LOOK := 60.0               ## m: goals further off than this are never "in plain sight"
const PARTIAL := 17.6            ## m: nearer than this "as close as I can get" is no answer for route()
const UP := 0.9                  ## rise over run he can't climb (V3Ground.UP_MAX 42 deg)
const DOWN := 1.42               ## ... or go down (DOWN_MAX 55 deg)
const FOLK_UP := 1.0             ## for the others steep is a poor way, not a wall: they are not held by it
const SOLID := 1
const DEEP := 2
const WET := 4
const DECK := 8
const CAVE := 16
const HOT := 64                  ## a thin lava stream, or the burning edge of a wide one
const SHIP := 32                 ## up her ramp or in her hold: only stepped onto where the floors meet

var swim := false                ## set round a swimmer's own steps (V3Crew): deep water is open to them
var stats := {"routes": 0, "seen": 0, "us": 0, "worst": 0, "cells": 0, "tiles": 0}     ## for the tests

var _st := {}                    ## id -> {goal, path, chk, clear, retry, job}
var _jobs: Array = []            ## the others' searches, first come first served
var _frame := -1
var _tiles := {}                 ## packed tile (16 m) -> Tile: what is on its cells
var _lt: Tile = null             ## the tile asked last (most questions come next to each other)
var _lk := -1
var _sig := []
var _land_sig := []
var _rv := false                 ## the rover stands about (asked fresh: she moves)
var _rp := Vector2.ZERO


func _init(m: Node3D) -> void:
	main = m


func open(p: Vector3) -> bool:
	return (swim or main.ground.kinds_at(p.x, p.z).g < V3Surface.DEEP_G) and not main._solid(p)


# ------------------------------------------------------------------ the land, cell by cell
static func cell(v: float) -> int:
	return floori(v / C)


## 32 x 32 cells. Solid things are drawn onto it all at once (asking main._solid cell by cell walks every wall in the
## valley each time: 20 us, this is 1); water and heights are asked for a cell when somebody comes by
class Tile:
	var f := PackedByteArray()            # UNSEEN, or the cell's flags without SOLID
	var h := PackedFloat32Array()
	var s := PackedByteArray()            # SOLID or 0; empty = to be drawn
	var ask := false                      # by the ship, a wreck or the cave: their outlines have their own rules, ask main

	func _init() -> void:
		f.resize(1024)
		f.fill(UNSEEN)
		h.resize(1024)


const UNSEEN := 255


# the tiles the cave lies under
static var CX0 := 0
static var CX1 := 0
static var CZ0 := 0
static var CZ1 := 0


static func cave_tiles() -> void:
	CX0 = floori((CaveSite.rect.position.x - 4.0) / 16.0)
	CX1 = floori((CaveSite.rect.end.x + 4.0) / 16.0)
	CZ0 = floori((CaveSite.rect.position.y - 4.0) / 16.0)
	CZ1 = floori((CaveSite.rect.end.y + 4.0) / 16.0)


static func _key(tx: int, tz: int) -> int:
	return (tx + 0x8000) << 16 | (tz + 0x8000)


func _tile(tx: int, tz: int) -> Tile:
	var k := _key(tx, tz)
	if main.scatter.below and tx >= CX0 and tx <= CX1 and tz >= CZ0 and tz <= CZ1:
		k |= 1 << 40                          # the cave under this land is another place
	if k == _lk:
		return _lt
	var t: Tile = _tiles.get(k)
	if t == null:
		t = Tile.new()
		_tiles[k] = t
	if t.s.is_empty():
		_draw(t, tx, tz)
	_lk = k
	_lt = t
	return t


func _draw(t: Tile, tx: int, tz: int) -> void:
	stats["tiles"] += 1
	t.s.resize(1024)
	var o := Vector2(tx, tz) * 16.0
	var area := Rect2(o, Vector2(16, 16))
	t.ask = CaveSite.rect.grow(4.0).intersects(area) or area.grow(45.0).has_point(ValleyMap.WRECK)
	var dw: Vector3 = main.land.dune_wreck()
	t.ask = t.ask or area.grow(45.0).has_point(Vector2(dw.x, dw.z))
	if main._parked:
		t.ask = t.ask or area.grow(float(main.sk.near) + 5.0).has_point(Vector2(main._ship_at.x, main._ship_at.z))
	for e in main.fleet.standing():
		t.ask = t.ask or area.grow(float(e[1].near) + 5.0).has_point(Vector2(e[0].x, e[0].z))
	if t.ask:
		t.s.fill(UNSEEN)                      # each cell asked when somebody comes by (but for what is drawn below)
	for r in main.scatter.solids:
		if not area.intersects(r):
			continue
		# the cells whose middle is in it
		var x0 := maxi(0, ceili((r.position.x - o.x) / C - 0.5))
		var z0 := maxi(0, ceili((r.position.y - o.y) / C - 0.5))
		var x1 := mini(31, ceili((r.end.x - o.x) / C - 0.5) - 1)
		var z1 := mini(31, ceili((r.end.y - o.y) / C - 0.5) - 1)
		for z in range(z0, z1 + 1):
			for x in range(x0, x1 + 1):
				t.s[z * 32 + x] = SOLID
	if main.play != null and main.play.props != null:
		for e in main.play.props.rounds(area):       # Vector3(x, z, reach)
			var x0 := maxi(0, ceili((e.x - e.z - o.x) / C - 0.5))
			var z0 := maxi(0, ceili((e.y - e.z - o.y) / C - 0.5))
			var x1 := mini(31, floori((e.x + e.z - o.x) / C - 0.5))
			var z1 := mini(31, floori((e.y + e.z - o.y) / C - 0.5))
			for z in range(z0, z1 + 1):
				for x in range(x0, x1 + 1):
					var dx: float = o.x + (x + 0.5) * C - e.x
					var dz: float = o.y + (z + 0.5) * C - e.y
					if dx * dx + dz * dz < e.z * e.z:
						t.s[z * 32 + x] = SOLID


## once a frame: forget what stood there when something solid came, went or moved
func _fresh() -> void:
	var f := Engine.get_process_frames()
	if f == _frame:
		return
	_frame = f
	var r = main.rover
	_rv = r != null and not r.aboard and r.has_method("blocks")
	if _rv:
		_rp = Vector2(r.position.x, r.position.z)
	var props = main.play.props if main.play != null else null
	var ls := [main._parked, main._ship_at, main.ramp_open, main.sk.id, "" if main.sk.decks == null else main.sk.decks.level, main.scatter.cave.get("falls", false), CaveSite.id, main.sights_turn, main.fleet.standing().map(func(e): return e[0])]
	if ls != _land_sig or _tiles.size() > 400:
		_land_sig = ls
		cave_tiles()
		_tiles.clear()
		_lk = -1
	var sig := [main.scatter.solids.hash(), props.version if props != null else 0]
	if sig != _sig:
		_sig = sig
		_lk = -1
		for k in _tiles:
			_tiles[k].s = PackedByteArray()


func _at(ix: int, iz: int) -> int:
	var t := _tile(ix >> 5, iz >> 5)
	var i := (iz & 31) * 32 + (ix & 31)
	var v := t.f[i]
	if v == UNSEEN:
		v = _ask(t, i, (ix + 0.5) * C, (iz + 0.5) * C)
	var s := t.s[i]
	if s == UNSEEN:
		s = SOLID if main._solid_shapes(Vector3((ix + 0.5) * C, t.h[i], (iz + 0.5) * C)) else 0
		t.s[i] = s
	v |= s
	if _rv and v & SOLID == 0:
		var rx := (ix + 0.5) * C
		var rz := (iz + 0.5) * C
		if absf(rx - _rp.x) < 5.0 and absf(rz - _rp.y) < 5.0 and not (main.scatter.below and v & CAVE) and main.rover.blocks(Vector3(rx, t.h[i], rz)):
			return v | SOLID
	return v


func _ask(t: Tile, i: int, x: float, z: float) -> int:
	stats["cells"] += 1
	var g: float = main.ground.kinds_at(x, z).g
	var h: float = main.ground.height_at(x, z)
	var v := 0
	if g > 0.06:
		if not is_nan(main.scatter.deck_y(x, z)):
			v = DECK
		else:
			v = DEEP | WET if g >= V3Surface.DEEP_G else WET
	if t.ask and not main.scatter.cave.is_empty() and CaveSite.rect.grow(4.0).has_point(Vector2(x, z)):
		v |= CAVE
		h += main.scatter.cave_floor_dy(x, z)
		var w: float = main.scatter.cave_water(x, z)
		if not is_nan(w):
			v |= DEEP | WET if w - main.scatter.cave_floor_dy(x, z) > 1.2 else WET
	if t.ask and main.in_ship(Vector3(x, h, z)) != "":
		v |= SHIP
	if main.land.past_edge(Vector3(x, h, z)):
		v |= SOLID
	if main.ground.planet != null and main.ground.planet_w(x, z) >= 1.0:
		if main.ground.planet.sights.barred(x, z):
			v |= SOLID                       # deep lava, boiling mud
		elif main.ground.planet.sights.heat(x, z) > 0.6:
			v |= HOT                         # a red stream, or too near a wide one: only when there is no way round
	t.f[i] = v
	t.h[i] = h
	return v


func _h(ix: int, iz: int) -> float:
	var t := _tile(ix >> 5, iz >> 5)
	var i := (iz & 31) * 32 + (ix & 31)
	if t.f[i] == UNSEEN:
		_ask(t, i, (ix + 0.5) * C, (iz + 0.5) * C)
	return t.h[i]


## may he step from one cell to the next (dn: how far apart, m)? The slope rules of V3Ground.step and the cave's own
func _step_ok(ax: int, az: int, fa: int, bx: int, bz: int, fb: int, dn: float) -> bool:
	var s := (_h(bx, bz) - _h(ax, az)) / dn
	if fa & CAVE and fb & CAVE:
		var a := Vector3((ax + 0.5) * C, 0, (az + 0.5) * C)
		var b := Vector3((bx + 0.5) * C, 0, (bz + 0.5) * C)
		return main.scatter.cave_step_ok(a, b) and (main.play == null or main.play.slide_ok(a, b))
	if (fa ^ fb) & SHIP:
		if absf(_h(bx, bz) - _h(ax, az)) > 0.14:
			return false
		for t in [0.12, 0.24, 0.36, 0.48, 0.6, 0.72, 0.84]:          # the ramp's rail is thinner than a cell
			if main._solid_shapes(Vector3((lerpf(ax, bx, t) + 0.5) * C, 0, (lerpf(az, bz, t) + 0.5) * C)):
				return false
		return true
	if s > UP and fa & WET == 0 or s < -DOWN:
		return main.play != null and not main.play.ground.ropes.is_empty() and not main.play.ground.rope_near(Vector3((bx + 0.5) * C, 0, (bz + 0.5) * C)).is_empty()
	return true


## a straight walk from a to b on the grid. cap: by the captain's rules; wide: with room for shoulders on both sides;
## dry: not into water when neither end stands in it
func sight(a: Vector2, b: Vector2, sw := false, cap := false, wide := false, dry := false) -> bool:
	var d := b - a
	var n := maxi(1, ceili(d.length() / 0.25))
	var side := d.orthogonal().normalized() * 0.4
	var lx := cell(a.x)
	var lz := cell(a.y)
	var lf := _at(lx, lz)
	var no := SOLID if sw else SOLID | DEEP
	var wet_ok := not dry or lf & WET != 0 or _at(cell(b.x), cell(b.y)) & WET != 0
	for i in range(1, n + 1):
		var q := a + d * (float(i) / n)
		var ix := cell(q.x)
		var iz := cell(q.y)
		if ix == lx and iz == lz:
			continue
		var f := _at(ix, iz)
		if f & no or (not wet_ok and f & WET) or f & HOT and not lf & HOT:
			return false
		if wide and i < n and (_at(cell(q.x + side.x), cell(q.y + side.y)) & no or _at(cell(q.x - side.x), cell(q.y - side.y)) & no):
			return false
		if cap:
			if not _step_ok(lx, lz, lf, ix, iz, f, C * (1.414 if ix != lx and iz != lz else 1.0)):
				return false
		elif absf(_h(ix, iz) - _h(lx, lz)) > FOLK_UP * C * 1.2:
			return false
		lx = ix
		lz = iz
		lf = f
	return true


## (as before: only what is solid or deep counts)
func clear(a: Vector3, b: Vector3) -> bool:
	_fresh()
	var d := Vector2(b.x - a.x, b.z - a.z)
	var n := maxi(1, ceili(d.length() / 0.25))
	var no := SOLID if swim else SOLID | DEEP
	for i in range(1, n + 1):
		var t := float(i) / n
		if _at(cell(a.x + d.x * t), cell(a.z + d.y * t)) & no:
			return false
	return true


# ------------------------------------------------------------------ one search
class Search:
	var w                            # the way-finder
	var cap := false
	var sw := false
	var under := false               # for a body in the cave (ValleyScatter.below)
	var a: Vector2
	var b: Vector2                   # where to: the goal, or open ground beside it, or a stretch of the way there
	var whole := true                # b is the goal itself or right beside it
	var found := false
	var done := false
	var seen := 0
	var path: Array = []             # Vector2 corners
	var ox := 0
	var oz := 0
	var nx := 0
	var nz := 0
	var g := PackedFloat32Array()
	var from := PackedInt32Array()
	var shut := PackedByteArray()
	var bk: Array = []               # open cells in buckets by cost, B a bucket: no heap to keep in order
	var bi := 0
	var s0 := 0
	var s1 := 0
	var best := 0
	var best_h := INF
	var bad := {}                    # cells he got stuck at
	const B := 0.5
	const DX := [1, -1, 0, 0, 1, 1, -1, -1]
	const DZ := [0, 0, 1, -1, 1, -1, 1, -1]

	func _init(walk, p: Vector2, goal: Vector2, is_cap: bool, swims: bool, stuck := {}) -> void:
		w = walk
		under = w.main.scatter.below
		a = p
		b = goal
		cap = is_cap
		sw = swims
		bad = stuck
		if a.distance_to(b) > w.STRETCH + 10.0:
			b = a + (b - a).normalized() * w.STRETCH
			whole = false
		b = w._beside(b, a, sw, bad)
		var m: float = w.ROOM
		var lo := Vector2(minf(a.x, b.x) - m, minf(a.y, b.y) - m)
		var hi := Vector2(maxf(a.x, b.x) + m, maxf(a.y, b.y) + m)
		ox = w.cell(lo.x)
		oz = w.cell(lo.y)
		nx = w.cell(hi.x) - ox + 1
		nz = w.cell(hi.y) - oz + 1
		g.resize(nx * nz)
		g.fill(INF)
		from.resize(nx * nz)
		shut.resize(nx * nz)
		var st: Vector2 = w._beside(a, a, sw, {}, 1.5)       # he may stand with a shoulder in a wall
		s0 = (w.cell(st.y) - oz) * nx + w.cell(st.x) - ox
		s1 = (w.cell(b.y) - oz) * nx + w.cell(b.x) - ox
		g[s0] = 0.0
		best = s0
		_put(0.0, s0)

	func _put(f: float, i: int) -> void:
		var k := int(f / B)
		while bk.size() <= k:
			bk.append(PackedInt32Array())
		bk[k].append(i)
		if k < bi:
			bi = k

	## carry on for usec microseconds; true once the way, or the lack of one, is known
	func step(usec: int) -> bool:
		if done:
			return true
		var till := Time.get_ticks_usec() + usec
		if not _pts.is_empty():
			return _pull(till)
		var gx := s1 % nx
		var gz := s1 / nx
		var no: int = w.SOLID if sw else w.SOLID | w.DEEP
		var n := 0
		var fl := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])
		var hl := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0])
		while true:
			while bi < bk.size() and bk[bi].is_empty():
				bi += 1
			if bi >= bk.size() or seen > w.SEEN:
				break
			var l = bk[bi]                   # (untyped: the bucket itself, not a copy)
			var c: int = l[l.size() - 1]
			l.resize(l.size() - 1)
			if shut[c] == 1:
				continue
			shut[c] = 1
			seen += 1
			n += 1
			if c == s1:
				found = true
				break
			var cx := c % nx
			var cz := c / nx
			var hx := absi(cx - gx)
			var hz := absi(cz - gz)
			var hh := maxi(hx, hz) + 0.414 * mini(hx, hz)
			if hh < best_h:
				best_h = hh
				best = c
			var wx := cx + ox
			var wz := cz + oz
			var fc: int = w._at(wx, wz)
			var tl: Tile = w._lt
			var ti := (wz & 31) * 32 + (wx & 31)
			var h0 := tl.h[ti]
			# what is round it (bit i = DX/DZ[i] is shut)
			var sides := 0
			# read straight off the tile where all eight lie on it (most do) and the rover is not near
			var mx := wx & 31
			var mz := wz & 31
			var near_rv: bool = w._rv and absf((wx + 0.5) * 0.5 - w._rp.x) < 6.0 and absf((wz + 0.5) * 0.5 - w._rp.y) < 6.0
			if mx > 0 and mx < 31 and mz > 0 and mz < 31 and not near_rv:
				for i in 8:
					var ni: int = ti + DX[i] + DZ[i] * 32
					var f := tl.f[ni]
					var sl := tl.s[ni]
					if f == 255 or sl == 255:
						f = w._at(wx + DX[i], wz + DZ[i])
					else:
						f |= sl
					fl[i] = f
					hl[i] = tl.h[ni]
					if f & no:
						sides |= 1 << i
			else:
				for i in 8:
					var f: int = w._at(wx + DX[i], wz + DZ[i])
					fl[i] = f
					hl[i] = w._h(wx + DX[i], wz + DZ[i])
					if f & no:
						sides |= 1 << i
			for i in 8:
				if sides & (1 << i):
					continue
				var x: int = cx + DX[i]
				var z: int = cz + DZ[i]
				if x < 0 or z < 0 or x >= nx or z >= nz:
					continue
				var j := z * nx + x
				if shut[j] == 1:
					continue
				var dn := 1.0
				if i >= 4:
					if sides & ((1 if DX[i] > 0 else 2) | (4 if DZ[i] > 0 else 8)):
						continue             # no cutting a wall's corner
					dn = 1.414
				var f2: int = fl[i]
				var s: float = absf(hl[i] - h0) / (dn * 0.5)
				if cap and (s > 0.85 or (f2 | fc) & 48) and not w._step_ok(wx, wz, fc, wx + DX[i], wz + DZ[i], f2, dn * 0.5):
					continue
				var cost := 1.0 + s * 0.8
				if s > 0.9:
					cost += 6.0
				if f2 & 2:
					cost += 3.0
				elif f2 & 4:
					cost += 0.8
				if f2 & 64:
					cost += 9.0              # lava: a long way round is better
				if sides != 0:
					cost += 0.7              # keep off the wall where there is room to
				if not bad.is_empty() and bad.has(Vector2i(wx + DX[i], wz + DZ[i])):
					cost += 40.0
				var ng := g[c] + dn * cost
				if ng < g[j]:
					g[j] = ng
					from[j] = c
					var ax := absi(x - gx)
					var az := absi(z - gz)
					_put(ng + (maxi(ax, az) + 0.414 * mini(ax, az)) * 1.15, j)
			if n & 7 == 0 and Time.get_ticks_usec() > till:
				return false
		_finish()
		return done or _pull(till)

	func _finish() -> void:
		done = true
		var e := s1 if found else best
		if e == s0:
			if found:
				path = [b]
			return
		var pts: Array = []
		while e != s0:
			pts.push_front(Vector2((e % nx + ox + 0.5) * 0.5, (e / nx + oz + 0.5) * 0.5))
			e = from[e]
		if found:
			pts[-1] = b
		pts.push_front(a)
		_pts = pts
		_good = 1
		done = false

	# pull it straight: from each corner to the furthest point in plain sight (doubling steps, then halving back). On a long
	# way these looks took 25 to 40 ms in one picture (01-02), so they keep to the same few ms as the search
	var _pts: Array = []
	var _pi := 0
	var _good := 1
	var _bad_j := -1
	var _stp := 2

	func _pull(till: int) -> bool:
		var n := _pts.size()
		while _pi < n - 1:
			if _bad_j < 0 and _good < n - 1:
				var j := mini(_pi + _stp, n - 1)
				if j <= _good:
					_bad_j = _good + 1
				elif _see(_pts[_pi], _pts[j]):
					_good = j
					_stp *= 2
				else:
					_bad_j = j
			elif _bad_j > _good + 1:
				var mid := (_good + _bad_j) >> 1
				if _see(_pts[_pi], _pts[mid]):
					_good = mid
				else:
					_bad_j = mid
			else:
				path.append(_pts[_good])
				_pi = _good
				_good = _pi + 1
				_bad_j = -1
				_stp = 2
				continue
			if Time.get_ticks_usec() > till:
				return false
		_pts = []
		done = true
		return true

	func _see(p: Vector2, q: Vector2) -> bool:
		if not w.sight(p, q, sw, cap, true, true):
			return false
		if not bad.is_empty():
			for c in bad:
				var m := (Vector2(c) + Vector2(0.5, 0.5)) * 0.5
				if Geometry2D.get_closest_point_to_segment(m, p, q).distance_to(m) < 0.4:
					return false
		return true


## q when someone can stand there, else the nearest open ground to it (a little rather on the side they come from)
func _beside(q: Vector2, p: Vector2, sw: bool, bad := {}, far := 9.0) -> Vector2:
	var no := SOLID if sw else SOLID | DEEP
	if _at(cell(q.x), cell(q.y)) & no == 0:
		return q
	var qx := cell(q.x)
	var qz := cell(q.y)
	var out := q
	var top := INF
	for r in range(1, ceili(far / C) + 1):
		if r * C > top:
			break
		for k in range(-r, r + 1):
			for e in [Vector2i(k, -r), Vector2i(k, r), Vector2i(-r, k), Vector2i(r, k)]:
				if _at(qx + e.x, qz + e.y) & no or bad.has(Vector2i(qx + e.x, qz + e.y)):
					continue
				var m := Vector2((qx + e.x + 0.5) * C, (qz + e.y + 0.5) * C)
				var v := m.distance_to(q) + 0.3 * m.distance_to(p)
				if v < top:
					top = v
					out = m
	return out


func _count(s: Search, us: int) -> void:
	stats["us"] += us
	stats["worst"] = maxi(stats["worst"], us)
	if s.done:
		stats["routes"] += 1
		stats["seen"] += s.seen


# ------------------------------------------------------------------ on the way
func forget(id) -> void:
	_st.erase(id)


## the others' searches, a slice a frame between them
var _worked := -1
func _work() -> void:
	var f := Engine.get_process_frames()
	if f == _worked:
		return
	_worked = f
	var t0 := Time.get_ticks_usec()
	while not _jobs.is_empty():
		var j: Search = _jobs[0]
		var left := SLICE_US - (Time.get_ticks_usec() - t0)
		if left < 150:
			break
		if j.get_reference_count() <= 2:       # nobody waits for it any more (this line's j and the list's)
			_jobs.pop_front()
			continue
		var t := Time.get_ticks_usec()
		var was: bool = main.scatter.below
		main.scatter.below = j.under
		var fin := j.step(left)
		main.scatter.below = was
		_count(j, Time.get_ticks_usec() - t)
		if fin:
			_jobs.pop_front()


## where to head now on the way from p to goal (see the top)
func steer(id, p: Vector3, goal: Vector3, delta: float) -> Vector3:
	_fresh()
	_work()
	var s: Dictionary = _st.get(id, {})
	if s.is_empty() or (s["goal"] as Vector3).distance_to(goal) > REPLAN_GOAL:
		var old: Array = s.get("path", [])
		s = {"goal": goal, "path": old, "chk": 0.0, "clear": true, "retry": 0.0, "job": null, "stale": not old.is_empty()}
		_st[id] = s
	return _follow(s, p, goal, delta, false)


func _follow(s: Dictionary, p: Vector3, goal: Vector3, delta: float, cap: bool) -> Vector3:
	var here := Vector2(p.x, p.z)
	var to := Vector2(goal.x, goal.z)
	var path: Array = s["path"]
	var sw: bool = s.get("swim", swim)
	s["wait"] = false
	s["chk"] = float(s["chk"]) - delta
	s["retry"] = float(s["retry"]) - delta
	if s["job"] != null and (s["job"] as Search).done:
		var j: Search = s["job"]
		s["job"] = null
		s["stale"] = false
		path = j.path.duplicate()
		if not cap and not j.found and here.distance_to(to) < PARTIAL:
			path = []                        # nothing leads there: their own unsticking takes over
		s["path"] = path
		s["whole"] = j.whole and j.found
		if path.is_empty() or not j.found:
			s["retry"] = RETRY
		if j.whole and j.found:
			s["end"] = j.b
	# round the corner: when he stands on it, or can already see past it
	while path.size() > 1 and (here.distance_to(path[0]) < 0.2 or here.distance_to(path[0]) < 1.6 and sight(here, path[1], sw, cap, here.distance_to(path[0]) > 0.5, true)):
		path.pop_front()
	if path.size() == 1 and here.distance_to(path[0]) < 0.35:
		path.pop_front()
		s["chk"] = 0.0
	if float(s["chk"]) <= 0.0:
		s["chk"] = RECHECK
		if here.distance_to(to) < LOOK and sight(here, to, sw, cap, cap, cap) and not s.has("bad"):
			path.clear()                     # the goal itself is in plain sight
			s["clear"] = true
			s["job"] = null
		elif path.is_empty() and s.has("end") and here.distance_to(s["end"]) < 0.6:
			s["clear"] = false               # right beside a goal that is itself inside something: that is as far as it goes
		else:
			s["clear"] = false
			var lost: bool = path.is_empty() or bool(s.get("stale", false)) or not _leg_ok(here, path[0], sw)
			if lost and s["job"] == null and float(s["retry"]) <= 0.0:
				_fresh()
				var j2 := Search.new(self, here, to, cap, sw, s.get("bad", {}))
				s["job"] = j2
				if not cap:
					_jobs.append(j2)
	if not path.is_empty():
		return Vector3(path[0].x, p.y, path[0].y)
	if s["job"] != null:
		s["wait"] = true
		if cap:
			return p                         # a moment's thought rather than a step into the wall
	return goal


## still working out the way, and something stands right in front: better to wait the moment
func thinking(id, p: Vector2) -> bool:
	var s: Dictionary = _st.get(id, {})
	return bool(s.get("wait", false)) and not sight(p, p.move_toward(Vector2(s["goal"].x, s["goal"].z), 1.5))


## how much further it goes past the corner steer() gave (0 on the last leg): someone who brakes for where they are going must
## not brake for a corner
func beyond(id) -> float:
	var path: Array = _st.get(id, {}).get("path", [])
	var l := 0.0
	for i in range(1, path.size()):
		l += (path[i - 1] as Vector2).distance_to(path[i])
	return l


## nothing has come to stand on the leg he is walking
func _leg_ok(here: Vector2, q: Vector2, sw: bool) -> bool:
	var d := q - here
	var n := maxi(1, ceili(minf(d.length(), 25.0) / 0.4))
	var no := SOLID if sw else SOLID | DEEP
	for i in range(2, n):
		var m := here + d * (float(i) / n)
		if _at(cell(m.x), cell(m.y)) & no:
			return false
	return true


## the captain's tap: {aim: head there now, left: m still to walk, wait: still working the way out, end: where he will stop}
func lead(p: Vector3, goal: Vector3, delta: float) -> Dictionary:
	_fresh()
	var sw: bool = main.play != null and main.play.can_swim()
	var s: Dictionary = _st.get("captain", {})
	if s.is_empty() or (s["goal"] as Vector3).distance_to(goal) > 0.01:
		s = {"goal": goal, "path": [], "chk": 0.0, "clear": true, "retry": 0.0, "job": null}
		_st["captain"] = s
	s["swim"] = sw
	var aim := _follow(s, p, goal, delta, true)
	if s["job"] != null:
		var t := Time.get_ticks_usec()
		(s["job"] as Search).step(CAP_US if FrameCap.rate() > 0.0 and FrameCap.rate() < 40.0 else CAP_US / 2)
		_count(s["job"], Time.get_ticks_usec() - t)
		if (s["job"] as Search).done:
			s["chk"] = RECHECK
			aim = _follow(s, p, goal, 0.0, true)
	var here := Vector2(p.x, p.z)
	var path: Array = s["path"]
	var left := here.distance_to(Vector2(goal.x, goal.z))
	if not path.is_empty():
		left = 0.0
		var at := here
		for q in path:
			left += at.distance_to(q)
			at = q
	elif not s["wait"] and not s["clear"]:
		# as near as he can get (a tap on a rock, a roof, over a drop); inside the cave he still tries it, its rope and
		# squeeze are his to walk into
		if s.has("end") and here.distance_to(s["end"]) < 0.8 or not main.scatter.in_cave(goal.x, goal.z):
			left = 0.0
	return {"aim": aim, "left": left, "wait": s["wait"], "end": s.get("end")}


## he got stuck on the way to aim: remember the spot and look for another way. False after a few: give it up
func stuck(p: Vector3, aim: Vector3) -> bool:
	var s: Dictionary = _st.get("captain", {})
	if s.is_empty():
		return false
	var tries := int(s.get("tries", 0)) + 1
	s["tries"] = tries
	if tries > 4:
		return false
	var d := Vector2(aim.x - p.x, aim.z - p.z).normalized()
	var bad: Dictionary = s.get("bad", {})
	for k in [0.35, 0.8]:
		for o in [-0.4, 0.0, 0.4]:
			var q: Vector2 = Vector2(p.x, p.z) + d * k + d.orthogonal() * o
			var c := Vector2i(cell(q.x), cell(q.y))
			if c != Vector2i(cell(p.x), cell(p.z)):
				bad[c] = true
	s["bad"] = bad
	s["path"] = []
	s["job"] = null
	s["chk"] = 0.0
	s["retry"] = 0.0
	return true


# ------------------------------------------------------------------ all at once
## a way round, worked out now: the corners where the line turns, or [] when no way is found close by
func route(a: Vector3, b: Vector3) -> Array:
	_fresh()
	var t := Time.get_ticks_usec()
	var s := Search.new(self, Vector2(a.x, a.z), Vector2(b.x, b.z), false, swim)
	while not s.step(100000):
		pass
	_count(s, Time.get_ticks_usec() - t)
	var out := []
	if not s.found and Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) < PARTIAL:
		return out
	if s.whole and s.b.distance_to(Vector2(b.x, b.z)) > 1.6:
		return out                           # b is deep inside something
	for q in s.path:
		out.append(Vector3(q.x, a.y, q.y))
	if s.found and s.whole and not out.is_empty():
		out[-1] = b
	return out


## a step for someone who would otherwise walk through things: the way nearest to dir that is open, or ZERO
func side_step(p: Vector2, dir: Vector2, step: float) -> Vector2:
	_fresh()
	if _at(cell(p.x), cell(p.y)) & SOLID:
		return dir                           # already in something (a doorway's edge): out is any way
	for turn in [0.0, 0.6, -0.6, 1.2, -1.2, 1.7, -1.7]:
		var dd := dir.rotated(turn)
		var q := p + dd * maxf(step, 0.12)
		if _at(cell(q.x), cell(q.y)) & SOLID == 0:
			return dd
	return Vector2.ZERO
