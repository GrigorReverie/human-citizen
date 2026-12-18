class_name PlanetWindow
extends HaldenFlats
## A 640 m window of the generated 1,000 km map (planet round 2). Local (0, 0) is the landing spot (the map point
## `anchor`), flat paved apron and pad like Halden, so the Brask, crew and captain plug in unchanged. Beyond the
## apron the ground is the map's own height, dressed by the map's biome from the existing kit: the Halden desert
## set (desert, scrub, canyon, salt pan, cold desert, recoloured by terrain palette) and the Tarrow Vale fir
## stand-ins for forest and snow. No pond or wash: lakes are a flat stand-in plane (greybox) until the water
## library bodies are fitted to map lakes.
##   var w := PlanetWindow.new(); w.setup(map, anchor); w.main = main; add_child(w); w.build_ground(); w.build_props()
## Map metres = anchor + local metres. Same seed and anchor give the same place every time.

const TREE := preload("res://shaders/forest_tree.gdshader")
const WINDOW_APRON := 56.0

var map: PlanetMap
var anchor := Vector2.ZERO
var h0 := 160.0
var dom: StringName = &"desert"
var terrain_mat: ShaderMaterial
var tree_mat: ShaderMaterial
var top := 40.0                       # highest ground in the window (the height buffer needs it)
var water_y := -1.0e9                 # local y of the lake surface (map height 0)
var has_water := false


func _init() -> void:
	pond = null                       # no Halden pond here
	waters = Waters.new()


func setup(m: PlanetMap, a: Vector2) -> void:
	map = m
	anchor = a
	h0 = map.height(a.x, a.y)
	dom = map.biome(a.x, a.y, h0)
	water_y = -h0
	_rng.seed = int(absf(a.x) * 13.0 + absf(a.y) * 7.0) + 11


# ------------------------------------------------------------------ land shape (map height, flat apron)
func _base_height(x: float, z: float) -> float:
	if map == null:
		return 0.0
	return rel_height(x, z, map.height(anchor.x + x, anchor.y + z))


## local ground height from the map's own height `mh` at that spot (the streamed chunks sample the map once per vertex)
func rel_height(x: float, z: float, mh: float) -> float:
	var da := maxf(absf(x), absf(z))
	var k := smoothstep(WINDOW_APRON, 105.0, da)
	# lake beds are shallow in the window (at most 6 m), so a shore can be walked and read at this scale
	var wh := mh if mh >= 0.0 else -6.0 * (1.0 - exp(mh / 150.0))
	if mh > 40.0 and k > 0.0:
		wh += crater_h(anchor.x + x, anchor.y + z)
	return (wh - h0) * k


## METEOR CRATERS (terrain library, real dips): a 120 m grid, a quarter of the cells hold one crater, only on cold high desert and
## lava country, never within 400 m of a town or outpost. Bowl 18 to 48 m wide, depth about 15 percent of the radius, a low rim.
## Same absolute map position -> same crater whichever way you came, so heights, collision, plants and the stills agree.
const CRATER_CELL := 120.0
var _crater_cache: Dictionary = {}
var _crater_lava: FastNoiseLite


func _crater_in_cell(cx: int, cz: int) -> Array:
	var key := Vector2i(cx, cz)
	if _crater_cache.has(key):
		return _crater_cache[key]
	var res: Array = []
	var h1 := PlanetMap._hash(cx, cz, 301)
	if h1 < 0.26:
		var ax := (cx + 0.2 + 0.6 * PlanetMap._hash(cx, cz, 302)) * CRATER_CELL
		var az := (cz + 0.2 + 0.6 * PlanetMap._hash(cx, cz, 303)) * CRATER_CELL
		var b := map.biome(ax, az)
		if _crater_lava == null:
			_crater_lava = PlanetMap._mk(map.seed_value + 21, 90000.0, 2)
		var lava := map._n01(_crater_lava, ax, az) > 0.78 and map.height(ax, az) > 320.0 and b != &"forest" and b != &"snow" and b != &"lake"
		if b == &"cold_desert" or lava:
			var ok := true
			for pl in map.places():
				if (pl["pos"] as Vector2).distance_to(Vector2(ax, az)) < 400.0:
					ok = false
					break
			if ok:
				for pl in map.minor_in(Rect2(ax - 400.0, az - 400.0, 800.0, 800.0)):
					ok = false
					break
			if ok:
				var R := 9.0 + 15.0 * PlanetMap._hash(cx, cz, 304)
				res = [Vector3(ax, az, R)]
	_crater_cache[key] = res
	return res


