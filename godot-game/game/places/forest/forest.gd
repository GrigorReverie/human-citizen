extends Node3D
class_name ForestValley
## Tarrow Vale: the cold mountain forest on Tessaly's wet belt (forest round 1, greybox, 2026-12-14).
## Same place shape as HaldenFlats (height_at, normal_at, surface_at, ground_y, free_spot, build_ground, build_props),
## so halden_main's systems (weather, cover, watchers, foliage, effects, the shadow buffer) plug in unchanged.
##
## Layout in screen terms (camera looks up-screen = +x -z; s = metres up-screen, t = metres screen-right):
##   the landing terrace at the origin (flat at 0, the Brask's 66 m ring, a ranger hut), a meadow sloping down to the
##   river Tarrow about 110 m up-screen (riffles you can wade at the ford straight up from the pad, pools you swim in),
##   then the far bank and the mountain wall rising steeply up-screen: dense fir forest, the treeline round 90 m,
##   krummholz and alpine grass, rock bands, and the snow line round 120 m with snow that deepens to the waist higher up.
##   Left (screen) the valley head: the lake Greymere at +1.4 m fed by a mountain creek; the river leaves from its
##   right end and falls about 2% across the map. Down-screen the land rises gently into more forest.
## Everything is real size: firs 4.5 / 18 / 28 m, doors 2.2 m, storeys 3 m. Heights are walked on the drawn mesh
## (2 m cells), so prints, wading depth and the painted shore all agree with what you see.
## Water comes from the shared mechanics library: Greymere is a WaterPool, the creek + river Tarrow one WaterRiver
## (a centre line with surface height, half width and depth per point, so it slopes and carries a current), both in
## one Waters registry that the effects, cover and the captain's swim and wade rules read.

const TERRAIN := preload("res://shaders/forest_terrain.gdshader")
const TREE := preload("res://shaders/forest_tree.gdshader")
const SIZE := 640.0
const N := 321                      # 2 m cells
const STEP := 2.0
const CENTRE := Vector2(106.0, -106.0)  # the grid is pushed up-screen: that is where the mountain is
const X0 := -214.0                  # CENTRE.x - SIZE / 2
const Z0 := -426.0                  # CENTRE.y - SIZE / 2
const TILE := 32                    # cells per terrain tile (64 m): tiles off screen are not drawn
const UP := Vector2(0.7071068, -0.7071068)
const RIGHT := Vector2(0.7071068, 0.7071068)
const SEED := 3107
const TOP := 300.0                  # highest thing in the place (shadow buffer range)
## water
const LAKE_L := 1.4                 # Greymere surface
const LAKE_T := -205.0              # lake centre (t, s) and half axes
const LAKE_S := 92.0
const LAKE_A := 40.0
const LAKE_B := 26.0
const OUTLET_T := -165.0            # the river leaves the lake here
const INLET_T := -245.0             # the creek comes in here
## bands (metres above the pad); noise moves them a few metres either way
const TREELINE := 90.0
const SNOWLINE := 120.0

var main: Node3D
var foliage: Foliage
var waters := Waters.new()          # every water body here (halden_main hooks it to Fx, cover and movers)
var lake: WaterPool                 # Greymere
var river: WaterRiver               # the river Tarrow below the lake
var creek: WaterRiver               # the mountain creek that feeds the lake
var pond: WaterPool                 # (halden_main's name for the place's main still water: the lake)
var hm := PackedFloat32Array()      # mesh heights at the grid nodes
var mk := PackedColorArray()        # paint masks at the grid nodes: r wet, g gravel, b snow, a meadow
var built := false
var terrain_mat: ShaderMaterial
var tree_mat: ShaderMaterial
var tree_log: Array = []            # [key, base, scale] of every tree (tests, later the art swap)
var trees_placed := 0
var _n1 := FastNoiseLite.new()
var _n2 := FastNoiseLite.new()
var _n3 := FastNoiseLite.new()
var _n4 := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _bodies: Dictionary = {}         # chunk -> StaticBody3D (tree trunks, logs, boulders)


func _init() -> void:
	for p in [[_n1, 0.004, 3], [_n2, 0.02, 2], [_n3, 0.011, 2], [_n4, 0.07, 1]]:
		var n: FastNoiseLite = p[0]
		n.seed = SEED + p[1] * 1000
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = p[1]
		n.fractal_octaves = p[2]
	_rng.seed = SEED
	_make_water()


## the creek and the river as centre lines (every 4 m: surface, half width, depth from the design curves), each
## reaching a few metres into the lake, and the lake as a pool
func _make_water() -> void:
	# both run on under the lake, their surface sinking a few cm below it, so the lake plane covers their round ends
	# and the hand-over at the lake's tip is level: no seam, no outline step (see _lake_bed)
	creek = _river_body("Creek", -398.0, INLET_T + 16.0, 0.6)
	river = _river_body("Tarrow", OUTLET_T - 10.0, 430.0, 2.2)
	lake = WaterPool.new()
	lake.name = "Greymere"
	lake.half_len = LAKE_A
	lake.half_wid = LAKE_B
	lake.shelf_w = 4.0
	lake.shelf_d = 1.0
	lake.deep = 3.5
	lake.lip = 0.3
	lake.lip_out = 7.0
	lake.patch = 54.0
	lake.cell = 0.25
	var lc := xz(LAKE_S, LAKE_T)
	lake.setup(lc, atan2(RIGHT.y, RIGHT.x), func(x: float, z: float) -> float: return LAKE_L + 1.0)
	lake.level = LAKE_L
	waters.add(lake)
	pond = lake


