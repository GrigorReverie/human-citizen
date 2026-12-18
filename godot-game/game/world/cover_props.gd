class_name CoverProps
extends RefCounted
## Solid camp / town props (crates, barrels, walls, vehicles) as bullet cover. Every solid prop registers a footprint
## circle + height here; a shot that passes through one is stopped when the prop is tall enough for the body behind it
## (kneeling behind a ~1 m crate is covered, standing is not, a wall covers everyone). Static list: places and chunks
## add to it as they build and entries die with their node.

static var items: Array = []        # {pos: Vector3, r: float, h: float, node: Node}
const BODY_H := [1.8, 1.1, 0.45]    # standing, kneeling, crawling
const NEED := 0.8                   # a prop covers a body when it is this share of its height


static func add(node: Node, pos: Vector3, size: Vector3) -> void:
	var r := maxf(size.x, size.z) * 0.5
	items.append({"pos": pos, "r": r, "h": size.y, "node": node})


static func _live() -> void:
	if items.size() > 400:
		items = items.filter(func(i): return is_instance_valid(i["node"]))


static func all_near(p: Vector3, d: float) -> Array:
	_live()
	var out := []
	for i in items:
		if is_instance_valid(i["node"]) and Vector2(i["pos"].x - p.x, i["pos"].z - p.z).length() < d + i["r"]:
			out.append(i)
	return out


## everything that can hide a body of this stance (props + foliage rocks) as circles {pos, r, h}
static func covers(p: Vector3, d: float, foliage) -> Array:
	var out := all_near(p, d)
	if foliage:
		for b in foliage.blockers:
			if Vector2(b["pos"].x - p.x, b["pos"].z - p.z).length() < d:
				out.append(b)
	return out


## does the straight shot from a to b pass through something tall enough for a target of this stance?
static func blocked(a: Vector3, b: Vector3, stance: int, foliage) -> bool:
	var need: float = BODY_H[stance] * NEED
	var a2 := Vector2(a.x, a.z)
	var ab := Vector2(b.x, b.z) - a2
	var len2 := ab.length_squared()
	if len2 < 0.01:
		return false
	for c in covers((a + b) * 0.5, sqrt(len2) * 0.5 + 2.0, foliage):
		if c["h"] < need:
			continue
		var cp := Vector2(c["pos"].x, c["pos"].z)
		var t := clampf((cp - a2).dot(ab) / len2, 0.0, 1.0)
		if t < 0.03 or t > 0.97:
			continue          # right at the shooter or the target: that is the one standing behind it, not in the way
		if (a2 + ab * t).distance_to(cp) < c["r"]:
			return true
	return false


## a spot just behind the best cover near `me`, away from `from`; null when nothing within reach
static func spot_behind(me: Vector3, from: Vector3, reach: float, foliage, min_h := 0.8) -> Variant:
	var best = null
	var bd := reach
	for c in covers(me, reach, foliage):
		if c["h"] < min_h:
			continue
		var cp := Vector2(c["pos"].x, c["pos"].z)
		var away := cp - Vector2(from.x, from.z)
		if away.length() < 0.5:
			continue
		var d := cp.distance_to(Vector2(me.x, me.z))
		if d < bd:
			var s: Vector2 = cp + away.normalized() * (float(c["r"]) + 0.7)
			bd = d
			best = Vector2(s.x, s.y)
	return best
