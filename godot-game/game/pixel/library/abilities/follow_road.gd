class_name FollowRoad
extends RefCounted
## Something that goes round and round on a line: drives on the right, slows for bends and towns, halts at its stops, and
## waits for whatever stands in its way. Knows nothing about what it moves (a truck, a cart, later a herd): step() gives
## the speed, at(s) and heading(s) say where. It costs next to nothing while nobody is near.

const EVEN := 2.5                     # m between the line's points
const LANE := 1.5                     # m its lane lies off the middle of the road

var line := PackedVector2Array()      # a ring
var length := 0.0
var s := 0.0                          # how far round it is
var speed := 6.0
var cruise := 11.0                    # m/s on the open road
var ground := 1.0                     # and the share of that the ground leaves (GoingKind.pace: Traffic asks it where somebody sees her)
var slow := []                        # [from, to, m/s]: towns
var stops := []                       # [s, seconds, how far it pulls over to the right]
var kerb := 0.0                       # and how far it is pulling over now
var waiting := 0.0                    # seconds left at a stop
var back := 0.0                      # s left of backing up (Traffic asks for it when neither can get past)
var held := 0.0                       # seconds it has stood because something is in the way
var side := 0.0                       # m off its lane, + to the right: going round something, or pulled over
var aim := 0.0                        # and where it is going to be
var pull := 1.4                       # m/s2 it gathers speed with
var grip := 1.6                       # m/s2 it takes a bend with
var _side_v := 0.0
var ring := true                      # round and round; false = a line with two ends, for somebody who drives himself (track)


## a line with two ends, `lane` m right of its middle, for a driver with wheels of his own: he asks track() where he is and
## wish() how fast, and steers for ahead()
static func along(line_: PackedVector2Array, lane: float, gates := []) -> FollowRoad:
	var f := FollowRoad.new()
	f.ring = false
	var p := RoadPlan.even(line_, 6.0)
	for n in 6:
		var q := p.duplicate()
		for i in range(1, p.size() - 1):
			q[i] = p[i] * 0.5 + (p[i - 1] + p[i + 1]) * 0.25
		p = q
	f.line = RoadPlan.even(_side(p, gates, lane), EVEN)
	f.length = (f.line.size() - 1) * f.line[0].distance_to(f.line[1])
	return f


## he is at p now: how far along that is, and how far beside
func track(p: Vector2) -> void:
	var best := s
	var d := INF
	for i in range(-6, 31):
		var x := clampf(s + i, 0.0, length)
		var e := at(x).distance_squared_to(p)
		if e < d:
			d = e
			best = x
	s = best
	var h := heading()
	side = (p - at()).dot(Vector2(sin(h), cos(h)))


## the point `m` metres on, `off_` to the right of the lane
func ahead(m: float, off_: float) -> Vector2:
	var d := (at(s + m + 2.0) - at(s + m - 2.0)).normalized()
	return at(s + m) + Vector2(-d.y, d.x) * off_