func _river_body(nm: String, t0: float, t1: float, q: float) -> WaterRiver:
	var pts := PackedVector2Array()
	var sf := PackedFloat32Array()
	var hws := PackedFloat32Array()
	var dps := PackedFloat32Array()
	var t := t0
	while t <= t1 + 0.01:
		var tt := clampf(t, -9999.0, INLET_T - 0.1) if nm == "Creek" else maxf(t, OUTLET_T)
		pts.append(xz(sr(tt) if nm != "Creek" else sr(minf(t, INLET_T - 0.1)), t))
		var under := 0.0
		if nm == "Creek" and t > INLET_T + 2.4:
			under = 0.04 * (t - INLET_T - 2.4) / 13.6
		elif nm != "Creek" and t < OUTLET_T + 3.4:
			under = 0.04 * (OUTLET_T + 3.4 - t) / 13.4
		sf.append(lv(tt) - under)
		hws.append(maxf(ww(tt), 2.4))
		dps.append(wd(tt))
		t += 4.0
	var r := WaterRiver.new()
	r.name = nm
	r.setup(pts, sf, hws, dps, q)
	r.lip = 0.12
	waters.add(r)
	return r


# ------------------------------------------------------------------ frames
static func st(x: float, z: float) -> Vector2:
	return Vector2(x * UP.x + z * UP.y, x * RIGHT.x + z * RIGHT.y)        # (s up-screen, t screen-right)


static func xz(s: float, t: float) -> Vector2:
	return UP * s + RIGHT * t


# ------------------------------------------------------------------ the river Tarrow, the creek, Greymere
## water surface along the valley (m): the creek falls 5% into the lake, the river 2% then 1.4% beyond the pad
func lv(t: float) -> float:
	if t < INLET_T:
		return LAKE_L + 0.05 * (INLET_T - t)
	if t < OUTLET_T + 6.0:
		return LAKE_L                       # the outlet stays at lake level for 6 m: no step where the water meets
	if t < 0.0:
		return LAKE_L - 0.02 * (t - OUTLET_T - 6.0)
	return LAKE_L - 0.02 * (-OUTLET_T - 6.0) - 0.014 * t


## centre line of the water (s at t)
func sr(t: float) -> float:
	if t < INLET_T:
		return LAKE_S + 7.0 * sin(0.045 * (t - INLET_T)) + 4.0 * sin(0.11 * (t - INLET_T))
	var main_s := 104.0 + 13.0 * sin(0.0125 * t + 0.4) + 5.0 * sin(0.034 * t + 1.1)
	return lerpf(LAKE_S, main_s, smoothstep(OUTLET_T, OUTLET_T + 40.0, t))


## half width of the water (m)
func ww(t: float) -> float:
	if t < INLET_T:
		return 2.4
	if t < OUTLET_T:
		return 0.0
	return lerpf(4.5, 6.2 + 1.4 * sin(0.021 * t + 2.0) + 1.6 * _pool(t), smoothstep(OUTLET_T, OUTLET_T + 30.0, t))


func _g(t: float, c: float, w: float) -> float:
	return exp(-pow((t - c) / w, 2.0))


func _pool(t: float) -> float:
	return _g(t, -75.0, 30.0) + _g(t, 150.0, 34.0) + 0.5 * _g(t, 290.0, 30.0)


## deepest point of the bed at t (m): riffles about 0.42, pools to 1.8; the ford straight up from the pad stays a riffle
func wd(t: float) -> float:
	if t < INLET_T:
		return 0.35
	return 0.42 + 1.35 * _g(t, -75.0, 30.0) + 1.25 * _g(t, 150.0, 34.0) + 0.6 * _g(t, 290.0, 30.0)


## signed distance from the water's centre line, + = up-screen (far bank)
func river_d(s: float, t: float) -> float:
	var e := 0.5
	var slope := (sr(t + e) - sr(t - e)) / (2.0 * e)
	return (s - sr(t)) / sqrt(1.0 + slope * slope)


## metres in from the lake shore (negative outside)
func lake_in(s: float, t: float) -> float:
	var l := Vector2((t - LAKE_T) / LAKE_A, (s - LAKE_S) / LAKE_B)
	var a := atan2(l.y, l.x)
	var w := 1.0 + 0.06 * sin(3.0 * a + 0.7) + 0.04 * sin(5.0 * a + 2.1)
	var r := l.length() / w
	var ca := cos(a)
	var sa := sin(a)
	var rad := w / sqrt(ca * ca / (LAKE_A * LAKE_A) + sa * sa / (LAKE_B * LAKE_B))
	return (1.0 - r) * rad


static func lake_depth(s_in: float) -> float:
	if s_in <= 0.0:
		return 0.0
	return 0.25 * smoothstep(0.0, 1.5, s_in) + 0.75 * smoothstep(1.0, 4.0, s_in) + 2.2 * smoothstep(4.0, 14.0, s_in)


## the water surface at x, z (lake or river), or -INF where it is dry
func water_level(x: float, z: float) -> float:
	return waters.water_y(Vector3(x, height_at(x, z), z))


# ------------------------------------------------------------------ land shape
func height_at(x: float, z: float) -> float:
	if built:
		var h := mesh_h(x, z)
		if h > -1e8:
			return h
	return shape(x, z)


