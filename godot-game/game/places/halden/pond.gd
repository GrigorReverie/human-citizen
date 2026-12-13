extends Node3D
class_name HaldenPond
## The seep pond in the Halden wash (pond round 1, 2026-12-13): groundwater rises against a rock sill in the dry
## wash bed and stands in an oval about 18 x 12 m, long side along the wash. A sandy shelf all round (ankle to knee
## to waist), a small deep middle you can swim in (up to 1.7 m), a low damp bank with a pale mineral line, a
## muddy silt strip right at the waterline. Reeds on the far bank and in the shallow west end, rushes, floating
## pondweed and algae slicks. The near bank (camera side) stays low so nothing hides the captain.
##   HaldenFlats makes it before the ground: pond.setup(centre, angle, base_height_fn); then height_at() runs every
##   height through pond.carve(), build_ground() asks pond.patch_rect() for the fine ground patch, and after the
##   ground exists pond.build(main) bakes the depth map, adds the water and plants.
## Depth for gameplay: water_y(p) is the surface height (or -INF), depth_at(x, z) = metres of water over the bed.

const WATER := preload("res://places/halden/pond_water.gdshader")
const A := 9.0                     # half length (m) along the wash
const B := 6.0                     # half width (m) across it
const SWIM_IN := 1.3               # start swimming where the bed is this deep (his chest)
const SWIM_OUT := 1.15             # stand again where it is this shallow
const MAP_SIZE := 30.0             # depth map: square around the centre (m)
const MAP_N := 240                 # 12.5 cm texels
const PATCH := 17.5                # fine ground patch half size (m), a whole number of 2.5 m terrain cells

var c := Vector2.ZERO              # centre (world x, z)
var ang := 0.0                     # long axis direction (radians from +x towards +z)
var level := 0.0                   # water surface height
var u := Vector2(1, 0)             # long axis
var v := Vector2(0, 1)             # across (towards +v = down-screen, the camera side)
var map: Image
var map_tex: ImageTexture
var water: MeshInstance3D
var water_mat: ShaderMaterial
var plants_placed := 0
var drift: PondDrift               # leaves, duckweed, reed bits floating on the water; they part round movers
var movers: Array = []             # who pushes the floating bits (captain, people): add with add_mover()
var fx: Fx                         # wind for the floating bits (set by hook_fx)
var _base: Callable


func setup(centre: Vector2, angle: float, base_fn: Callable) -> void:
	c = centre
	ang = angle
	u = Vector2(cos(ang), sin(ang))
	v = Vector2(-u.y, u.x)
	if v.dot(Vector2(-0.7071, 0.7071)) < 0.0:      # +v points towards the camera (down-screen)
		v = -v
	_base = base_fn
	# the surface sits a little under the lowest ground round the shore, so water never spills past it
	var lo := 1e9
	for i in 72:
		var t := TAU * i / 72.0
		for k in [1.0, 1.15, 1.35]:
			var q := _world(Vector2(cos(t) * A * k, sin(t) * B * k))
			lo = minf(lo, base_fn.call(q.x, q.y))
	level = lo - 0.06


func _world(l: Vector2) -> Vector2:
	return c + u * l.x + v * l.y


func local(x: float, z: float) -> Vector2:
	var d := Vector2(x, z) - c
	return Vector2(d.dot(u), d.dot(v))


func _wobble(t: float) -> float:
	return 0.05 * sin(3.0 * t + 1.1) + 0.035 * sin(5.0 * t + 2.3) + 0.02 * sin(9.0 * t + 0.4)


## metres in from the shore (negative outside), measured along the ray from the centre; the shelf is steeper at
## the sill (east, +u) end and widest in the reedy west end
func inward(x: float, z: float) -> float:
	var l := local(x, z)
	var t := atan2(l.y / B, l.x / A)
	var w := 1.0 + _wobble(t)
	var r := Vector2(l.x / A, l.y / B).length() / w
	var ct := cos(t)
	var st := sin(t)
	var rad := w / sqrt(ct * ct / (A * A) + st * st / (B * B))
	var s := (1.0 - r) * rad
	if s > 0.0:
		s *= 1.0 + 0.45 * pow(maxf(ct, 0.0), 2.0) - 0.2 * pow(maxf(-ct, 0.0), 2.0)
	return s


