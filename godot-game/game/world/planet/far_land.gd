class_name FarLand
extends Node3D
## The planet's land beyond the streamed 3D patch (Grigor 12-15: "preset a lot, only the visuals live"): four nested
## rings of a 64 x 64 grid (48 / 192 / 768 / 3072 m cells, out to ~98 km) that follow the ship, snapped to their own
## cells so nothing swims. Heights + colours come from the baked planet maps; the work is all in the vertex shader.
## The streamed ground (PlanetStream) covers the middle; the first ring leaves a hole for it.

const SHADER := preload("res://shaders/far_land.gdshader")
const H_TEX := preload("res://world/planet/baked/planet_h.png")
const C_TEX := preload("res://world/planet/baked/planet_c.png")
const N := 64
const CELLS := [48.0, 192.0, 768.0, 3072.0]

## LIVE DETAIL TILES (Grigor 12-16: "does the far land need the same detail as the start?"): the baked map is the planet recipe
## (PlanetMap.height / biome) sampled every 490 m, so it loses the hills and ground colours the streamed ground has. The first
## three rings therefore read a small tile (65 x 65 samples at the ring's own cell size) calculated from the SAME recipe around the
## ship, a few rows a frame; outside a tile, or high up, they fall back to the baked map. A new planet only needs a new PlanetMap.
const TILE_RINGS := 3
const TILE_ALT := [6000.0, 20000.0, 80000.0]      # no tile above this height (the baked map is enough up there)
const TILE_REBUILD := 0.2                          # rebuild when the ship is this far (of the ring width) from the tile centre
const TILE_BUDGET_US := 3500                       # per frame, all tiles together
const TN := 65

var main: Node3D
var place
var mats: Array[ShaderMaterial] = []
var enabled := false
var use_tiles := true          # false = the baked map only (tests, A/B stills)
var tiles: Array = []          # per ring: {centre: Vector2, job: Dictionary}
var tile_ms := 0.0             # last frame's tile work (the SPEED readout / tests)
var _hole := 0.0
var _hole_t := 0.0


func setup(m: Node3D, pl) -> void:
	main = m
	place = pl
	if pl.map == null or pl.map.seed_value != 7:
		return                            # only the default seed is baked
	enabled = true
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.0, 1.0)
	pm.subdivide_width = N - 1
	pm.subdivide_depth = N - 1
	for i in CELLS.size():
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("hmap", H_TEX)
		mat.set_shader_parameter("cmap", C_TEX)
		mat.set_shader_parameter("anchor", pl.anchor)
		mat.set_shader_parameter("h0", pl.h0)
		mat.set_shader_parameter("width", CELLS[i] * N)
		mat.set_shader_parameter("lvl", float(i))
		mat.render_priority = -1
		mat.set_shader_parameter("tile_on", 0.0)
		mats.append(mat)
		tiles.append({"centre": Vector2(INF, INF), "job": {}})
		var mi := MeshInstance3D.new()
		mi.name = "Ring%d" % i
		mi.mesh = pm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 1.0e6
		mi.custom_aabb = AABB(Vector3(-1.0e6, -1.0e4, -1.0e6), Vector3(2.0e6, 2.0e4, 2.0e6))
		add_child(mi)


func _process(dt: float) -> void:
	if not enabled:
		return
	var f: Vector3 = place.focus.global_position if place.focus != null else Vector3.ZERO
	var fxz := Vector2(f.x, f.z)
	var prev := Vector3.ZERO
	# the hole for the streamed ground: only as wide as the chunks that are really built (minus a little for the ship's speed)
	_hole_t -= dt
	if _hole_t <= 0.0:
		_hole_t = 0.2
		_hole = maxf(minf(place.coarse_r * 0.86, place.solid_r(fxz) - 40.0), 0.0)
	for i in CELLS.size():
		var c: float = CELLS[i]
		var ctr := Vector2(roundf(fxz.x / c) * c, roundf(fxz.y / c) * c)
		var mat := mats[i]
		mat.set_shader_parameter("centre", ctr)
		mat.set_shader_parameter("focus", fxz)
		mat.set_shader_parameter("prev", prev)
		mat.set_shader_parameter("hole", _hole)
		prev = Vector3(ctr.x, ctr.y, c * N * 0.5)
	_tiles(fxz, f.y)


## builds / refreshes the live detail tiles within a frame budget
func _tiles(fxz: Vector2, alt: float) -> void:
	var t0 := Time.get_ticks_usec()
	for i in mini(TILE_RINGS, mats.size()):
		var t: Dictionary = tiles[i]
		var c: float = CELLS[i]
		var width := c * (TN - 1)
		var mat := mats[i]
		if alt > TILE_ALT[i] or not use_tiles:
			mat.set_shader_parameter("tile_on", 0.0)
			t["job"] = {}
			t["centre"] = Vector2(INF, INF)
			continue
		var job: Dictionary = t["job"]
		if job.is_empty():
			var cen: Vector2 = t["centre"]
			if not is_finite(cen.x) or (fxz - cen).length() > TILE_REBUILD * width:
				var ctr := Vector2(roundf(fxz.x / c) * c, roundf(fxz.y / c) * c)
				var img_h := Image.create(TN, TN, false, Image.FORMAT_RF)
				var img_c := Image.create(TN, TN, false, Image.FORMAT_RGB8)
				job = {"centre": ctr, "row": 0, "h": img_h, "c": img_c}
				t["job"] = job
		if job.is_empty():
			continue
		var ctr: Vector2 = job["centre"]
		var origin := ctr - Vector2(1.0, 1.0) * (c * (TN - 1) * 0.5)
		var row: int = job["row"]
		var img_h: Image = job["h"]
		var img_c: Image = job["c"]
		var map = place.map
		while row < TN and Time.get_ticks_usec() - t0 < TILE_BUDGET_US:
			for k in TN:
				var mx: float = origin.x + k * c + place.anchor.x
				var mz: float = origin.y + row * c + place.anchor.y
				var h: float = map.height(mx, mz)
				var b: StringName = map.biome(mx, mz, h)
				var pal: Array = PlanetStream.PALETTES.get(b, PlanetStream.PALETTES[&"desert"])
				img_h.set_pixel(k, row, Color(maxf(h, 0.0), 0.0, 0.0))
				img_c.set_pixel(k, row, pal[0])
			row += 1
		job["row"] = row
		if row >= TN:
			mat.set_shader_parameter("tile_h", ImageTexture.create_from_image(img_h))
			mat.set_shader_parameter("tile_c", ImageTexture.create_from_image(img_c))
			mat.set_shader_parameter("tile_origin", origin)
			mat.set_shader_parameter("tile_on", 1.0)
			t["centre"] = ctr
			t["job"] = {}
		if Time.get_ticks_usec() - t0 >= TILE_BUDGET_US:
			break
	tile_ms = (Time.get_ticks_usec() - t0) / 1000.0