## the land as designed (the mesh samples this at 2 m)
func shape(x: float, z: float) -> float:
	var q := st(x, z)
	var s := q.x
	var t := q.y
	var d := river_d(s, t)
	var lev := lv(t)
	var fp := lev + 1.0                                  # floodplain: a metre above the water
	var flo: float
	if d < 0.0:
		# towards the pad and the camera: a long gentle rise, then the down-screen hills
		flo = fp + 0.012 * maxf(0.0, -d - 15.0) + _n1.get_noise_2d(x, z) * 0.9
		flo += 0.15 * maxf(0.0, -70.0 - s) + 6.0 * smoothstep(-90.0, -250.0, s) * (_n3.get_noise_2d(x, z) * 0.5 + 0.5)
	else:
		flo = fp + 0.8 + 0.03 * maxf(0.0, d - 8.0) + _n1.get_noise_2d(x, z) * 0.6
		flo += _mountain(d - _foot(t), t, x, z)
	# valley head: the walls close in left of the lake, the creek runs down its own gully
	var head := maxf(0.0, -268.0 - t)
	if head > 0.0:
		flo += 0.34 * head * smoothstep(4.0, 22.0, absf(d)) + 0.04 * head * head * 0.02
	var h := flo
	# the banks: a long low gravel bar on the camera side, a cut bank on the far side (the river cuts its own bed)
	var w := ww(t)
	if w > 0.0:
		var e := maxf(absf(d) - w, 0.0)
		var bank: float
		if d < 0.0:
			bank = lev + 1.0 * smoothstep(0.0, 12.0, e)
		else:
			bank = lev + 1.8 * smoothstep(0.0, 4.0, e)
		h = lerpf(bank, flo, smoothstep(4.0 if d > 0.0 else 9.0, 22.0, e))
	# round Greymere the ground settles to a metre above the water before the pool cuts its basin
	var li := lake_in(s, t)
	if li > -16.0:
		h = lerpf(LAKE_L + 1.0, h, smoothstep(-2.0, -16.0, li))
	# union of the basins: the lake's lip must not dam the river or the creek where they meet it
	h = minf(lake.carve(x, z, h), river.carve(x, z, creek.carve(x, z, h)))
	# the landing terrace: flat at 0 inside the 105 m apron, eased into the land by 78 m
	var da := maxf(absf(x), absf(z))
	var k := smoothstep(54.0, 78.0, da)
	return h * k


## where the mountain wall starts (metres up-screen of the river centre)
func _foot(t: float) -> float:
	return 38.0 + 10.0 * _n3.get_noise_1d(t * 0.6 + 400.0)


## the wall: steeper with height, spurs and gullies running down it, rough rock, a soft cap near the summits
func _mountain(u: float, t: float, x: float, z: float) -> float:
	if u <= 0.0:
		return 0.0
	var m := 0.42 * u + 0.0009 * u * u
	var sp := minf(0.1 * u, 22.0) * sin(0.03 * t + 1.7 * _n3.get_noise_2d(t * 0.3, u * 0.3))
	m += sp
	m += _n2.get_noise_2d(x, z) * minf(u * 0.04, 4.0) + _n4.get_noise_2d(x, z) * minf(u * 0.012, 1.2)
	if m > 190.0:
		m = 190.0 + (m - 190.0) * 0.4
	return m


## spur (+) or gully (-) at a point on the wall: gullies are avalanche chutes, no big trees in them
func gully(x: float, z: float) -> float:
	var q := st(x, z)
	var u := river_d(q.x, q.y) - _foot(q.y)
	if u <= 0.0:
		return 0.0
	return minf(0.1 * u, 22.0) * sin(0.03 * q.y + 1.7 * _n3.get_noise_2d(q.y * 0.3, u * 0.3))


func normal_at(x: float, z: float) -> Vector3:
	var e := 1.0
	return Vector3(height_at(x - e, z) - height_at(x + e, z), 2.0 * e, height_at(x, z - e) - height_at(x, z + e)).normalized()


func treeline_at(x: float, z: float) -> float:
	return TREELINE + 8.0 * _n3.get_noise_2d(x * 0.7 + 90.0, z * 0.7)


func snowline_at(x: float, z: float) -> float:
	return SNOWLINE + 7.0 * _n3.get_noise_2d(x * 0.9 - 300.0, z * 0.9) + 3.0 * _n2.get_noise_2d(x * 1.5, z * 1.5)


## the mesh height at x, z: the same triangles the ground is drawn and walked on
func mesh_h(x: float, z: float) -> float:
	var fi := (x - X0) / STEP
	var fj := (z - Z0) / STEP
	if fi < 0.0 or fj < 0.0 or fi > N - 1 or fj > N - 1:
		return -INF
	var i := clampi(int(floor(fi)), 0, N - 2)
	var j := clampi(int(floor(fj)), 0, N - 2)
	var fx := fi - i
	var fz := fj - j
	var h00 := hm[j * N + i]
	var h10 := hm[j * N + i + 1]
	var h01 := hm[(j + 1) * N + i]
	var h11 := hm[(j + 1) * N + i + 1]
	if fx + fz <= 1.0:
		return h00 + fx * (h10 - h00) + fz * (h01 - h00)
	return h11 + (1.0 - fx) * (h01 - h11) + (1.0 - fz) * (h10 - h11)


## the paint masks at x, z (bilinear over the grid): r wet, g gravel, b snow, a meadow
func mask_at(x: float, z: float) -> Color:
	var fi := clampf((x - X0) / STEP, 0.0, N - 1.001)
	var fj := clampf((z - Z0) / STEP, 0.0, N - 1.001)
	var i := int(fi)
	var j := int(fj)
	var a := mk[j * N + i].lerp(mk[j * N + i + 1], fi - i)
	var b := mk[(j + 1) * N + i].lerp(mk[(j + 1) * N + i + 1], fi - i)
	return a.lerp(b, fj - j)


func slope_at(x: float, z: float) -> float:
	return rad_to_deg(acos(clampf(normal_at(x, z).y, -1.0, 1.0)))


# ------------------------------------------------------------------ gameplay queries
## ground type for footprints, puffs, sinking (FxSurfaces keys)
func surface_at(p: Vector3) -> StringName:
	var x := p.x
	var z := p.z
	if maxf(absf(x), absf(z)) < 52.5:
		return &"gravel"                     # the compacted landing terrace
	var ws := waters.surface(x, z, height_at(x, z))
	if ws != &"":
		return ws                            # river bed and bars, the lake's silt and beach
	var m := mask_at(x, z)
	if m.b > 0.5:
		return &"snow"
	if m.r > 0.55:
		return &"mud"                        # wet banks, lake silt, seeps
	if m.g > 0.5:
		return &"gravel"                     # river bars
	if slope_at(x, z) > 38.0:
		return &"hard"                       # rock bands
	return &"litter"                         # needles, moss and meadow grass