## bed depth for s metres in from the shore: ankle at 0.9 m, knee at 2.8, waist at 4.0, deep (1.7) from 5.0
static func depth_of(s: float) -> float:
	if s <= 0.0:
		return 0.0
	return 0.18 * smoothstep(0.0, 0.9, s) + 0.37 * smoothstep(0.6, 2.8, s) + 0.5 * smoothstep(2.4, 4.0, s) + 0.65 * smoothstep(3.8, 5.0, s)


## the ground height with the pond in it: the basin inside, a low lip round it (about 30 cm), back to h by 5.5 m out
func carve(x: float, z: float, h: float) -> float:
	var d := Vector2(x, z) - c
	if absf(d.x) > PATCH + 2.0 or absf(d.y) > PATCH + 2.0:
		return h
	var s := inward(x, z)
	if s > 0.0:
		return level - depth_of(s)
	var o := -s
	# from the waterline up a low lip (30 cm by 2.2 m out), then easing into the wash bed by 5.5 m: no step anywhere
	return lerpf(level + 0.3 * smoothstep(0.0, 2.2, o), h, smoothstep(1.6, 5.5, o))


## the rectangle of terrain cells the fine ground patch replaces (snapped to the 2.5 m terrain grid)
func patch_rect() -> Rect2:
	var x0 := snappedf(c.x - PATCH, 2.5)
	var z0 := snappedf(c.y - PATCH, 2.5)
	return Rect2(x0, z0, PATCH * 2.0, PATCH * 2.0)


# ------------------------------------------------------------------ gameplay queries
func depth_at(x: float, z: float) -> float:
	if map == null:
		return 0.0
	var d := Vector2(x, z) - c + Vector2(MAP_SIZE, MAP_SIZE) * 0.5
	var f := d / MAP_SIZE * float(MAP_N) - Vector2(0.5, 0.5)
	if f.x < 0.0 or f.y < 0.0 or f.x > MAP_N - 1.001 or f.y > MAP_N - 1.001:
		return 0.0
	var i := int(f.x)
	var j := int(f.y)
	var fx := f.x - i
	var fz := f.y - j
	var a := lerpf(map.get_pixel(i, j).r, map.get_pixel(i + 1, j).r, fx)
	var b := lerpf(map.get_pixel(i, j + 1).r, map.get_pixel(i + 1, j + 1).r, fx)
	return maxf(lerpf(a, b, fz), 0.0)


func water_y(p: Vector3) -> float:
	return level if depth_at(p.x, p.z) > 0.0 else -INF


## the silt strip just above the waterline (mud prints), wet sand under the water
func surface(x: float, z: float, ground_h: float) -> StringName:
	var d := Vector2(x, z) - c
	if absf(d.x) > PATCH or absf(d.y) > PATCH:
		return &""
	if depth_at(x, z) > 0.0:
		return &"sand"
	var s := inward(x, z)
	if s > -0.42 and local(x, z).x < A * 0.7:
		return &"mud"
	if s > -3.0:
		return &"sand"
	return &""


## true where nothing else from the scatter may stand (water, the silt strip, the lip)
func keep_out(x: float, z: float, margin := 1.0) -> bool:
	var d := Vector2(x, z) - c
	if absf(d.x) > PATCH or absf(d.y) > PATCH:
		return false
	return inward(x, z) > -margin


# ------------------------------------------------------------------ build
func build(main: Node3D, place: Node3D, foliage: Foliage) -> void:
	if map == null:
		_bake(place)
	_water(main)
	_plants(place, foliage)