func crater_h(ax: float, az: float) -> float:
	return crater_hk(ax, az).x


## (height change m, shade -1..1): shade is -1 on a bowl floor (darker, in shadow) and up to +1 on the sunlit rim, for the ground colour
func crater_hk(ax: float, az: float) -> Vector2:
	var cx := floori(ax / CRATER_CELL)
	var cz := floori(az / CRATER_CELL)
	var out := Vector2.ZERO
	for j in range(cz - 1, cz + 2):
		for i in range(cx - 1, cx + 2):
			var cs: Array = _crater_in_cell(i, j)
			if cs.is_empty():
				continue
			var c: Vector3 = cs[0]
			var dv := Vector2(ax - c.x, az - c.y)
			var r := dv.length() / c.z
			if r > 1.6:
				continue
			var d := c.z * 0.15
			var bowl := 1.0 - smoothstep(0.0, 1.0, r)
			var rim := exp(-pow((r - 1.05) / 0.2, 2.0))
			out.x += -d * bowl + d * 0.4 * rim
			var sun := 0.5 + 0.5 * (dv / maxf(dv.length(), 0.001)).dot(Vector2(-0.6, 0.8))
			out.y += -bowl * (0.9 - 0.4 * sun) + rim * (0.35 + 0.65 * sun)
	out.y = clampf(out.y, -1.0, 1.0)
	return out


func height_at(x: float, z: float) -> float:
	return _base_height(x, z)


func wash_dist(_x: float, _z: float) -> float:
	return 1000.0


func _yard_dist(_x: float, _z: float) -> float:
	return 1.0e9


func _road(_x: float, _z: float) -> float:
	return 0.0


func is_water(x: float, z: float) -> bool:
	return height_at(x, z) < water_y + 0.05


func moisture(x: float, z: float) -> float:
	var r := map.rain(anchor.x + x, anchor.y + z)
	return clampf(r * 1.5 + _n3.get_noise_2d(x + 500.0, z) * 0.3 - 0.15, 0.0, 1.0)


## snow lying at p (m): knee-deep where the snow thins, up to the waist (1.0 m, the library's maximum) in the drifts
func snow_depth(p: Vector3) -> float:
	var n := _n3.get_noise_2d(p.x * 0.35 + 90.0, p.z * 0.35) * 0.5 + 0.5
	return clampf(0.4 + 0.65 * smoothstep(0.3, 0.75, n), 0.4, 1.0)


func slope_here(x: float, z: float) -> float:
	var e := 2.5
	var dx := height_at(x + e, z) - height_at(x - e, z)
	var dz := height_at(x, z + e) - height_at(x, z - e)
	return sqrt(dx * dx + dz * dz) / (2.0 * e)


func biome_at(x: float, z: float) -> StringName:
	return map.biome(anchor.x + x, anchor.y + z)


func free_spot(x: float, z: float, margin := 0.0) -> bool:
	if maxf(absf(x), absf(z)) < 55.5 + margin:
		return false
	if maxf(absf(x), absf(z)) > SIZE * 0.5 - 12.0:
		return false
	if is_water(x, z) or height_at(x, z) < water_y + 0.6 + margin * 0.1:
		return false
	return slope_here(x, z) < 0.9


func surface_at(p: Vector3) -> StringName:
	if anchor.length() < 50.0 and maxf(absf(p.x), absf(p.z)) < 52.5:
		return &"hard"
	var b := biome_at(p.x, p.z)
	match b:
		&"salt_pan": return &"salt"
		&"snow": return &"snow"
		&"forest": return &"mud" if moisture(p.x, p.z) > 0.7 else &"dust"
		&"canyon", &"cold_desert": return &"hard" if slope_here(p.x, p.z) > 0.45 else &"dust"
		&"lake": return &"mud"
	return &"dust"


## the biome's own ground colour at p (dust colour); alpha 0 on the paved apron and on bare rock
func ground_colour(p: Vector3) -> Color:
	if surface_at(p) == &"hard":
		return Color(0, 0, 0, 0)
	var b := biome_at(p.x, p.z)
	var pal: Array = PALETTES[b] if PALETTES.has(b) else PALETTES[&"desert"]
	return pal[0]


## ground paint masks (vertex colour): r unused (no wash), g gravel (steep ground, rock biomes), b crust, a unused
func _paint(x: float, z: float) -> Color:
	return paint_for(biome_at(x, z), slope_here(x, z), x, z)