func ground_y(p: Vector3) -> float:
	return height_at(p.x, p.z)


## snow lying at p (m): ankle-deep at the patchy edge, knee-deep 12 m higher, to the waist 30 m above the line
func snow_depth(p: Vector3) -> float:
	var m := mask_at(p.x, p.z).b
	if m <= 0.5:
		return 0.0
	var over := p.y - snowline_at(p.x, p.z)
	var d := 0.06 + 0.86 * pow(clampf(over / 32.0, 0.0, 1.0), 0.8)
	return clampf(d * smoothstep(0.5, 0.8, m) + 0.06 * _n4.get_noise_2d(p.x * 2.0, p.z * 2.0), 0.03, 1.05)


## true where nature may be placed: off the landing terrace and the hut, inside the map
func free_spot(x: float, z: float, margin := 0.0) -> bool:
	if maxf(absf(x), absf(z)) < 55.5 + margin:
		return false
	if x < X0 + 6.0 or z < Z0 + 6.0 or x > X0 + SIZE - 6.0 or z > Z0 + SIZE - 6.0:
		return false
	return true


func in_water(x: float, z: float, margin := 0.0) -> bool:
	return waters.keep_out(x, z, margin)


## forest density 0..1 (also the ground paint: under trees needles and moss, elsewhere meadow)
func forest(x: float, z: float, h: float, ny: float) -> float:
	var q := st(x, z)
	var f := 1.0
	f *= 1.0 - smoothstep(treeline_at(x, z) - 10.0, treeline_at(x, z) + 2.0, h)
	f *= smoothstep(74.0, 100.0, maxf(absf(x), absf(z)))              # the clearing round the landing terrace
	var e := 99.0
	var w := ww(q.y)
	if w > 0.0:
		e = absf(river_d(q.x, q.y)) - w
	e = minf(e, -lake_in(q.x, q.y))
	f *= smoothstep(5.0, 15.0, e)                                       # open banks (alders stand there)
	if h < 18.0:
		f *= 1.0 - smoothstep(0.12, 0.38, _n3.get_noise_2d(x * 1.3 + 55.0, z * 1.3))   # floodplain meadows
	f *= smoothstep(0.62, 0.78, ny)                                     # nothing big on the rock bands
	var g := gully(x, z)
	if g < -7.0 and h > 30.0:
		f *= 0.15                                                       # avalanche chutes
	return clampf(f, 0.0, 1.0)


# ------------------------------------------------------------------ ground
func build_ground() -> void:
	hm.resize(N * N)
	mk.resize(N * N)
	var nv := PackedVector3Array()
	nv.resize(N * N)
	for j in N:
		for i in N:
			hm[j * N + i] = shape(X0 + i * STEP, Z0 + j * STEP)
	built = true
	for j in N:
		for i in N:
			var x := X0 + i * STEP
			var z := Z0 + j * STEP
			var k := j * N + i
			var hl := hm[j * N + maxi(i - 1, 0)]
			var hr := hm[j * N + mini(i + 1, N - 1)]
			var hu := hm[maxi(j - 1, 0) * N + i]
			var hd := hm[mini(j + 1, N - 1) * N + i]
			nv[k] = Vector3(hl - hr, 2.0 * STEP, hu - hd).normalized()
			mk[k] = _paint(x, z, hm[k], nv[k].y)
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = TERRAIN
	# the masks also go up as a texture: read bilinear per pixel, so painted edges curve instead of following the
	# 2 m triangles (Grigor 2026-12-14: the forest/meadow edge looked sawtoothed)
	var mimg := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for j in N:
		for i in N:
			mimg.set_pixel(i, j, mk[j * N + i])
	terrain_mat.set_shader_parameter("mask_tex", ImageTexture.create_from_image(mimg))
	terrain_mat.set_shader_parameter("mask_rect", Vector4(X0, Z0, STEP, float(N)))
	terrain_mat.set_shader_parameter("treeline", TREELINE)
	terrain_mat.set_shader_parameter("snowline", SNOWLINE)
	var tiles := (N - 1) / TILE
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	add_child(body)
	for tj in tiles:
		for ti in tiles:
			var pv := PackedVector3Array()
			var tn := PackedVector3Array()
			var cv := PackedColorArray()
			var idx := PackedInt32Array()
			var M := TILE + 1
			for j in M:
				for i in M:
					var gi := ti * TILE + i
					var gj := tj * TILE + j
					var k := gj * N + gi
					pv.append(Vector3(X0 + gi * STEP, hm[k], Z0 + gj * STEP))
					tn.append(nv[k])
					cv.append(mk[k])
			for j in TILE:
				for i in TILE:
					var a := j * M + i
					idx.append_array([a, a + 1, a + M, a + 1, a + M + 1, a + M])
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = pv
			arr[Mesh.ARRAY_NORMAL] = tn
			arr[Mesh.ARRAY_COLOR] = cv
			arr[Mesh.ARRAY_INDEX] = idx
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var mi := MeshInstance3D.new()
			mi.name = "Terrain_%d_%d" % [ti, tj]
			mi.mesh = mesh
			mi.material_override = terrain_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			var cs := CollisionShape3D.new()
			var shape3 := ConcavePolygonShape3D.new()
			shape3.set_faces(mesh.get_faces())
			cs.shape = shape3
			body.add_child(cs)
	# the water paints itself over the drawn ground: the lake's depth map is baked from the mesh heights
	add_child(lake)
	lake.bake(_lake_bed, _lake_shore)      # only the lake's own basin: the river channel in its patch stays the river's
	lake.build_water()
	for r in [creek, river]:
		add_child(r)
		r.build_water()


