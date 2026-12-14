class_name WaterPool
extends WaterBody
## Still water in an oval basin: a pond, a lake, a tarn, a flooded cave floor. The place gives the centre, the
## long-axis angle and its ground height without the water; the pool finds a level a little under the lowest
## shore (so it never spills), cuts the bed into the place's height (carve), bakes its depth map and paints itself.
##
##   var lake := WaterPool.new()
##   lake.half_len = 40.0; lake.half_wid = 26.0; lake.shelf_w = 4.0; lake.shelf_d = 1.0; lake.deep = 3.5
##   lake.setup(Vector2(x, z), angle, base_height_fn)        # or set lake.level yourself after setup
##   height_at(x, z) = lake.carve(x, z, base(x, z))          # in the place
##   add_child(lake); lake.bake(place.height_at, lake.shore_out); lake.build_water()
##   waters.add(lake)
## A flooded cave: setup at the cave floor with level = the flood height; carve can be left out (the cave's own
## floor is the bed).

var c := Vector2.ZERO              # centre (world x, z)
var ang := 0.0                     # long axis direction (radians from +x towards +z)
var u := Vector2(1, 0)             # long axis
var v := Vector2(0, 1)             # across (towards +v = down-screen, the camera side)
var half_len := 9.0                # m along u
var half_wid := 6.0                # m along v
var shelf_w := 2.8                 # m in from the shore to the end of the wading shelf
var shelf_d := 0.55                # m deep at the end of the shelf
var deep := 1.7                    # m, the deepest part
var lip := 0.3                     # m, the low lip round the water
var lip_out := 5.5                 # m out from the shore where the ground is back to the place's own
var patch := 17.5                  # m, half size of the area the pool cuts into (and of the fine ground patch)
var _base: Callable


func setup(centre: Vector2, angle: float, base_fn: Callable) -> void:
	c = centre
	ang = angle
	u = Vector2(cos(ang), sin(ang))
	v = Vector2(-u.y, u.x)
	if v.dot(Vector2(-0.7071, 0.7071)) < 0.0:      # +v points towards the camera (down-screen)
		v = -v
	_base = base_fn
	var size := maxf(half_len, half_wid) * 2.0 + 12.0
	rect = Rect2(c - Vector2(size, size) * 0.5, Vector2(size, size))
	# the surface sits a little under the lowest ground round the shore, so water never spills past it
	var lo := 1e9
	for i in 72:
		var t := TAU * i / 72.0
		for k in [1.0, 1.15, 1.35]:
			var q := _world(Vector2(cos(t) * half_len * k, sin(t) * half_wid * k))
			lo = minf(lo, base_fn.call(q.x, q.y))
	level = lo - 0.06


func _world(l: Vector2) -> Vector2:
	return c + u * l.x + v * l.y


func local(x: float, z: float) -> Vector2:
	var d := Vector2(x, z) - c
	return Vector2(d.dot(u), d.dot(v))


## the shore wanders a little so it never reads as a drawn oval
func _wobble(t: float) -> float:
	return 0.05 * sin(3.0 * t + 1.1) + 0.035 * sin(5.0 * t + 2.3) + 0.02 * sin(9.0 * t + 0.4)


## how much steeper (> 1) or gentler (< 1) the bed is towards angle t (subclasses: a sill, a reedy end)
func _steep(_ct: float, _st: float) -> float:
	return 1.0


## metres in from the shore (negative outside), measured along the ray from the centre
func inward(x: float, z: float) -> float:
	var l := local(x, z)
	var t := atan2(l.y / half_wid, l.x / half_len)
	var w := 1.0 + _wobble(t)
	var r := Vector2(l.x / half_len, l.y / half_wid).length() / w
	var ct := cos(t)
	var st := sin(t)
	var rad := w / sqrt(ct * ct / (half_len * half_len) + st * st / (half_wid * half_wid))
	var s := (1.0 - r) * rad
	if s > 0.0:
		s *= _steep(ct, st)
	return s


## metres out from the shore (for the bake's G channel and the bank paint)
func shore_out(x: float, z: float) -> float:
	return -inward(x, z)


## bed depth s metres in from the shore: the wading shelf, then down to the deep part
func depth_of_s(s: float) -> float:
	if s <= 0.0:
		return 0.0
	return shelf_d * smoothstep(0.0, shelf_w, s) + (deep - shelf_d) * smoothstep(shelf_w * 0.9, shelf_w + 2.2, s)


func carve(x: float, z: float, h: float) -> float:
	var d := Vector2(x, z) - c
	if absf(d.x) > patch + 2.0 or absf(d.y) > patch + 2.0:
		return h
	var s := inward(x, z)
	if s > 0.0:
		return level - depth_of_s(s)
	var o := -s
	# from the waterline up a low lip, then easing into the place's own ground: no step anywhere
	return lerpf(level + lip * smoothstep(0.0, 2.2, o), h, smoothstep(1.6, lip_out, o))


## the rectangle of terrain cells a fine ground patch should replace (snapped to grid)
func patch_rect(grid := 2.5) -> Rect2:
	var x0 := snappedf(c.x - patch, grid)
	var z0 := snappedf(c.y - patch, grid)
	return Rect2(x0, z0, patch * 2.0, patch * 2.0)


func keep_out(x: float, z: float, margin := 1.0) -> bool:
	var d := Vector2(x, z) - c
	if absf(d.x) > patch or absf(d.y) > patch:
		return false
	return inward(x, z) > -margin


func drift_counts() -> Array:
	var k := clampf(half_len * half_wid / 54.0, 0.3, 2.5)
	return [roundi(60 * k), roundi(36 * k), roundi(26 * k), roundi(20 * k), roundi(24 * k)]