## the same masks from a known biome and slope (the streamed chunks know both from their height grid)
func paint_for(b: StringName, sl: float, x: float, z: float) -> Color:
	var grav := clampf(sl * 2.2, 0.0, 1.0)
	if b == &"canyon" or b == &"cold_desert":
		grav = maxf(grav, 0.35 + 0.4 * smoothstep(0.2, 0.5, _n3.get_noise_2d(x * 2.0, z * 2.0)))
	var crust := 0.0
	if b == &"salt_pan":
		crust = 0.9
	else:
		crust = smoothstep(0.2, 0.45, _n3.get_noise_2d(x - 900.0, z + 120.0)) * 0.7
	return Color(0.0, grav, crust, 0.0)


## ground colours per biome: sand, crust, gravel, soil, bleach, bed (the terrain shader's uniforms)
const PALETTES := {
		&"desert": [Color("d3a56b"), Color("c99a66"), Color("a58466"), Color("9a5f3e"), Color("e0c9a2"), Color("b77650")],
		&"scrub": [Color("b8a468"), Color("a89a60"), Color("8d7f58"), Color("7d5f3a"), Color("d2c48e"), Color("9c7a4c")],
		&"canyon": [Color("b86a46"), Color("a85c3c"), Color("8d5240"), Color("7a3b2a"), Color("d19a78"), Color("9a5238")],
		&"salt_pan": [Color("dcd6c8"), Color("e6e1d4"), Color("bdb7a8"), Color("a79d8c"), Color("f0ece2"), Color("c9c2b2")],
		&"cold_desert": [Color("9c978a"), Color("a8a496"), Color("86826f"), Color("6e6a5a"), Color("c4c0b2"), Color("7d7966")],
		&"forest": [Color("6f7456"), Color("7d8260"), Color("5f6149"), Color("4f4a38"), Color("8e9268"), Color("5d5a42")],
		&"snow": [Color("e8ecef"), Color("dde3e8"), Color("b9c0c6"), Color("a4aab0"), Color("f4f6f8"), Color("c9cfd4")],
		&"lake": [Color("b8a889"), Color("a89878"), Color("8d7f66"), Color("7a6a50"), Color("d0c4a8"), Color("8f7e60")],
	}

# ------------------------------------------------------------------ build
func build_ground() -> void:
	top = 40.0
	for j in 33:
		for i in 33:
			top = maxf(top, height_at(-SIZE * 0.5 + i * SIZE / 32.0, -SIZE * 0.5 + j * SIZE / 32.0))
	super.build_ground()
	terrain_mat = get_node("Terrain").material_override
	_palette()
	if anchor.length() >= 50.0:
		terrain_mat.set_shader_parameter("apron_half", -1.0)      # no paving or landing ring away from Halden
	_water_plane()


func _palette() -> void:
	var c := PALETTES
	var pal: Array = c.get(dom, c[&"desert"])
	for i in 6:
		terrain_mat.set_shader_parameter(["c_sand", "c_crust", "c_gravel", "c_soil", "c_bleach", "c_bed"][i], pal[i])


## greybox lake: one flat translucent plane at the map's water line, only where the window has water
func _water_plane() -> void:
	var lo := 1.0e9
	for j in 17:
		for i in 17:
			lo = minf(lo, height_at(-SIZE * 0.5 + i * SIZE / 16.0, -SIZE * 0.5 + j * SIZE / 16.0))
	has_water = lo < water_y - 0.2
	if not has_water:
		return
	var mi := MeshInstance3D.new()
	mi.name = "LakeStandIn"
	var pm := PlaneMesh.new()
	pm.size = Vector2(SIZE, SIZE)
	mi.mesh = pm
	mi.position = Vector3(0, water_y, 0)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.25, 0.45, 0.5, 0.72)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.4
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func build_props() -> void:
	foliage = Foliage.new()
	foliage.name = "Foliage"
	foliage.cover_rect = Rect2(-SIZE * 0.5, -SIZE * 0.5, SIZE, SIZE)
	foliage.cover_material = terrain_mat
	add_child(foliage)
	var wooded := dom == &"forest" or dom == &"snow"
	if wooded or map.rain(anchor.x, anchor.y) > 0.4:
		ForestKit.register_all(foliage)
		tree_mat = ShaderMaterial.new()
		tree_mat.shader = TREE
		for nm in ForestKit.names:
			foliage.mesh_mats[nm] = tree_mat
	if anchor.length() < 50.0:          # the Halden pad stays at Halden: remote landings are bare ground
		_pad_furniture()
	_scatter()
	foliage.commit(main.hf)