## paint masks: r wet ground, g gravel, b snow cover, a meadow (open ground; the rest is forest floor)
func _paint(x: float, z: float, h: float, ny: float) -> Color:
	var q := st(x, z)
	var e := 99.0
	var d := 0.0
	var w := ww(q.y)
	if w > 0.0:
		d = river_d(q.x, q.y)
		e = absf(d) - w
	var lo := -lake_in(q.x, q.y)
	var wet := 1.0 - smoothstep(0.2, 3.2, minf(e, lo))
	wet = maxf(wet, smoothstep(0.42, 0.6, _n2.get_noise_2d(x * 0.8 + 70.0, z * 0.8)) * (1.0 - smoothstep(10.0, 40.0, h)) * 0.8)  # seeps
	var grav := 0.0
	if w > 0.0 and e < 10.0:
		grav = (1.0 - smoothstep(4.0, 9.0, e)) if d < 0.0 else (1.0 - smoothstep(0.3, 1.4, e))
	grav = maxf(grav, 1.0 - smoothstep(51.5, 54.5, maxf(absf(x), absf(z))))     # the landing terrace
	if lo < 6.0 and lo > -1.0 and q.x < LAKE_S:
		grav = maxf(grav, 1.0 - smoothstep(2.0, 6.0, lo))                         # the beach on the near shore
	var sl := snowline_at(x, z)
	var snow := smoothstep(sl - 4.0, sl + 2.0, h + 5.0 * _n4.get_noise_2d(x * 0.6, z * 0.6)) * smoothstep(0.5, 0.66, ny)
	var meadow := 1.0 - forest(x, z, h, ny)
	return Color(wet, grav, snow, meadow)


# ------------------------------------------------------------------ everything standing on it
func build_props() -> void:
	foliage = Foliage.new()
	foliage.name = "Foliage"
	foliage.cover_rect = Rect2(X0, Z0, SIZE, SIZE)
	foliage.cover_material = terrain_mat
	add_child(foliage)
	ForestKit.register_all(foliage)
	tree_mat = ShaderMaterial.new()
	tree_mat.shader = TREE
	for nm in ForestKit.names:
		foliage.mesh_mats[nm] = tree_mat
	_landing()
	_landmarks()
	_trees()
	_understory()
	_rocks()
	_waterside()
	foliage.commit(main.hf)


func _put(key: String, x: float, z: float, scl: float, kind: String, dens := 0.0, block := false, sink := 0.0, yaw := -1.0) -> void:
	var v: Array = foliage.variants(key)
	if v.is_empty():
		return
	var nm: String = v[_rng.randi() % v.size()]
	var y := yaw if yaw >= 0.0 else _rng.randf() * TAU
	foliage.add(nm, Vector3(x, height_at(x, z) - sink, z), y, scl, kind, dens, block)


## a tree trunk, log or boulder you cannot walk through: shapes grouped in 64 m bodies
func _solid(base: Vector3, radius: float, height: float) -> void:
	var c := Vector2i(int(floor(base.x / 64.0)), int(floor(base.z / 64.0)))
	if not _bodies.has(c):
		var b := StaticBody3D.new()
		add_child(b)
		_bodies[c] = b
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height + 4.0
	cs.shape = sh
	cs.position = Vector3(base.x, height_at(base.x, base.z) + height * 0.5 - 1.0, base.z)
	_bodies[c].add_child(cs)


func _solid_box(c: Vector3, size: Vector3, yaw: float) -> void:
	var k := Vector2i(int(floor(c.x / 64.0)), int(floor(c.z / 64.0)))
	if not _bodies.has(k):
		var b := StaticBody3D.new()
		add_child(b)
		_bodies[k] = b
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = c
	cs.rotation.y = yaw
	_bodies[k].add_child(cs)


## the sink a trunk needs on a slope so its downhill side never floats
func _trunk_sink(x: float, z: float, r: float) -> float:
	var ny := normal_at(x, z).y
	return r * sqrt(maxf(1.0 - ny * ny, 0.0)) / maxf(ny, 0.3) + 0.08


func _tree(key: String, x: float, z: float, scl: float, block := true) -> void:
	var r := 0.4 * scl if key != "fr:fir:young" else 0.15
	if key == "fr:fir:old":
		r = 0.6 * scl
	_put(key, x, z, scl, "rock", 0.85 if key == "fr:fir:young" or key == "fr:krumm" else 0.0, block, _trunk_sink(x, z, r))
	if key != "fr:krumm":
		_solid(Vector3(x, 0, z), r, 3.0)
	trees_placed += 1
	tree_log.append([key, Vector3(x, height_at(x, z), z), scl])


