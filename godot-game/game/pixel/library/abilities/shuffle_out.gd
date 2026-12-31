class_name ShuffleOut
extends RefCounted
## Gets something on wheels out of a spot where it can roll neither ahead nor back for long: a short row of small moves on
## full lock, ahead and back, the way a driver works a truck out from between walls. Knows only how long and wide it is
## and how it turns; what is solid it asks. For the rover, and for any truck or cart that has to help itself.

const STEP := 0.8                     # m of one small move
const MOST := 700                     # poses looked at before giving up


## at, heading, body: (tail x, nose x) in its own direction, half: half its width, base: wheelbase, lock: the wheels' most;
## hits(p: Vector2) -> is something solid there; toward: where it wants to go. Gives [[1 ahead | -1 back, steer, m], …], [] = no way
static func plan(at: Vector2, heading: float, body: Vector2, half: float, base: float, lock: float, solid: Callable, toward: Vector2) -> Array:
	var known := {}                                  # each spot is asked about once
	var hits := func(p: Vector2) -> bool:
		var k := Vector2i((p * 4.0).round())
		if not known.has(k):
			known[k] = solid.call(p)
		return known[k]
	var first := _touch(at, heading, body, half, hits)
	var poses := [[at, heading, 0.0, -1, 0.0, 0.0, first]]      # where, heading, cost, from, way, steer, how much of it touches
	var open := {0: [0]}                             # cost in half metres -> poses
	var c := 0
	var seen := {_key(at, heading): true}
	var looked := 0
	while looked < MOST and c < 120:
		if not open.has(c) or open[c].is_empty():
			c += 1
			continue
		var n: int = open[c].pop_front()
		var p: Array = poses[n]
		if n > 0 and p[6] == 0 and _free(p[0], p[1], body, half, hits, toward):
			return _row(poses, n)
		looked += 1
		for way in [1.0, -1.0]:
			for steer in [0.0, lock, -lock]:
				var h: float = p[1] + way * STEP * tan(steer) / base
				var q: Vector2 = p[0] + Vector2(cos((h + p[1]) * 0.5), -sin((h + p[1]) * 0.5)) * way * STEP
				var k := _key(q, h)
				if seen.has(k):
					continue
				var t := _touch(q, h, body, half, hits)
				if t > p[6]:                       # never deeper into anything than it is
					continue
				seen[k] = true
				var cost: float = p[2] + STEP + (2.0 if way != p[4] and p[4] != 0.0 else 0.0) + 8.0 * t
				open.get_or_add(maxi(c, int(cost * 2.0)), []).append(poses.size())
				poses.append([q, h, cost, n, way, steer, t])
	return []


static func _key(p: Vector2, h: float) -> Vector3i:
	return Vector3i(roundi(p.x / 0.5), roundi(p.y / 0.5), roundi(wrapf(h, -PI, PI) / 0.12))


## how many of the points round its hull are in something
static func _touch(p: Vector2, h: float, body: Vector2, half: float, hits: Callable) -> int:
	var f := Vector2(cos(h), -sin(h))
	var out := 0
	for x in [body.y + 0.25, body.x - 0.25, lerpf(body.x, body.y, 0.25), lerpf(body.x, body.y, 0.5), lerpf(body.x, body.y, 0.75)]:
		for z in [0.0, half, -half]:
			if hits.call(p + f * x + f.orthogonal() * z):
				out += 1
	return out


## a good stretch ahead of it, and not away from where it is going
static func _free(p: Vector2, h: float, body: Vector2, half: float, hits: Callable, toward: Vector2) -> bool:
	var f := Vector2(cos(h), -sin(h))
	if toward.distance_to(p) > 15.0 and f.dot((toward - p).normalized()) < 0.2:
		return false
	for m in [1.5, 3.0, 5.0, 7.0, 9.5]:
		for z in [0.0, half + 0.2, -half - 0.2]:
			if hits.call(p + f * (body.y + m) + f.orthogonal() * z):
				return false
	return true


static func _row(poses: Array, n: int) -> Array:
	var out := []
	while poses[n][3] >= 0:
		var p: Array = poses[n]
		if not out.is_empty() and out[0][0] == p[4] and out[0][1] == p[5]:
			out[0][2] += STEP
		else:
			out.push_front([p[4], p[5], STEP])
		n = p[3]
	return out