## places it calls at, in order, there and back again, with a road between each two. spec(id) = {w, e: the two ends of its
## street} and, for a place that was not generated: turn (its own way round at the far end, as points), gate (where both lanes
## squeeze through), halt (where it stops, in one of its two lanes), kerb (how far it pulls over there)
static func circuit(roads: Roads, ids: Array, spec: Callable) -> FollowRoad:
	var f := FollowRoad.new()
	var there := PackedVector2Array()
	var towns := []
	for i in ids.size():
		var e: Dictionary = spec.call(ids[i])            # {w, e}: the two ends of its street
		var next: PackedVector2Array = roads.between(ids[i], ids[i + 1]) if i < ids.size() - 1 else PackedVector2Array()
		var last: PackedVector2Array = roads.between(ids[i - 1], ids[i]) if i > 0 else PackedVector2Array()
		var a: Vector2 = last[-1] if i > 0 else (e["w"] if (e["e"] as Vector2).distance_to(next[0]) < (e["w"] as Vector2).distance_to(next[0]) else e["e"])
		var b: Vector2 = e["e"] if a.distance_to(e["w"]) < a.distance_to(e["e"]) else e["w"]
		if i > 0 and i < ids.size() - 1 and next[0].distance_to(a) < 20.0:
			b = a                              # both roads leave by the same end: it does not go through
		towns.append([a, b, e])
		there.append(a)
		there.append(b)
		if next.size() > 0:
			there.append_array(next)
	var back := there.duplicate()
	back.reverse()
	var gates := towns.map(func(t): return t[2].get("gate", Vector2.INF)).filter(func(g): return g != Vector2.INF)
	var ring := _side(there, gates)
	var kept := [[ring.size(), 0], [0, 0]]                 # ways round drawn by hand stay as they are
	ring.append_array(towns[-1][2].get("turn", _turn(towns[-1][1], (towns[-1][1] - towns[-1][0]).normalized())))
	kept[0][1] = ring.size() if towns[-1][2].has("turn") else 0
	ring.append_array(_side(back, gates))
	kept[1][0] = ring.size()
	ring.append_array(towns[0][2].get("turn", _turn(towns[0][0], (towns[0][0] - towns[0][1]).normalized())))
	kept[1][1] = ring.size() if towns[0][2].has("turn") else 0
	ring.append(ring[0])
	for n in 7:                            # corners a long truck can take
		var q := ring.duplicate()
		for i in range(1, ring.size() - 1):
			if not kept.any(func(k): return i >= k[0] and i < k[1]):
				q[i] = ring[i] * 0.5 + (ring[i - 1] + ring[i + 1]) * 0.25
		ring = q
	f.line = RoadPlan.even(ring, EVEN)
	f.length = (f.line.size() - 1) * f.line[0].distance_to(f.line[1])
	for t in towns:
		var m: Vector2 = (t[0] + t[1]) * 0.5
		var halt: Vector2 = t[2].get("halt", m)
		var r: float = t[0].distance_to(t[1]) * 0.5 + 8.0
		var inside := false
		for i in f.line.size():
			var near := f.line[i].distance_to(m) < r
			var at := i * f.length / (f.line.size() - 1)
			if near and not inside:
				f.slow.append([at - 25.0, at, 4.5])
				f.stops.append([at, 9e9, m, t[2]])
			if near:
				f.slow[-1][1] = at
				if f.line[i].distance_to(halt) < f.stops[-1][1]:
					f.stops[-1] = [at, f.line[i].distance_to(halt), m, t[2]]
			inside = near
	f.stops = f.stops.filter(func(e): return f.length - e[0] > 40.0 and (not e[3].has("halt") or e[1] < 2.0)).map(func(e): return [e[0], 75.0, e[3].get("kerb", 0.0)])      # (the ring closes inside the first town)
	f.stops.sort_custom(func(x, y): return x[0] < y[0])
	return f


static func _side(line_: PackedVector2Array, gates := [], lane := LANE) -> PackedVector2Array:
	var p := RoadPlan.even(line_, EVEN)
	var out := PackedVector2Array()
	for i in p.size():
		var d := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
		var w := lane
		for g in gates:
			w = minf(w, lerpf(0.2, lane, smoothstep(4.0, 16.0, p[i].distance_to(g))))
		out.append(p[i] + Vector2(-d.y, d.x) * w)
	return out


## a loop on open ground past the end of a street: out, round and back
static func _turn(end: Vector2, u: Vector2) -> PackedVector2Array:
	var n := Vector2(-u.y, u.x)
	var out := PackedVector2Array()
	var c := end + u * 30.0
	for i in 13:
		var a := deg_to_rad(125.0 - i * 250.0 / 12.0)
		out.append(c + (u * cos(a) + n * sin(a)) * 11.0)
	return out


func _i(at_s: float) -> float:
	return (fposmod(at_s, length) if ring else clampf(at_s, 0.0, length)) / length * (line.size() - 1)