## firs by height and openness; alders by the water; krummholz at the treeline; snags here and there
func _trees() -> void:
	var cell := 7.0
	var x := X0 + 4.0
	while x < X0 + SIZE - 4.0:
		var z := Z0 + 4.0
		while z < Z0 + SIZE - 4.0:
			var px := x + _rng.randf_range(-2.8, 2.8)
			var pz := z + _rng.randf_range(-2.8, 2.8)
			var roll := _rng.randf()
			var pick := _rng.randf()
			var scl := _rng.randf_range(0.82, 1.18)
			z += cell
			if not free_spot(px, pz, 2.0) or in_water(px, pz, 2.5):
				continue
			var h := height_at(px, pz)
			var ny := normal_at(px, pz).y
			var f := forest(px, pz, h, ny)
			var tl := treeline_at(px, pz)
			if h > tl - 10.0 and h < tl + 14.0 and ny > 0.66:
				# the treeline: firs thin out and shrink into wind-flattened krummholz
				if roll < 0.45 * (1.0 - smoothstep(tl + 4.0, tl + 14.0, h)):
					if h > tl - 2.0 or pick < 0.5:
						_tree("fr:krumm", px, pz, scl)
					else:
						_tree("fr:fir:young", px, pz, scl * 0.9)
				continue
			if roll > f * 0.92:
				# open ground: the odd young fir out in the meadow, alders along the water
				if _near_water(px, pz) and roll < 0.75 and pick < 0.35 and not _hides_water(px, pz, 11.0):
					_tree("fr:alder", px, pz, scl)
				elif f > 0.05 and pick < 0.08:
					_tree("fr:fir:young", px, pz, scl)
				continue
			var key := "fr:fir:young"                           # the forest edge and the gaps fill with young firs
			if f >= 0.55 and pick >= 0.22:
				key = "fr:fir:grown" if pick < 0.8 else ("fr:fir:old" if pick < 0.94 else "fr:snag")
			# camera side of a river or lake: a tree whose crown would cover the water (and a wading captain) steps
			# down to a shorter one; the reach is about the tree's height (45 degree view)
			if key == "fr:fir:old" and _hides_water(px, pz, 48.0):
				key = "fr:fir:grown"
			if (key == "fr:fir:grown" or key == "fr:snag") and _hides_water(px, pz, 30.0):
				key = "fr:fir:young"
			if key == "fr:fir:young" and _hides_water(px, pz, 7.0) and pick < 0.5:
				continue
			_tree(key, px, pz, scl)
		x += cell


## the lake's shore distance, except across the river and creek mouths (no shore line drawn over flowing water)
func _lake_shore(x: float, z: float) -> float:
	if river.inward(x, z) > -1.0 or creek.inward(x, z) > -1.0:
		return minf(lake.shore_out(x, z), -3.0)
	return lake.shore_out(x, z)


func _lake_bed(x: float, z: float) -> float:
	if lake.inward(x, z) > -0.5:
		return mesh_h(x, z)
	# the river and creek mouths up to where their own ribbons take over
	var t := st(x, z).y
	if (t < OUTLET_T + 3.6 and river.inward(x, z) > -0.5) or (t > INLET_T + 2.6 and creek.inward(x, z) > -0.5):
		return mesh_h(x, z)
	return 99.0


## true when water lies within reach m up-screen of (x, z): a tall tree here would hide the water and anyone in it
func _hides_water(x: float, z: float, reach := 26.0) -> bool:
	var d := 3.0
	while d <= reach:
		var p: Vector2 = Vector2(x, z) + UP * d
		d += 4.0
		if in_water(p.x, p.y, 0.0):
			return true
	return false


func _near_water(x: float, z: float) -> bool:
	var q := st(x, z)
	var w := ww(q.y)
	var e := absf(river_d(q.x, q.y)) - w if w > 0.0 else 99.0
	return minf(e, -lake_in(q.x, q.y)) < 16.0


## under the trees: ferns and berry shrubs (cover), fallen logs, stumps; meadow grass in the open; alpine grass above
func _understory() -> void:
	for i in 5200:
		var x := _rng.randf_range(X0 + 6.0, X0 + SIZE - 6.0)
		var z := _rng.randf_range(Z0 + 6.0, Z0 + SIZE - 6.0)
		var r := _rng.randf()
		if not free_spot(x, z) or in_water(x, z, 0.6):
			continue
		var h := height_at(x, z)
		var ny := normal_at(x, z).y
		if ny < 0.62:
			continue
		var m := mask_at(x, z)
		if m.b > 0.4:
			continue                                               # under the snow
		var f := forest(x, z, h, ny)
		var tl := treeline_at(x, z)
		if h > tl - 4.0:
			if r < 0.55:
				_put("fr:grass:alpine", x, z, _rng.randf_range(0.6, 1.0), "grass", 0.35)
			continue
		if f > 0.4:
			if r < 0.2:
				_put("fr:shrub:fern", x, z, _rng.randf_range(0.8, 1.25), "bush", 0.55)
			elif r < 0.34:
				_put("fr:shrub:berry", x, z, _rng.randf_range(0.75, 1.15), "bush", 0.8)
			elif r < 0.38 and ny > 0.8:
				var yaw := _rng.randf() * TAU
				_put("fr:log", x, z, _rng.randf_range(0.85, 1.15), "rock", 0.0, true, 0.12, yaw)
				var ln: float = 10.5 * 0.5
				_solid_box(Vector3(x, height_at(x, z) + 0.4, z), Vector3(ln * 1.9, 0.9, 0.8), -yaw)
			elif r < 0.42:
				_tree("fr:stump", x, z, _rng.randf_range(0.8, 1.2), false)
			elif r < 0.62:
				_put("fr:clutter:branch", x, z, _rng.randf_range(0.8, 1.3), "clutter", 0.0, false, 0.01)
		elif m.a > 0.6:
			if r < 0.6:
				_put("fr:grass:meadow", x, z, _rng.randf_range(0.65, 1.15), "grass", 0.4)
			elif r < 0.66 and m.r < 0.4:
				_put("fr:shrub:berry", x, z, _rng.randf_range(0.7, 1.0), "bush", 0.8)