func _bake(place: Node3D) -> void:
	map = Image.create(MAP_N, MAP_N, false, Image.FORMAT_RGH)
	var x0 := c.x - MAP_SIZE * 0.5
	var z0 := c.y - MAP_SIZE * 0.5
	var st := MAP_SIZE / MAP_N
	for j in MAP_N:
		for i in MAP_N:
			var x := x0 + (i + 0.5) * st
			var z := z0 + (j + 0.5) * st
			map.set_pixel(i, j, Color(level - place.height_at(x, z), -inward(x, z), 0))   # r depth, g metres out from the shore
	map_tex = ImageTexture.create_from_image(map)


func map_rect() -> Vector4:
	return Vector4(c.x - MAP_SIZE * 0.5, c.y - MAP_SIZE * 0.5, MAP_SIZE, level)


func _water(main: Node3D) -> void:
	water = MeshInstance3D.new()
	water.name = "PondWater"
	var pm := PlaneMesh.new()
	pm.size = Vector2(MAP_SIZE, MAP_SIZE)
	water.mesh = pm
	water_mat = ShaderMaterial.new()
	water_mat.shader = WATER
	water_mat.set_shader_parameter("depth_map", map_tex)
	water_mat.set_shader_parameter("map_rect", map_rect())
	water_mat.set_shader_parameter("pond_c", c)
	water_mat.set_shader_parameter("pond_u", u)
	water.material_override = water_mat
	water.position = Vector3(c.x, level, c.y)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	drift = PondDrift.new()
	drift.name = "Drift"
	add_child(drift)
	drift.setup(self)


func add_mover(n: Node3D) -> void:
	if not movers.has(n):
		movers.append(n)


## effects hooks (call once the Fx node exists): depth for wading and prints, the water gets rings, wake, rain, wind
func hook_fx(fx: Fx) -> void:
	fx.water_fn = water_y
	fx.register_water(water_mat)
	self.fx = fx


## a floating mat or algae slick: drawn and moved by the drift, so it gets pushed aside, turns and squashes as
## someone wades or swims through it, then eases back to where it is rooted (Grigor 2026-12-13: more interaction)
func _float(foliage: Foliage, rng: RandomNumberGenerator, key: String, l: Vector2, scl: float, lift: float, yaw: float) -> void:
	var vs: Array = foliage.variants(key)
	if vs.is_empty():
		return
	var name: String = vs[rng.randi() % vs.size()]
	var q := _world(l)
	if yaw == 0.0:
		yaw = rng.randf() * TAU
	drift.add_floater(foliage.info[name]["mesh"], foliage.mats["clutter"], Vector3(q.x, level + lift, q.y), yaw, scl,
			float(foliage.info[name]["rad"]) * scl)