func at(at_s := NAN) -> Vector2:
	var x := _i(s if is_nan(at_s) else at_s)
	var i := int(x)
	var n := line.size() - 1
	if not ring:                          # past its ends it goes on as straight as it was
		var over := (s if is_nan(at_s) else at_s)
		if over < 0.0:
			return line[0] + (line[0] - line[1]).normalized() * -over
		if over > length:
			return line[n] + (line[n] - line[n - 1]).normalized() * (over - length)
	return line[i].lerp(line[mini(i + 1, n)], x - i)


## how far along the point of the round is that lies closest to p
func nearest(p: Vector2) -> float:
	var best := 0.0
	var d := INF
	for i in range(0, int(length), 2):
		var e := at(float(i)).distance_squared_to(p)
		if e < d:
			d = e
			best = float(i)
	return best


## where across the road it wants to be
func off() -> float:
	return aim if aim != 0.0 else kerb


## the way it faces: over its own length, so it turns like something long
func heading(half := 2.8) -> float:
	return heading_at(s, half)


func heading_at(m: float, half := 2.8) -> float:
	var d := at(m + half) - at(m - half)
	return atan2(-d.y, d.x)


## where it really is and faces, with what it is off its lane
func place() -> Vector2:
	var h := heading()
	return at() + Vector2(sin(h), cos(h)) * side


func facing() -> float:
	return heading() - atan2(_side_v, maxf(speed, 1.5))


func bend(ahead := 0.0) -> float:
	var a := at(s + ahead) - at(s + ahead - 6.0)
	var b := at(s + ahead + 6.0) - at(s + ahead)
	return a.angle_to(b) / 6.0            # 1 / radius, + to the right


## how fast it wants to go here: towns, bends, its next stop, what stands before it
func wish(free := 999.0, most := 99.0) -> float:
	var want := minf(cruise * ground, most)
	for q in slow:
		if s > q[0] and s < q[1]:
			want = minf(want, q[2])
	want = minf(want, sqrt(grip / maxf(absf(bend(4.0)), 0.004)))
	want = minf(want, sqrt(grip / maxf(absf(bend(14.0)), 0.004)) + 1.5)
	var to_stop := INF
	for q in stops:
		if q[0] >= s - 0.01:
			to_stop = minf(to_stop, q[0] - s)
	want = minf(want, sqrt(2.0 * 1.2 * maxf(to_stop, 0.0)) + 0.25)
	want = minf(want, sqrt(2.0 * 3.0 * maxf(free - 3.0, 0.0)))
	return want


## one step of it. free = metres of clear road before it (only asked for when somebody is near), most = as fast as it dares
func step(dt: float, free := 999.0, most := 99.0) -> void:
	kerb = 0.0
	for q in stops:
		if s > q[0] - 32.0 and s < q[0] + 2.0:
			kerb = q[2]
	var to := clampf((off() - side) * 0.9, -1.0, 1.0) * minf(1.0, absf(speed) / 4.0) * 1.7
	_side_v = move_toward(_side_v, to, dt * 2.6)
	side += _side_v * dt
	if waiting > 0.0:
		waiting -= dt
		speed = 0.0
		return
	if back > 0.0:                            # making room: a few metres the way it came, then a moment's patience
		back -= dt
		held = 0.0
		speed = move_toward(speed, -1.7 if back > 1.0 else 0.0, dt * 1.7)
		s = fposmod(s + speed * dt, length)
		if back <= 0.0:
			waiting = 4.0
		return
	var want := wish(free, most)
	speed = move_toward(speed, want, (pull if want > speed else 5.0) * dt)
	held = held + dt if free < 3.4 and speed < 0.1 else 0.0
	var was := s
	s += speed * dt
	for q in stops:
		if was < q[0] and s >= q[0] - 0.05 and speed < 1.0:
			s = q[0] + 0.02
			waiting = q[1]
			speed = 0.0
			break
	if s >= length:
		s -= length