## granite: boulders scattered over the slopes, more under the rock bands, scree fans, stones in the riffles
func _rocks() -> void:
	for i in 700:
		var x := _rng.randf_range(X0 + 6.0, X0 + SIZE - 6.0)
		var z := _rng.randf_range(Z0 + 6.0, Z0 + SIZE - 6.0)
		if not free_spot(x, z, 1.0) or in_water(x, z, 1.0):
			continue
		var h := height_at(x, z)
		var ny := normal_at(x, z).y
		var steep := 1.0 - smoothstep(0.7, 0.86, ny)
		if _rng.randf() > 0.1 + 0.6 * steep + 0.3 * smoothstep(40.0, 140.0, h):
			continue
		var r := _rng.randf()
		if r < 0.45:
			_put("fr:rock:boulderS", x, z, _rng.randf_range(0.7, 1.3), "rock", 0.0, false, 0.15)
		elif r < 0.7:
			_put("fr:rock:boulderM", x, z, _rng.randf_range(0.8, 1.25), "rock", 0.0, true, 0.35)
			_solid(Vector3(x, 0, z), 0.95, 1.4)
		elif r < 0.82:
			_put("fr:rock:slab", x, z, _rng.randf_range(0.8, 1.3), "rock", 0.0, false, 0.2)
		elif r < 0.94:
			_put("fr:rock:scree", x, z, _rng.randf_range(0.9, 1.4), "rock", 0.0, false, 0.12)
		else:
			_put("fr:rock:boulderL", x, z, _rng.randf_range(0.8, 1.2), "rock", 0.0, true, 0.6)
			_solid(Vector3(x, 0, z), 2.0, 2.6)
	# stones standing in the riffles (wet tops showing), never in the pools
	var t := OUTLET_T + 10.0
	while t < 400.0:
		t += _rng.randf_range(4.0, 11.0)
		if wd(t) > 0.7:
			continue
		var w := ww(t)
		var p := xz(sr(t) + _rng.randf_range(-w * 0.8, w * 0.8), t)
		_put("fr:rock:boulderS" if _rng.randf() < 0.7 else "fr:rock:boulderM", p.x, p.y, _rng.randf_range(0.6, 1.0), "rock", 0.0, false, 0.25)


## rushes along the banks, cattails in the lake's far shallows (the near shore stays an open beach)
func _waterside() -> void:
	for i in 900:
		var t := _rng.randf_range(-390.0, 400.0)
		var w := ww(t)
		var side := -1.0 if _rng.randf() < 0.35 else 1.0
		var s := sr(t) + side * (w + _rng.randf_range(-0.6, 2.5))
		if w <= 0.0:
			continue
		var p := xz(s, t)
		if not free_spot(p.x, p.y):
			continue
		var d := maxf(water_level(p.x, p.y) - height_at(p.x, p.y), 0.0)
		if d > 0.25:
			continue
		_put("fr:rush", p.x, p.y, _rng.randf_range(0.8, 1.2), "grass", 0.45)
	for i in 700:
		var a := _rng.randf() * TAU
		var k := _rng.randf_range(0.82, 1.06)
		var s := LAKE_S + sin(a) * LAKE_B * k
		var t := LAKE_T + cos(a) * LAKE_A * k
		if s < LAKE_S + 4.0 and cos(a) > -0.7:
			continue                                     # near shore: the beach stays open
		var p := xz(s, t)
		var d := LAKE_L - height_at(p.x, p.y)
		if d > 0.45 or d < -0.5:
			continue
		_put("plant:cattail:live" if _rng.randf() < 0.85 else "plant:cattail:dry", p.x, p.y, _rng.randf_range(0.85, 1.2), "bush", 0.75)


## hand-made (Wren): the Old Sentinel by the ford, the Erratic in the meadow, the log jam on the first bend,
## the burn scar of snags on the right-hand slope
func _landmarks() -> void:
	var sent := xz(sr(40.0) + ww(40.0) + 9.0, 40.0)
	foliage.add(foliage.variants("fr:fir:old")[0], Vector3(sent.x, height_at(sent.x, sent.y) - 0.5, sent.y), 0.4, 1.4, "rock", 0.0, true, true)
	_solid(Vector3(sent.x, 0, sent.y), 0.85, 3.0)
	var er := xz(30.0, -100.0)
	foliage.add(foliage.variants("fr:rock:outcrop")[0], Vector3(er.x, height_at(er.x, er.y) - 1.2, er.y), 1.1, 0.75, "rock", 0.0, true, true)
	_solid(Vector3(er.x, 0, er.y), 6.8, 9.0)
	for i in 5:
		var t := -40.0 + i * 3.2
		var p := xz(sr(t) + ww(t) + 0.5 + _rng.randf_range(-1.0, 1.0), t)
		var yaw := deg_to_rad(-45.0 + _rng.randf_range(-35.0, 35.0))
		foliage.add(foliage.variants("fr:log")[i % 2], Vector3(p.x, height_at(p.x, p.y) - 0.2, p.y), yaw, _rng.randf_range(0.9, 1.15), "rock", 0.0, true, true)
		_solid_box(Vector3(p.x, height_at(p.x, p.y) + 0.4, p.y), Vector3(10.0, 0.9, 0.8), -yaw)
	for i in 14:
		var p := xz(_rng.randf_range(170.0, 230.0), _rng.randf_range(150.0, 230.0))
		if free_spot(p.x, p.y, 2.0) and normal_at(p.x, p.y).y > 0.7:
			_tree("fr:snag", p.x, p.y, _rng.randf_range(0.8, 1.2))


