class_name HaldenPond
extends WaterPool
## The seep pond in the Halden wash (pond round 1, 2026-12-13): groundwater rises against a rock sill in the dry
## wash bed and stands in an oval about 18 x 12 m, long side along the wash. A sandy shelf all round (ankle to knee
## to waist), a small deep middle you can swim in (up to 1.7 m), a low damp bank with a pale mineral line, a
## muddy silt strip right at the waterline. Reeds on the far bank and in the shallow west end, rushes, floating
## pondweed and algae slicks. The near bank (camera side) stays low so nothing hides the captain.
## Since the mechanics library (2026-12-14) it is a WaterPool (mechanics/water) with Halden's own touches: the
## rock sill (steeper east end), the reedy west end, the silt strip, its plants. Wading and swimming are not here:
## every body uses mechanics/water/water_mover.gd for any WaterBody.
##   HaldenFlats makes it before the ground: pond.setup(centre, angle, base_height_fn); then height_at() runs every
##   height through pond.carve(), build_ground() asks pond.patch_rect() for the fine ground patch, and after the
##   ground exists pond.build(main) bakes the depth map, adds the water and plants.

const A := 9.0                     # half length (m) along the wash
const B := 6.0                     # half width (m) across it
const SWIM_IN := WaterMover.SWIM_IN    # (kept for older callers: the rule lives in the water mover)
const SWIM_OUT := WaterMover.SWIM_OUT
const MAP_SIZE := 30.0             # depth map: square around the centre (m)
const MAP_N := 240                 # 12.5 cm texels
const PATCH := 17.5                # fine ground patch half size (m), a whole number of 2.5 m terrain cells

var plants_placed := 0


func _init() -> void:
	half_len = A
	half_wid = B
	deep = 1.7
	patch = PATCH
	cell = MAP_SIZE / MAP_N


## the shelf is steeper at the sill (east, +u) end and widest in the reedy west end
func _steep(ct: float, _st: float) -> float:
	return 1.0 + 0.45 * pow(maxf(ct, 0.0), 2.0) - 0.2 * pow(maxf(-ct, 0.0), 2.0)


## bed depth for s metres in from the shore: ankle at 0.9 m, knee at 2.8, waist at 4.0, deep (1.7) from 5.0
static func depth_of(s: float) -> float:
	if s <= 0.0:
		return 0.0
	return 0.18 * smoothstep(0.0, 0.9, s) + 0.37 * smoothstep(0.6, 2.8, s) + 0.5 * smoothstep(2.4, 4.0, s) + 0.65 * smoothstep(3.8, 5.0, s)


func depth_of_s(s: float) -> float:
	return depth_of(s)


## the silt strip just above the waterline (mud prints), wet sand under the water
func surface(x: float, z: float, _ground_h: float) -> StringName:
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


## where a floating bit starts: anywhere on the water, more of them under the reeds (far bank, west end) and in calm water
func drift_spot(rng: RandomNumberGenerator, kind: int) -> Vector2:
	for t in 200:
		var l := Vector2(rng.randf_range(-1, 1) * A, rng.randf_range(-1, 1) * B)
		var q := c + u * l.x + v * l.y
		var d := depth_at(q.x, q.y)
		if d < 0.06:
			continue
		var reedy := 0.0
		if l.y < -B * 0.3 or l.x < -A * 0.5:
			reedy = 1.0
		var w := 0.12 + 0.88 * reedy
		w *= 1.0 - 0.6 * smoothstep(0.9, 1.6, d)      # fewer over the deep middle
		if kind == 2:
			w *= 1.0 - smoothstep(0.6, 1.4, d)      # duckweed keeps to the shallow calm edges
		if rng.randf() < w:
			return q
	return c


func drift_counts() -> Array:
	return [60, 36, 26, 20, 24]


# ------------------------------------------------------------------ build
func build(main: Node3D, place: Node3D, foliage: Foliage) -> void:
	if map == null:
		_bake(place)
	_water(main)
	_plants(place, foliage)


func _bake(place: Node3D) -> void:
	bake(place.height_at, shore_out)


func _water(_main: Node3D) -> void:
	build_water()
	water.name = "PondWater"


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
		var lq := _world(l)
		drift.add_lily(Vector3(lq.x, level + 0.012, lq.y), rng.randf() * TAU, 0.8 * rng.randf_range(0.8, 1.4), rng.randf())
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
		var aq := _world(l)
		drift.add_duckweed(Vector3(aq.x, level + 0.006, aq.y), -tang, 0.9 * rng.randf_range(0.8, 1.5), rng.randf())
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
