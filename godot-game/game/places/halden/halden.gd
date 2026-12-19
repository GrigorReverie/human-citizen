extends Node3D
class_name HaldenFlats
## Halden Flats as a place, at true scale. Pad centre at the world origin (ship parks there, nose along +X), the
## paved apron is flat at height 0; beyond it the desert has gentle relief, a dry wash, a cliff band up-screen
## and the outpost to the east. Everything natural is an instance of the Blender biome kit, placed by rules
## from one seed (plant communities, rock family), plus a few hand-placed landmarks.
##   main.add HaldenFlats, then build_ground() and build_props(); height_at(x, z) is the walking height.
## Camera: up-screen is (+x, -z), screen-right is (+x, +z).

const TERRAIN := preload("res://shaders/terrain.gdshader")
const SIZE := 640.0
const N := 257                      # terrain vertices per side (2.5 m cells)
const UP := Vector2(0.7071, -0.7071)
const RIGHT := Vector2(0.7071, 0.7071)
const CLIFF_S := 176.0
var cave_lip := Vector3.ZERO          # world point on the floor at the cave rock's mouth (the generated cave starts here)              # the cliff band sits this far up-screen of the pad
const SEED := 2026

var main: Node3D
var foliage: Foliage
var pond: HaldenPond             # the seep pond in the wash (pond round 1)
var waters := Waters.new()       # every water body here (mechanics library): Fx, cover and movers read this
var _n1 := FastNoiseLite.new()
var _n2 := FastNoiseLite.new()
var _n3 := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_n1.seed = SEED
	_n1.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n1.frequency = 0.0075
	_n1.fractal_octaves = 3
	_n2.seed = SEED + 1
	_n2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n2.frequency = 0.045
	_n3.seed = SEED + 2
	_n3.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n3.frequency = 0.012
	_rng.seed = SEED
	# the seep pond: in the wash bed below the south thickets, by the lone tree, long side along the wash
	pond = HaldenPond.new()
	pond.name = "Pond"
	var px := -42.0
	var slope := (wash_z(px + 0.5) - wash_z(px - 0.5))
	pond.setup(Vector2(px, wash_z(px)), atan2(slope, 1.0), _base_height)
	waters.add(pond)


# ------------------------------------------------------------------ land shape
func wash_z(x: float) -> float:
	return 96.0 + 16.0 * sin(x * 0.018) - 0.12 * x + 6.0 * sin(x * 0.047 + 1.3)


func wash_dist(x: float, z: float) -> float:
	return absf(z - wash_z(x))


func _yard_dist(x: float, z: float) -> float:
	var ox := maxf(maxf(60.0 - x, x - 128.0), 0.0)
	var oz := maxf(maxf(-64.0 - z, z - 14.0), 0.0)
	return sqrt(ox * ox + oz * oz)


## walking height of the ground (metres). 0 on the pad, the apron and the outpost yard. The pond basin is cut in.
func height_at(x: float, z: float) -> float:
	var h := _base_height(x, z)
	return pond.carve(x, z, h) if pond else h


func _base_height(x: float, z: float) -> float:
	var da := maxf(absf(x), absf(z))
	var k := smoothstep(56.0, 105.0, da) * smoothstep(2.0, 30.0, _yard_dist(x, z))
	var s := x * UP.x + z * UP.y
	var h := (_n1.get_noise_2d(x, z) * 2.2 + _n2.get_noise_2d(x, z) * 0.35 + 1.5) * k
	h += smoothstep(105.0, 172.0, s) * 3.5 * k
	h += smoothstep(CLIFF_S - 1.0, CLIFF_S + 9.0, s) * 10.5
	var w := (1.0 - smoothstep(3.0, 11.0, wash_dist(x, z))) * smoothstep(56.0, 72.0, da)
	h = lerpf(h, minf(h, 0.25) - 0.75, w)
	return maxf(h, -0.9)


func normal_at(x: float, z: float) -> Vector3:
	var e := 1.25
	return Vector3(height_at(x - e, z) - height_at(x + e, z), 2.0 * e, height_at(x, z - e) - height_at(x, z + e)).normalized()


func moisture(x: float, z: float) -> float:
	return clampf((1.0 - smoothstep(5.0, 30.0, wash_dist(x, z))) * 0.9 + _n3.get_noise_2d(x + 500.0, z) * 0.35 + 0.18, 0.0, 1.0)