# ------------------------------------------------------------------ built things (greybox, real sizes)
## the landing terrace: the same pad layout as Halden (so the pad crew's walks and the 66 m ring still fit),
## wooden marker posts instead of steel lamps, a ranger hut (one 3 m storey, 2.2 m door, steep roof for the snow)
func _landing() -> void:
	var post: Material = main.toon(Color("6b5a48"))
	var dark: Material = main.toon(Color("3b3f44"))
	var amber: Material = main.toon(Color("e0a43a"))
	var glow: Material = main.toon(Color("fff1c8"), 1.0)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var p := Vector3(cos(a), 0, sin(a)) * 37.5
		main._cyl(p, 0.16, 6.0, post)
		main._box(p + Vector3(0, 6.0, 0), Vector3(0.7, 0.22, 0.4), dark)
		main._box(p + Vector3(0, 5.88, 0), Vector3(0.5, 0.05, 0.26), glow)
		StillLights.mark_at(main, p + Vector3(0, 5.75, 0), "lamp")        # lights the clearing at night (speed round 1)
		main._box(p, Vector3(0.6, 0.3, 0.6), dark, true)
	for i in 28:
		var t := float(i) / 28.0 * 4.0
		var side := int(t)
		var f := fmod(t, 1.0) * 105.0 - 52.5
		var q: Vector3 = [Vector3(f, 0, -51.5), Vector3(51.5, 0, f), Vector3(-f, 0, 51.5), Vector3(-51.5, 0, -f)][side]
		main._box(q, Vector3(0.3, 0.7, 0.3), amber, true)
	# ranger hut at the pad office spot (the pad crew walks to it)
	var o := Vector3(44, 0, -40)
	var wall: Material = main.toon(Color("8a6f55"))
	var roof: Material = main.toon(Color("4a4d52"))
	main._box(o, Vector3(8, 3.0, 5), wall, true)
	for sgn in [-1.0, 1.0]:
		var r: MeshInstance3D = main._box(o + Vector3(0, 3.0, sgn * 1.45), Vector3(8.6, 0.18, 3.3), roof)
		r.rotation.x = sgn * deg_to_rad(38.0)
		r.position.y = 3.0 + 0.9
	main._box(o + Vector3(-1.5, 0, 2.51), Vector3(1.1, 2.2, 0.05), dark)
	main._box(o + Vector3(1.6, 1.1, 2.51), Vector3(2.0, 1.0, 0.05), main.toon(Color("7d9fae")))
	main._box(o + Vector3(-1.5, 2.25, 2.55), Vector3(1.3, 0.1, 0.1), main.toon(Color("d9642c")))
	main._box(o + Vector3(3.2, 0, -3.0), Vector3(0.5, 6.5, 0.5), dark)                  # stove pipe
	# firewood stack by the hut, crates at the ramp end (same spots as Halden: the crew walks round them)
	var wood: Material = main.toon(Color("7a5a3e"))
	main._box(o + Vector3(-5.6, 0, 0), Vector3(1.2, 1.5, 4.0), wood, true)
	var crate: Material = main.toon(Color("6f7a66"))
	var crate2: Material = main.toon(Color("5d6658"))
	var spots := [Vector3(-40, 0, -18), Vector3(-38.6, 0, -18), Vector3(-37.2, 0, -18), Vector3(-40, 0, -16.6), Vector3(-38.6, 0, -16.6)]
	for i in spots.size():
		main._box(spots[i], Vector3(1.25, 1.25, 1.25), crate if i % 2 == 0 else crate2, true)
	main._box(Vector3(-40, 1.25, -18), Vector3(1.25, 1.25, 1.25), crate2, true)


# ------------------------------------------------------------------ look-up spots (TEST buttons, tests, stills)
## named spots: where the captain stands and which way he faces (world x, z, facing angle from +x)
func spot(name: String) -> Dictionary:
	match name:
		"ford":
			var p := xz(sr(30.0) - ww(30.0) - 3.0, 30.0)
			return {"p": p, "face": UP}
		"pool":
			var p := xz(sr(-75.0) - ww(-75.0) - 1.5, -75.0)
			return {"p": p, "face": UP}
		"lake":
			var p := xz(LAKE_S - LAKE_B - 4.0, LAKE_T + 6.0)
			return {"p": p, "face": UP}
		"outlet":
			var p := xz(sr(-150.0) - ww(-150.0) - 2.0, -150.0)
			return {"p": p, "face": UP}
		"forest":
			return {"p": xz(160.0, -20.0), "face": UP}
		"treeline":
			return _find_band(TREELINE - 4.0)
		"snow":
			return _find_band(SNOWLINE + 6.0)
		"steep":
			return _find_slope(27.0, 31.0)     # captain round 9: climb, slips near the limit of the grip
		"cliff":
			return _find_slope(36.0, 41.0)     # past the grip: falls and slides (more so when wet)
	return {"p": Vector2(40, -30), "face": UP}


## the first spot up-screen of the ford whose slope is between lo and hi degrees (dry ground, not snow), with gentler
## ground within ~25 m below; he faces up the slope
func _find_slope(lo: float, hi: float) -> Dictionary:
	for t in [10.0, -20.0, 40.0, -50.0, 70.0, -80.0, 100.0, -110.0]:
		var s := 100.0
		while s < 600.0:
			var p := xz(s, t)
			if p.x > X0 + SIZE - 8.0 or p.y < Z0 + 8.0 or p.x < X0 + 8.0 or p.y > Z0 + SIZE - 8.0:
				break
			var a := slope_at(p.x, p.y)
			if a >= lo and a <= hi and mask_at(p.x, p.y).b < 0.3 and waters.surface(p.x, p.y, height_at(p.x, p.y)) == &"":
				var n := normal_at(p.x, p.y)
				var dn := Vector2(n.x, n.z).normalized()
				for k in range(4, 26, 2):
					var q := p + dn * float(k)
					if slope_at(q.x, q.y) < 16.0:
						return {"p": p, "face": -dn}
			s += 2.0
	return _find_band(TREELINE - 4.0)


## the first walkable spot straight up-screen of the ford where the ground reaches height h
func _find_band(h: float) -> Dictionary:
	for t in [10.0, -20.0, 40.0, -50.0, 70.0, -80.0, 100.0]:
		var s := 120.0
		while s < 600.0:
			var p := xz(s, t)
			if p.x > X0 + SIZE - 8.0 or p.y < Z0 + 8.0:
				break
			if height_at(p.x, p.y) >= h:
				if normal_at(p.x, p.y).y > 0.78:
					return {"p": p, "face": UP}
				break
			s += 2.0
	return {"p": xz(300.0, 0.0), "face": UP}

