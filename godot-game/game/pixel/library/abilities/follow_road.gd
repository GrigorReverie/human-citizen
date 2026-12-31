class_name FollowRoad
extends RefCounted
## Something that goes round and round on a line: drives on the right, slows for bends and towns, halts at its stops, and
## waits for whatever stands in its way. Knows nothing about what it moves (a truck, a cart, later a herd): step() gives
## the speed, at(s) and heading(s) say where. It costs next to nothing while nobody is near.

const EVEN := 5.0                     # m between the line's points

var line := PackedVector2Array()      # a ring
var length := 0.0
var s := 0.0                          # how far round it is
var speed := 6.0
var cruise := 11.0                    # m/s on the open road
var slow := []                        # [from, to, m/s]: towns
var stops := []                       # [s, seconds]
var waiting := 0.0                    # seconds left at a stop
var held := 0.0                       # seconds it has stood because something is in the way


## places it calls at, in order, there and back again: each {in (its end first met), out, mid}, with a road between each two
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
		towns.append([a, b])
		there.append(a)
		there.append(b)
		if next.size() > 0:
			there.append_array(next)
	var back := there.duplicate()
	back.reverse()
	var ring := _side(there)
	ring.append_array(_turn(towns[-1][1], (towns[-1][1] - towns[-1][0]).normalized()))
	ring.append_array(_side(back))
	ring.append_array(_turn(towns[0][0], (towns[0][0] - towns[0][1]).normalized()))
	ring.append(ring[0])
	for n in 2:                            # corners a long truck can take
		var q := ring.duplicate()
		for i in range(1, ring.size() - 1):
			q[i] = ring[i] * 0.5 + (ring[i - 1] + ring[i + 1]) * 0.25
		ring = q
	f.line = RoadPlan.even(ring, EVEN)
	f.length = (f.line.size() - 1) * f.line[0].distance_to(f.line[1])
	for t in towns:
		var m: Vector2 = (t[0] + t[1]) * 0.5
		var r: float = t[0].distance_to(t[1]) * 0.5 + 8.0
		var inside := false
		for i in f.line.size():
			var near := f.line[i].distance_to(m) < r
			var at := i * f.length / (f.line.size() - 1)
			if near and not inside:
				f.slow.append([at - 25.0, at, 4.5])
				f.stops.append([at, 9e9, m])
			if near:
				f.slow[-1][1] = at
				if f.line[i].distance_to(m) < f.stops[-1][1]:
					f.stops[-1] = [at, f.line[i].distance_to(m), m]
			inside = near
	f.stops = f.stops.filter(func(e): return f.length - e[0] > 40.0).map(func(e): return [e[0], 75.0])      # (the ring closes inside the first town)
	f.stops.sort_custom(func(x, y): return x[0] < y[0])
	return f


static func _side(line_: PackedVector2Array) -> PackedVector2Array:
	var p := RoadPlan.even(line_, EVEN)
	var out := PackedVector2Array()
	for i in p.size():
		var d := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
		out.append(p[i] + Vector2(-d.y, d.x) * 1.5)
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
	return fposmod(at_s, length) / length * (line.size() - 1)


func at(at_s := NAN) -> Vector2:
	var x := _i(s if is_nan(at_s) else at_s)
	var i := int(x)
	var n := line.size() - 1
	return line[i].lerp(line[mini(i + 1, n)], x - i)


## the way it faces: over its own length, so it turns like something long
func heading(half := 2.8) -> float:
	var d := at(s + half) - at(s - half)
	return atan2(-d.y, d.x)


func bend(ahead := 0.0) -> float:
	var a := at(s + ahead) - at(s + ahead - 6.0)
	var b := at(s + ahead + 6.0) - at(s + ahead)
	return a.angle_to(b) / 6.0            # 1 / radius, + to the right


## one step of it. free = metres of clear road before it (only asked for when somebody is near)
func step(dt: float, free := 999.0) -> void:
	if waiting > 0.0:
		waiting -= dt
		speed = 0.0
		return
	var want := cruise
	for q in slow:
		if s > q[0] and s < q[1]:
			want = minf(want, q[2])
	want = minf(want, sqrt(1.6 / maxf(absf(bend(4.0)), 0.004)))
	want = minf(want, sqrt(1.6 / maxf(absf(bend(14.0)), 0.004)) + 1.5)
	var to_stop := INF
	for q in stops:
		if q[0] >= s - 0.01:
			to_stop = minf(to_stop, q[0] - s)
	want = minf(want, sqrt(2.0 * 1.2 * maxf(to_stop, 0.0)) + 0.25)
	want = minf(want, sqrt(2.0 * 3.0 * maxf(free - 3.0, 0.0)))
	speed = move_toward(speed, want, (1.4 if want > speed else 5.0) * dt)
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