func _road(x: float, z: float) -> float:
	var r := 0.0
	if x > 50.0 and x < 130.0:
		r = 1.0 - smoothstep(2.6, 4.2, absf(z + 20.0))
	return maxf(r, 0.45 * (1.0 - smoothstep(0.0, 6.0, _yard_dist(x, z))))


## ground type for footprints and dust (FxSurfaces keys), matching the terrain paint masks
func surface_at(p: Vector3) -> StringName:
	var x := p.x
	var z := p.z
	if maxf(absf(x), absf(z)) < 52.5:
		return &"hard"                       # paved pad and apron
	if pond:
		var ps := pond.surface(x, z, height_at(x, z))
		if ps != &"":
			return ps                        # silt at the waterline, wet sand round the pond
	if wash_dist(x, z) < 6.5:
		return &"sand"                       # dry wash bed
	var s := x * UP.x + z * UP.y
	if s > CLIFF_S + 2.0:
		return &"hard"                       # cliff rock
	if smoothstep(0.2, 0.45, _n3.get_noise_2d(x - 900.0, z + 120.0)) > 0.5:
		return &"salt"                       # pale crust patches
	return &"dust"                           # open plain, gravel, road and yard dirt


## painted ground colour at p for the dust a step throws up (alpha 0 on the paved apron: grit keeps its own colour)
func ground_colour(p: Vector3) -> Color:
	match surface_at(p):
		&"hard":
			return Color(0, 0, 0, 0)
		&"salt":
			return Color(0.788, 0.604, 0.4).lerp(Color(0.94, 0.92, 0.88), 0.6)
		&"sand":
			return Color(0.878, 0.788, 0.635)
	return Color(0.827, 0.647, 0.42)        # the plain's sand-dust (terrain c_sand)


func ground_y(p: Vector3) -> float:
	return height_at(p.x, p.z)


## true where nature may be placed: off the apron, the yard, the road, below the cliffs
func free_spot(x: float, z: float, margin := 0.0) -> bool:
	if maxf(absf(x), absf(z)) < 55.5 + margin:
		return false
	if _yard_dist(x, z) < 3.0 + margin:
		return false
	if maxf(absf(x), absf(z)) > SIZE * 0.5 - 20.0:
		return false
	return x * UP.x + z * UP.y < CLIFF_S - 7.0 - margin


# ------------------------------------------------------------------ ground
func build_ground() -> void:
	var step := SIZE / float(N - 1)
	var pv := PackedVector3Array()
	var nv := PackedVector3Array()
	var cv := PackedColorArray()
	pv.resize(N * N)
	nv.resize(N * N)
	cv.resize(N * N)
	for j in N:
		for i in N:
			var x := -SIZE * 0.5 + i * step
			var z := -SIZE * 0.5 + j * step
			var k := j * N + i
			pv[k] = Vector3(x, height_at(x, z), z)
			nv[k] = normal_at(x, z)
			cv[k] = _paint(x, z)
	# the pond's fine patch replaces the coarse cells under it (2.5 m cells are too coarse for a shore)
	var pr := pond.patch_rect() if pond else Rect2(-1.0e6, -1.0e6, 0.0, 0.0)   # no pond (generated planet windows): no fine patch
	var pi0 := roundi((pr.position.x + SIZE * 0.5) / step)
	var pj0 := roundi((pr.position.y + SIZE * 0.5) / step)
	var pn := roundi(pr.size.x / step)
	var idx := PackedInt32Array()
	idx.resize((N - 1) * (N - 1) * 6)
	var q := 0
	for j in N - 1:
		for i in N - 1:
			if i >= pi0 and i < pi0 + pn and j >= pj0 and j < pj0 + pn:
				continue
			var a := j * N + i
			idx[q] = a
			idx[q + 1] = a + 1
			idx[q + 2] = a + N
			idx[q + 3] = a + 1
			idx[q + 4] = a + N + 1
			idx[q + 5] = a + N
			q += 6
	idx.resize(q)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pv
	arr[Mesh.ARRAY_NORMAL] = nv
	arr[Mesh.ARRAY_COLOR] = cv
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := ShaderMaterial.new()
	m.shader = TERRAIN
	_ground_mesh("Terrain", mesh, m)
	if pond:
		add_child(pond)
		pond._bake(self)
		_pond_patch(pv, pi0, pj0, pn, m)