func _scatter() -> void:
	var has_fir := foliage.variants("fr:fir:grown").size() > 0
	# plants: clumps by moisture, loose grass and bushes between them (the Halden rules, moisture from the map)
	var placed := 0
	var tries := 0
	while placed < 150 and tries < 3000:
		tries += 1
		var x := _rng.randf_range(-300.0, 300.0)
		var z := _rng.randf_range(-300.0, 300.0)
		if not free_spot(x, z, 2.0):
			continue
		var b := biome_at(x, z)
		if b == &"salt_pan" or b == &"snow":
			continue
		var m := moisture(x, z)
		if _rng.randf() > 0.2 + 0.8 * m:
			continue
		_clump(x, z, 2 + int(_rng.randf() * (2.0 + 5.0 * m)), 2.0 + 2.5 * _rng.randf())
		placed += 1
	for i in 1200:
		var x := _rng.randf_range(-300.0, 300.0)
		var z := _rng.randf_range(-300.0, 300.0)
		if free_spot(x, z) and biome_at(x, z) != &"salt_pan":
			var m := moisture(x, z)
			if _rng.randf() < 0.25 + 0.7 * m:
				_grass(x, z, m)
	for i in 200:
		var x := _rng.randf_range(-300.0, 300.0)
		var z := _rng.randf_range(-300.0, 300.0)
		if free_spot(x, z, 1.0) and biome_at(x, z) != &"salt_pan":
			_bush(x, z, moisture(x, z))
	# firs where the map says forest (stand-ins, round 2 of the forest kit swaps in painted ones)
	if has_fir:
		for i in 900:
			var x := _rng.randf_range(-300.0, 300.0)
			var z := _rng.randf_range(-300.0, 300.0)
			var b := biome_at(x, z)
			if not (b == &"forest" or (b == &"snow" and _rng.randf() < 0.15)):
				continue
			if not free_spot(x, z, 4.0) or slope_here(x, z) > 0.6:
				continue
			var key := "fr:fir:grown" if _rng.randf() < 0.55 else ("fr:fir:young" if _rng.randf() < 0.6 else "fr:fir:old")
			var v: Array = foliage.variants(key)
			if v.is_empty():
				continue
			var sc := _rng.randf_range(0.85, 1.25)
			foliage.add(v[_rng.randi() % v.size()], Vector3(x, height_at(x, z) - 0.1, z), _rng.randf() * TAU, sc, "tree")
			_solid_cyl(Vector3(x, 0, z), 0.35 * sc, 3.0)
	# rocks: more on steep ground, canyons and cold desert
	for i in 520:
		var x := _rng.randf_range(-300.0, 300.0)
		var z := _rng.randf_range(-300.0, 300.0)
		if not free_spot(x, z, 1.0):
			continue
		var b := biome_at(x, z)
		var w := clampf(slope_here(x, z) * 1.6, 0.0, 1.0)
		if b == &"canyon" or b == &"cold_desert":
			w = maxf(w, 0.45)
		if _rng.randf() > 0.06 + 0.9 * w:
			continue
		var r := _rng.randf()
		if r < 0.5:
			_put("rock:boulderS", x, z, _rng.randf_range(0.7, 1.3), "rock", 0.0, false, 0.12)
		elif r < 0.72:
			_put("rock:boulderM", x, z, _rng.randf_range(0.8, 1.2), "rock", 0.0, true, 0.25)
			_solid_cyl(Vector3(x, 0, z), 0.95, 1.4)
		elif r < 0.84:
			_put("rock:slab", x, z, _rng.randf_range(0.8, 1.3), "rock", 0.0, false, 0.1)
		elif r < 0.94:
			_put("rock:scree", x, z, _rng.randf_range(0.8, 1.2), "rock", 0.0, false, 0.08)
		else:
			_put("rock:boulderL", x, z, _rng.randf_range(0.8, 1.15), "rock", 0.0, true, 0.45)
			_solid_cyl(Vector3(x, 0, z), 2.0, 2.6)
	# ground clutter
	for i in 500:
		var cx := _rng.randf_range(-300.0, 300.0)
		var cz := _rng.randf_range(-300.0, 300.0)
		if free_spot(cx, cz):
			var k: String = ["clutter:twigs", "clutter:branch", "clutter:pebbles", "clutter:flatstones", "clutter:pebbles"][_rng.randi() % 5]
			_put(k, cx, cz, _rng.randf_range(0.7, 1.3), "clutter", 0.0, false, 0.01)