## Plants by where they grow (team picks, see the README pond section):
## cattail beds on the far bank and in the shallow west end (0-0.45 m of water), with a gap in the far bank where
## the path from the pad comes down; soft rush on the banks and in the shallows; pondweed mats on calm water
## (0.3-1.0 m) away from the deep middle; algae slicks along the waterline; on the near bank only low rushes at
## the two ends, so the water and the captain stay in view. A rock sill holds the east end.
func _plants(place: Node3D, foliage: Foliage) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7311
	var put := func(key: String, l: Vector2, scl: float, kind: String, dens: float, lift := 0.0) -> void:
		var vs: Array = foliage.variants(key)
		if vs.is_empty():
			return
		var q := _world(l)
		var y: float = place.height_at(q.x, q.y)
		if lift != 0.0:
			y = level + lift
		foliage.add(vs[rng.randi() % vs.size()], Vector3(q.x, y, q.y), rng.randf() * TAU, scl, kind, dens)
		plants_placed += 1
	# cattails: walk the shore ring; stand where the water is 0 to 0.45 deep or the bank is damp
	for i in 420:
		var t := rng.randf() * TAU
		var ct := cos(t)
		var st := sin(t)
		var far := st < -0.15                                  # -v side: up-screen, away from the camera
		var west := ct < -0.55
		if not (far or west) or (west and st > 0.35):
			continue                                           # the near bank stays open (camera side)
		if far and ct > -0.18 and ct < 0.5:
			continue                                           # the beach where the path from the pad comes down
		if ct > 0.72:
			continue                                           # the rock sill
		var k := rng.randf_range(0.72, 1.12)
		var l := Vector2(ct * A * k, st * B * k)
		var q := _world(l)
		var d := depth_at(q.x, q.y)
		var s := inward(q.x, q.y)
		if d > 0.45 or s < -1.6:
			continue
		var bed := west and d > 0.0
		if rng.randf() > (0.55 if bed else 0.32):
			continue
		var live := rng.randf() < 0.82
		put.call("plant:cattail:live" if live else "plant:cattail:dry", l, rng.randf_range(0.85, 1.2), "bush", 0.75)
	# soft rush: clumps on both banks and in the shallows; near-bank clumps only at the ends
	for i in 120:
		var t := rng.randf() * TAU
		var ct := cos(t)
		var st := sin(t)
		if st > 0.2 and absf(ct) < 0.6:
			continue                                           # keep the near bank open
		if st < -0.15 and ct > -0.18 and ct < 0.55:
			continue                                           # and the beach where the path comes down
		if ct > 0.8:
			continue
		var l := Vector2(ct * A, st * B) * rng.randf_range(0.85, 1.22)
		var q := _world(l)
		if depth_at(q.x, q.y) > 0.3:
			continue
		put.call("plant:rush:live" if rng.randf() < 0.85 else "plant:rush:dry", l, rng.randf_range(0.8, 1.25), "grass", 0.45)
	# pondweed mats on calm water, west half, 0.3-1.0 m deep
	var mats := 0
	for i in 200:
		if mats >= 7:
			break
		var l := Vector2(rng.randf_range(-A * 0.95, A * 0.15), rng.randf_range(-B * 0.8, B * 0.8))
		var q := _world(l)
		var d := depth_at(q.x, q.y)
		if d < 0.3 or d > 1.0:
			continue
		_float(foliage, rng, "float:mat", l, rng.randf_range(0.8, 1.4), 0.012, 0.0)
		plants_placed += 1
		mats += 1
	# algae slicks lying along the waterline, half on the wet edge
	for i in 16:
		var t := TAU * (i + rng.randf() * 0.7) / 16.0
		var ct := cos(t)
		var st := sin(t)
		if ct > -0.18 and ct < 0.5 and st < -0.15:
			continue                                           # not on the beach
		var r := 1.0 - rng.randf_range(0.02, 0.1)
		var l := Vector2(ct * A * r, st * B * r)
		var q := _world(l)
		if depth_at(q.x, q.y) <= 0.01:
			continue
		var tang := atan2((u * -st * A + v * ct * B).y, (u * -st * A + v * ct * B).x)
		_float(foliage, rng, "float:algae", l, rng.randf_range(0.8, 1.5), 0.006, -tang)
		plants_placed += 1
	# the rock sill: boulders and slabs across the east end, half in the water
	var sill := [["rock:boulderL", 1.04, 0.05, 0.62, 0.45], ["rock:boulderM", 1.08, -0.4, 0.85, 0.3], ["rock:boulderM", 0.99, 0.5, 0.8, 0.3],
			["rock:slab", 0.94, -0.12, 1.2, 0.12], ["rock:boulderS", 0.9, 0.32, 1.1, 0.1], ["rock:boulderS", 1.12, 0.8, 0.9, 0.1],
			["rock:scree", 1.15, -0.6, 1.1, 0.06]]
	for sp in sill:
		var vs: Array = foliage.variants(sp[0])
		if vs.is_empty():
			continue
		var l := Vector2(A * float(sp[1]), B * float(sp[2]))
		var q := _world(l)
		var y: float = place.height_at(q.x, q.y) - float(sp[4])
		foliage.add(vs[rng.randi() % vs.size()], Vector3(q.x, y, q.y), rng.randf() * TAU, float(sp[3]), "rock", 0.0, sp[0] == "rock:boulderL")
		var rr: float = {"rock:boulderL": 1.9, "rock:boulderM": 0.9}.get(sp[0], 0.0) * float(sp[3])
		if rr > 0.0:
			place._solid_cyl(Vector3(q.x, 0, q.y), rr, 2.0, true)