func _ground_mesh(nm: String, mesh: ArrayMesh, m: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(mesh.get_faces())
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


## ground paint masks (vertex colour): r wash bed, g gravel, b crust, a road
func _paint(x: float, z: float) -> Color:
	var s := x * UP.x + z * UP.y
	var bed := 1.0 - smoothstep(4.0, 9.5, wash_dist(x, z))
	var grav := clampf(smoothstep(120.0, 168.0, s) + smoothstep(0.25, 0.6, _n3.get_noise_2d(x * 2.0, z * 2.0 + 300.0)) * 0.7, 0.0, 1.0)
	var crust := smoothstep(0.2, 0.45, _n3.get_noise_2d(x - 900.0, z + 120.0)) * (1.0 - bed)
	return Color(bed, grav, crust, _road(x, z))


## the pond's ground: 25 cm cells over the coarse cells it replaces. Away from the pond it follows the coarse
## triangles exactly (no crack at the edge, and no new crease lines from the sharper wash bank), and eases into the
## true height (the basin and its lip) from 8 m out from the shore.
func _pond_patch(cpv: PackedVector3Array, pi0: int, pj0: int, pn: int, coarse_mat: ShaderMaterial) -> void:
	var cell := 0.25
	var step := SIZE / float(N - 1)
	var x0 := -SIZE * 0.5 + pi0 * step
	var z0 := -SIZE * 0.5 + pj0 * step
	var span := pn * step
	var M := roundi(span / cell) + 1
	var pv := PackedVector3Array()
	var nv := PackedVector3Array()
	var cv := PackedColorArray()
	pv.resize(M * M)
	nv.resize(M * M)
	cv.resize(M * M)
	var hh := PackedFloat32Array()
	hh.resize(M * M)
	for j in M:
		for i in M:
			var x := x0 + i * cell
			var z := z0 + j * cell
			var w := _pond_w(x, z)
			var hc := _coarse_h(cpv, x, z)
			hh[j * M + i] = lerpf(hc, height_at(x, z), w)
	for j in M:
		for i in M:
			var k := j * M + i
			var x := x0 + i * cell
			var z := z0 + j * cell
			pv[k] = Vector3(x, hh[k], z)
			var hl := hh[j * M + maxi(i - 1, 0)]
			var hr := hh[j * M + mini(i + 1, M - 1)]
			var hu := hh[maxi(j - 1, 0) * M + i]
			var hd := hh[mini(j + 1, M - 1) * M + i]
			var n := Vector3(hl - hr, 2.0 * cell, hu - hd).normalized()
			nv[k] = normal_at(x, z).lerp(n, _pond_w(x, z)).normalized()
			cv[k] = _paint(x, z)
	var idx := PackedInt32Array()
	idx.resize((M - 1) * (M - 1) * 6)
	var q := 0
	for j in M - 1:
		for i in M - 1:
			var a := j * M + i
			idx[q] = a
			idx[q + 1] = a + 1
			idx[q + 2] = a + M
			idx[q + 3] = a + 1
			idx[q + 4] = a + M + 1
			idx[q + 5] = a + M
			q += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pv
	arr[Mesh.ARRAY_NORMAL] = nv
	arr[Mesh.ARRAY_COLOR] = cv
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	# one terrain material for both meshes (the foliage sets its cover map on it); the bank code only runs in the pond
	# rectangle, where the coarse cells are gone
	coarse_mat.set_shader_parameter("pond_map", pond.map_tex)
	coarse_mat.set_shader_parameter("pond_rect", pond.map_rect())
	_ground_mesh("PondGround", mesh, coarse_mat)


func _pond_w(x: float, z: float) -> float:
	return 1.0 - smoothstep(5.5, 8.0, -pond.inward(x, z))


## the height the coarse terrain triangles give at x, z (same split as build_ground)
func _coarse_h(cpv: PackedVector3Array, x: float, z: float) -> float:
	var step := SIZE / float(N - 1)
	var fi := (x + SIZE * 0.5) / step
	var fj := (z + SIZE * 0.5) / step
	var i := clampi(int(floor(fi)), 0, N - 2)
	var j := clampi(int(floor(fj)), 0, N - 2)
	var fx := fi - i
	var fz := fj - j
	var h00 := cpv[j * N + i].y
	var h10 := cpv[j * N + i + 1].y
	var h01 := cpv[(j + 1) * N + i].y
	var h11 := cpv[(j + 1) * N + i + 1].y
	if fx + fz <= 1.0:
		return h00 + fx * (h10 - h00) + fz * (h01 - h00)
	return h11 + (1.0 - fx) * (h01 - h11) + (1.0 - fz) * (h10 - h11)


# ------------------------------------------------------------------ everything standing on it
func build_props() -> void:
	foliage = Foliage.new()
	foliage.name = "Foliage"
	foliage.cover_rect = Rect2(-SIZE * 0.5, -SIZE * 0.5, SIZE, SIZE)
	foliage.cover_material = get_node("Terrain").material_override
	add_child(foliage)
	_pad_furniture()
	_outpost()
	_cliffs()
	_landmarks()
	_plants()
	_rocks()
	pond.build(main, self, foliage)
	foliage.commit(main.hf)


func _put(key: String, x: float, z: float, scl: float, kind: String, dens := 0.0, block := false, sink := 0.0) -> void:
	var v: Array = foliage.variants(key)
	if v.is_empty():
		return
	var name: String = v[_rng.randi() % v.size()]
	var yaw := _rng.randf() * TAU
	if pond and pond.keep_out(x, z, 3.0 if kind == "rock" or kind == "tree" else 1.2):
		return                               # (the draws above still happen, so the rest of the scatter is unchanged)
	foliage.add(name, Vector3(x, height_at(x, z) - sink, z), yaw, scl, kind, dens, block)


func _bush(x: float, z: float, m: float, big := 1.0) -> void:
	# plant community by moisture: creosote and green sage near the wash, dry sage and brush on the flats,
	# yucca and cactus on the dry gravel
	var r := _rng.randf()
	var s := _rng.randf_range(0.8, 1.35) * big
	if m > 0.6:
		if r < 0.5:
			_put("plant:creosote:live", x, z, s, "bush", 0.72)
		elif r < 0.85:
			_put("plant:sage:live", x, z, s * 1.1, "bush", 0.85)
		else:
			_put("plant:brush:live", x, z, s, "bush", 0.55)
	elif m > 0.3:
		if r < 0.45:
			_put("plant:sage:live", x, z, s, "bush", 0.85)
		elif r < 0.7:
			_put("plant:sage:dry", x, z, s, "bush", 0.6)
		elif r < 0.85:
			_put("plant:creosote:dry", x, z, s, "bush", 0.45)
		else:
			_put("plant:brush:dry", x, z, s, "bush", 0.5)
	else:
		if r < 0.3:
			_put("plant:sage:dry", x, z, s * 0.9, "bush", 0.6)
		elif r < 0.45:
			_put("plant:sage:dead", x, z, s, "bush", 0.25)
		elif r < 0.65:
			_put("plant:yucca:live" if _rng.randf() < 0.7 else "plant:yucca:dry", x, z, s, "stiff", 0.3)
		elif r < 0.85:
			_put("plant:cactus:live" if _rng.randf() < 0.75 else "plant:cactus:dry", x, z, s, "cactus")
		else:
			_put("plant:creosote:dead", x, z, s, "bush", 0.2)


func _grass(x: float, z: float, m: float) -> void:
	var st := "live" if m > 0.6 else ("dry" if m > 0.25 or _rng.randf() < 0.6 else "dead")
	_put("plant:grass:" + st, x, z, _rng.randf_range(0.6, 1.15), "grass", 0.4)


func _clump(cx: float, cz: float, count: int, spread: float, m_set := -1.0) -> void:
	var m := moisture(cx, cz) if m_set < 0.0 else m_set
	for i in count:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * spread
		var x := cx + cos(a) * r
		var z := cz + sin(a) * r
		if free_spot(x, z) and wash_dist(x, z) > 3.5:
			_bush(x, z, m, 1.25 if m_set >= 0.0 else 1.0)
	for i in count + 2:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * (spread + 2.5)
		var x := cx + cos(a) * r
		var z := cz + sin(a) * r
		if free_spot(x, z) and wash_dist(x, z) > 2.5:
			_grass(x, z, m)


## a thicket you can hide in: head-high creosote in the middle, big sage around it, brush and grass at the edge
func _thicket(cx: float, cz: float) -> void:
	for i in 10:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * (1.6 if i < 4 else 3.2)
		var x := cx + cos(a) * r
		var z := cz + sin(a) * r
		if not free_spot(x, z):
			continue
		if i < 4:
			_put("plant:creosote:live", x, z, _rng.randf_range(1.15, 1.45), "bush", 0.72)
		elif i < 8:
			_put("plant:sage:live", x, z, _rng.randf_range(1.3, 1.7), "bush", 0.85)
		else:
			_put("plant:brush:live", x, z, _rng.randf_range(1.0, 1.3), "bush", 0.55)
	for i in 9:
		var a := _rng.randf() * TAU
		var r := 2.0 + _rng.randf() * 3.5
		if free_spot(cx + cos(a) * r, cz + sin(a) * r):
			_grass(cx + cos(a) * r, cz + sin(a) * r, 0.7)


## hand-placed: the thickets by the south edge of the apron (first cover you meet), the cave rock, the lone tree
func _landmarks() -> void:
	for c in [Vector2(-30, 63), Vector2(-15, 68), Vector2(-45, 70), Vector2(4, 64), Vector2(-28, 80), Vector2(-60, 62)]:
		_thicket(c.x, c.y)
	# the cave rock: its mouth turned square to the camera (cave generator round 2), so the generated cave behind it
	# runs straight into the scene like its plate; solid all round except the mouth and its throat
	var o := RIGHT * -120.0 + UP * 62.0
	foliage.add(foliage.variants("rock:outcrop")[0], Vector3(o.x, height_at(o.x, o.y) - 0.6, o.y), deg_to_rad(-90.0), 1.0, "rock", 0.0, true, true)
	var toward := -UP                          # the mouth looks at the camera
	var side := RIGHT
	_solid_cyl(Vector3(o.x, 0, o.y) - Vector3(toward.x, 0, toward.y) * 1.2, 8.0, 12.0)
	for sg in [-1.0, 1.0]:
		var c: Vector2 = o + toward * 6.6 + side * sg * 5.4
		_solid_cyl(Vector3(c.x, 0, c.y), 2.6, 12.0)
	var lip := o + toward * 8.4
	cave_lip = Vector3(lip.x, height_at(lip.x, lip.y), lip.y)
	var t := Vector2(-52.0, wash_z(-52.0) - 9.0)
	foliage.add(foliage.variants("plant:tree:live")[0], Vector3(t.x, height_at(t.x, t.y) - 0.1, t.y), 0.6, 1.15, "tree", 0.0, false, true)
	_solid_cyl(Vector3(t.x, 0, t.y), 0.35, 3.0)


func _plants() -> void:
	# communities: clumps of 2 to 7 bushes with grass around them, more and bigger near the wash
	var tries := 0
	var placed := 0
	while placed < 190 and tries < 4000:
		tries += 1
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * 270.0
		var x := cos(a) * r
		var z := sin(a) * r
		if not free_spot(x, z, 2.0):
			continue
		var m := moisture(x, z)
		if _rng.randf() > 0.25 + 0.75 * m:
			continue
		_clump(x, z, 2 + int(_rng.randf() * (2.0 + 5.0 * m)), 2.0 + 2.5 * _rng.randf())
		placed += 1
	# loose grass tufts and single bushes between the clumps
	for i in 1500:
		var x := _rng.randf_range(-290.0, 290.0)
		var z := _rng.randf_range(-290.0, 290.0)
		if free_spot(x, z) and wash_dist(x, z) > 2.5:
			var m := moisture(x, z)
			if _rng.randf() < 0.3 + 0.7 * m:
				_grass(x, z, m)
	for i in 260:
		var x := _rng.randf_range(-280.0, 280.0)
		var z := _rng.randf_range(-280.0, 280.0)
		if free_spot(x, z, 1.0) and wash_dist(x, z) > 3.5:
			_bush(x, z, moisture(x, z))
	# trees keep to the banks of the wash, where the water is; a few dead ones stand out on the flats
	var x := -280.0
	while x < 280.0:
		x += _rng.randf_range(26.0, 60.0)
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var z := wash_z(x) + side * _rng.randf_range(7.0, 12.0)
		if free_spot(x, z, 4.0):
			var live := _rng.randf() < 0.75
			var key := "plant:tree:live" if live else "plant:tree:dry"
			var scl := _rng.randf_range(0.85, 1.25)
			var v: Array = foliage.variants(key)
			var tn: String = v[_rng.randi() % v.size()]
			var ty := _rng.randf() * TAU
			if not pond.keep_out(x, z, 3.0):
				foliage.add(tn, Vector3(x, height_at(x, z) - 0.1, z), ty, scl, "tree")
				_solid_cyl(Vector3(x, 0, z), 0.3 * scl, 3.0)
	for i in 5:
		var px := _rng.randf_range(-240.0, 240.0)
		var pz := _rng.randf_range(-240.0, 240.0)
		if free_spot(px, pz, 6.0) and wash_dist(px, pz) > 20.0:
			var v: Array = foliage.variants("plant:tree:dead")
			foliage.add(v[_rng.randi() % v.size()], Vector3(px, height_at(px, pz) - 0.1, pz), _rng.randf() * TAU, _rng.randf_range(0.8, 1.1), "deadtree")
			_solid_cyl(Vector3(px, 0, pz), 0.28, 3.0)
	# ground clutter: twigs and leaf litter under plants, pebbles and flat stones on gravel
	for i in 700:
		var cx := _rng.randf_range(-260.0, 260.0)
		var cz := _rng.randf_range(-260.0, 260.0)
		if free_spot(cx, cz):
			var k: String = ["clutter:twigs", "clutter:branch", "clutter:pebbles", "clutter:flatstones", "clutter:pebbles"][_rng.randi() % 5]
			_put(k, cx, cz, _rng.randf_range(0.7, 1.3), "clutter", 0.0, false, 0.01)


func _rocks() -> void:
	# rock family: scree and boulders gather under the cliffs and thin out across the flats
	for i in 520:
		var x := _rng.randf_range(-285.0, 285.0)
		var z := _rng.randf_range(-285.0, 285.0)
		if not free_spot(x, z, 1.0):
			continue
		var s := x * UP.x + z * UP.y
		var near := smoothstep(95.0, 168.0, s)
		var w := 1.0 - smoothstep(2.0, 10.0, wash_dist(x, z))
		if _rng.randf() > 0.12 + 0.88 * maxf(near, w * 0.6):
			continue
		var r := _rng.randf()
		if r < 0.5:
			_put("rock:boulderS", x, z, _rng.randf_range(0.7, 1.3), "rock", 0.0, false, 0.12)
		elif r < 0.72:
			_put("rock:boulderM", x, z, _rng.randf_range(0.8, 1.2), "rock", 0.0, true, 0.25)
			_solid_cyl(Vector3(x, 0, z), 0.95, 1.4)
		elif r < 0.84:
			_put("rock:slab", x, z, _rng.randf_range(0.8, 1.3), "rock", 0.0, false, 0.1)
		elif r < 0.94 or near < 0.5:
			_put("rock:scree", x, z, _rng.randf_range(0.8, 1.2), "rock", 0.0, false, 0.08)
		else:
			_put("rock:boulderL", x, z, _rng.randf_range(0.8, 1.15), "rock", 0.0, true, 0.45)
			_solid_cyl(Vector3(x, 0, z), 2.0, 2.6)
	# hoodoos: a short line of pillars standing off the cliff
	for i in 6:
		var t := -150.0 + i * 55.0 + _rng.randf_range(-12.0, 12.0)
		var p := RIGHT * t + UP * (CLIFF_S - _rng.randf_range(22.0, 48.0))
		if free_spot(p.x, p.y, 3.0):
			var big := i % 3 == 1
			_put("rock:hoodooL" if big else "rock:hoodooS", p.x, p.y, 1.0, "rock", 0.0, true, 0.3)
			_solid_cyl(Vector3(p.x, 0, p.y), 2.0 if big else 1.0, 8.0)


## the cliff band: kit face modules side by side along the up-screen edge, profiles run in stretches
func _cliffs() -> void:
	var faces: Array = foliage.variants("cliff:face")
	var caps: Array = foliage.variants("cliff:cap")
	var t := -235.0
	var run := 0
	var prof := 0
	while t < 235.0:
		if run <= 0:
			run = 3 + _rng.randi() % 5
			prof = _rng.randi() % faces.size()
		run -= 1
		var back := _rng.randf_range(-1.2, 1.2)
		var p := RIGHT * t + UP * (CLIFF_S + 3.0 + back)
		var y := height_at(p.x, p.y - 0.0) * 0.0 + 3.2
		foliage.add(faces[prof], Vector3(p.x, y, p.y), deg_to_rad(-45.0), _rng.randf_range(0.98, 1.1), "rock")
		if _rng.randf() < 0.5:
			var c := RIGHT * (t + _rng.randf_range(-3.0, 3.0)) + UP * (CLIFF_S + 7.0)
			foliage.add(caps[_rng.randi() % caps.size()], Vector3(c.x, height_at(c.x, c.y) - 0.1, c.y), _rng.randf() * TAU, 1.6, "rock")
		t += 8.7
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(520.0, 30.0, 8.0)
	cs.shape = sh
	body.add_child(cs)
	var mid := UP * (CLIFF_S + 5.0)
	body.position = Vector3(mid.x, 8.0, mid.y)
	body.rotation.y = deg_to_rad(-45.0)
	add_child(body)


func _solid_cyl(base: Vector3, radius: float, height: float, force := false) -> void:
	if pond and not force and pond.keep_out(base.x, base.z, 3.0):
		return                               # its rock or tree was left out of the pond
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height + 4.0
	cs.shape = sh
	body.add_child(cs)
	body.position = Vector3(base.x, height_at(base.x, base.z) + height * 0.5 - 1.0, base.z)
	add_child(body)


# ------------------------------------------------------------------ built things (greybox, real sizes)
func _pad_furniture() -> void:
	var steel: Material = main.toon(Color("8e9296"))
	var dark: Material = main.toon(Color("3b3f44"))
	var amber: Material = main.toon(Color("e0a43a"))
	var lamp_glow: Material = main.toon(Color("fff1c8"), 1.0)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var p := Vector3(cos(a), 0, sin(a)) * 37.5
		main._cyl(p, 0.14, 9.0, steel)
		main._box(p + Vector3(0, 9.0, 0), Vector3(0.9, 0.25, 0.45), dark)
		main._box(p + Vector3(0, 8.86, 0), Vector3(0.7, 0.05, 0.3), lamp_glow)
		StillLights.mark_at(main, p + Vector3(0, 8.7, 0), "pad_lamp")    # lights the pad at night (speed round 1)
		main._box(p, Vector3(0.6, 0.3, 0.6), dark, true)
	for i in 28:
		var t := float(i) / 28.0 * 4.0
		var side := int(t)
		var f := fmod(t, 1.0) * 105.0 - 52.5
		var q: Vector3 = [Vector3(f, 0, -51.5), Vector3(51.5, 0, f), Vector3(-f, 0, 51.5), Vector3(-51.5, 0, -f)][side]
		if side == 1 and absf(q.z + 20.0) < 5.0:
			continue          # the road gate
		main._box(q, Vector3(0.3, 0.9, 0.3), amber, true)
	# pad office: one storey (3 m) with a 2.2 m door
	var office := Vector3(44, 0, -40)
	var wall: Material = main.toon(Color("b8b5ad"))
	main._box(office, Vector3(8, 3.0, 5), wall, true)
	main._box(office + Vector3(0, 3.0, 0), Vector3(8.4, 0.25, 5.4), dark)
	main._box(office + Vector3(-1.5, 0, 2.51), Vector3(1.1, 2.2, 0.05), dark)
	main._box(office + Vector3(1.6, 1.1, 2.51), Vector3(2.4, 1.0, 0.05), main.toon(Color("7d9fae")))
	main._box(office + Vector3(-1.5, 2.25, 2.55), Vector3(1.3, 0.1, 0.1), main.toon(Color("d9642c")))
	var crate: Material = main.toon(Color("8d8c7b"))
	var crate2: Material = main.toon(Color("6d7161"))
	var spots := [Vector3(-40, 0, -18), Vector3(-38.6, 0, -18), Vector3(-37.2, 0, -18), Vector3(-40, 0, -16.6), Vector3(-38.6, 0, -16.6)]
	for i in spots.size():
		main._box(spots[i], Vector3(1.25, 1.25, 1.25), crate if i % 2 == 0 else crate2, true)
	main._box(Vector3(-40, 1.25, -18), Vector3(1.25, 1.25, 1.25), crate2, true)


## the outpost east of the pad, along the road: greybox shapes at real sizes (storeys 3 m, doors 2.2 m)
func _outpost() -> void:
	var wall: Material = main.toon(Color("bdb8ac"))
	var wall2: Material = main.toon(Color("a9a08e"))
	var dark: Material = main.toon(Color("3b3f44"))
	var steel: Material = main.toon(Color("8e9296"))
	var glass: Material = main.toon(Color("7d9fae"))
	var orange: Material = main.toon(Color("d9642c"))
	var glow: Material = main.toon(Color("fff1c8"), 1.0)
	# two-storey office (12 x 6 x 6 m), door and windows face the road
	var o := Vector3(78, 0, -33)
	main._box(o, Vector3(12, 6.0, 6), wall, true)
	main._box(o + Vector3(0, 6.0, 0), Vector3(12.5, 0.3, 6.5), dark)
	main._box(o + Vector3(0, 3.0, 3.02), Vector3(12.0, 0.12, 0.06), dark)
	main._box(o + Vector3(-3.5, 0, 3.02), Vector3(1.2, 2.2, 0.06), dark)
	main._box(o + Vector3(-3.5, 2.3, 3.1), Vector3(1.6, 0.1, 0.5), orange)
	for wx in [-0.5, 2.2, 4.6]:
		main._box(o + Vector3(wx, 1.1, 3.02), Vector3(1.6, 1.0, 0.06), glass)
	for wx in [-4.6, -2.0, 0.6, 3.2]:
		main._box(o + Vector3(wx, 4.1, 3.02), Vector3(1.6, 1.0, 0.06), glass)
	main._box(o + Vector3(4.0, 6.3, -1.0), Vector3(2.0, 1.0, 1.6), steel)          # roof unit
	# habitat dome (10 m across)
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 5.0
	sm.height = 5.0
	sm.is_hemisphere = true
	sm.radial_segments = 28
	sm.rings = 10
	dome.mesh = sm
	dome.material_override = wall2
	dome.position = Vector3(97, 0, -40)
	main.add_child(dome)
	main.hf.add_caster(dome)
	_solid_cyl_flat(Vector3(97, 0, -40), 5.0, 5.0)
	main._box(Vector3(97, 0, -34.6), Vector3(1.6, 2.4, 1.2), wall2, true)             # airlock porch
	main._box(Vector3(97, 0, -33.98), Vector3(1.1, 2.2, 0.06), dark)
	# vehicle shed (10 x 4.5 x 7 m) with an open front
	var s := Vector3(114, 0, -37)
	main._box(s + Vector3(0, 0, -3.3), Vector3(10, 4.5, 0.4), wall, true)
	main._box(s + Vector3(-4.8, 0, 0), Vector3(0.4, 4.5, 7), wall, true)
	main._box(s + Vector3(4.8, 0, 0), Vector3(0.4, 4.5, 7), wall, true)
	main._box(s + Vector3(0, 4.5, 0), Vector3(10.6, 0.3, 7.6), dark)
	# water and fuel tanks south of the road
	for tx in [72.0, 78.5]:
		main._cyl(Vector3(tx, 0, -6), 2.2, 5.0, steel)
		_solid_cyl_flat(Vector3(tx, 0, -6), 2.2, 5.0)
		main._cyl(Vector3(tx, 5.0, -6), 0.5, 0.4, dark)
	main._box(Vector3(75.2, 0.4, -6), Vector3(4.6, 0.2, 0.2), dark)
	# comms mast (18 m) with a dish
	main._cyl(Vector3(90, 0, -54), 0.16, 18.0, steel)
	main._box(Vector3(90, 0, -54), Vector3(1.2, 0.4, 1.2), dark, true)
	main._box(Vector3(90, 14.0, -53.6), Vector3(1.8, 1.8, 0.2), wall)
	main._box(Vector3(90, 17.8, -54), Vector3(0.3, 0.3, 0.3), orange)
	# solar rows
	for row in 4:
		var z := -9.0 + row * 4.2
		for seg in 3:
			var x := 96.0 + seg * 7.0
			var panel: MeshInstance3D = main._box(Vector3(x, 1.0, z), Vector3(6.4, 0.08, 2.3), main.toon(Color("2f3b52")))
			panel.rotation.x = deg_to_rad(-24.0)
			main._cyl(Vector3(x - 2.6, 0, z), 0.06, 1.3, steel)
			main._cyl(Vector3(x + 2.6, 0, z), 0.06, 1.3, steel)
	# rover on the road
	var r := Vector3(64, 0, -20)
	main._box(r + Vector3(0, 0.55, 0), Vector3(4.4, 0.9, 1.9), main.toon(Color("c9b27a")), true)
	main._box(r + Vector3(0.9, 1.45, 0), Vector3(2.0, 0.8, 1.7), glass)
	for wx in [-1.5, 1.5]:
		for wz in [-1.0, 1.0]:
			main._box(r + Vector3(wx, 0, wz), Vector3(0.9, 0.9, 0.35), dark)
	# road lamps (6 m)
	for lx in [58.0, 86.0, 106.0, 124.0]:
		main._cyl(Vector3(lx, 0, -15.5), 0.09, 6.0, steel)
		main._box(Vector3(lx, 6.0, -16.0), Vector3(0.3, 0.12, 1.2), dark)
		main._box(Vector3(lx, 5.92, -16.3), Vector3(0.24, 0.05, 0.5), glow)
	# crates by the shed
	for i in 4:
		main._box(Vector3(107.0 + i * 1.35, 0, -31.5), Vector3(1.25, 1.25, 1.25), main.toon(Color("8d8c7b") if i % 2 == 0 else Color("6d7161")), true)


func _solid_cyl_flat(base: Vector3, radius: float, height: float) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height
	cs.shape = sh
	body.add_child(cs)
	body.position = base + Vector3(0, height * 0.5, 0)
	add_child(body)
