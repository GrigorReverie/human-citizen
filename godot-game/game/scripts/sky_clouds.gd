class_name SkyClouds
extends Node
## Runs shaders/sky_clouds.gdshader (the climb lab's layered painted clouds + the far land + the globe) on the game
## camera. Feeds it the flying ship, the sun, the weather's cloud cover and the wind; keeps the tunnels the ship cut
## (holes heal in ~20 s) and the still trail out of the cloud (fades in 6 s); paints the far land from the planet map
## a few rows a frame (A: 64 km round the ship from 250 m up, B: the whole map from 5 km up).

const SHADER := preload("res://shaders/sky_clouds.gdshader")
## Cloud shadows on the land OFF for now (Grigor 2026-12-18 "not really working as I want"). true brings them back.
const CLOUD_SHADOWS := false
const BANDS := [[1250.0, 2350.0], [4000.0, 4480.0]]      # where flying cuts a tunnel (world y)
const FAR_PX := 256

var main: Node3D
var mat: ShaderMaterial
var quad: MeshInstance3D
var drift := Vector2.ZERO
var holes: Array = []        # {p: Vector3, r: float, t: float}
var trail: Array = []        # {p: Vector3, t: float}
var _last_hole := Vector3.INF
var _last_crumb := Vector3.INF
var _was_in := false
var _out_t := 99.0
var ship_pos := Vector3.ZERO
var ship_alt := 0.0
var flying := false
var base_y := 0.0           # world y of the landing ground: the decks' heights count from here
## far land painting
var _far := {}               # "a"/"b" -> {img, row, cx, cz, span, done, hrow}


func setup(m: Node3D) -> void:
	main = m
	quad = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	quad.mesh = q
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	mat.render_priority = 111          # after the weather air (110): the decks and the far land cover its ground shadows
	quad.material_override = mat
	quad.extra_cull_margin = 16384.0
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.rig.camera.add_child(quad)
	quad.position = Vector3(0, 0, -2)
	quad.visible = false
	base_y = main.ground_height(0.0, 0.0)


## the flying ship's core, or null
func _core() -> FlightCore:
	var t2: Variant = main.get("t20")
	if t2 != null and t2.flying and t2.phase != "parked":
		return t2.core
	if main.captain.mode == "seat" and main.flight.phase == "air" and main.flight._core_on:
		return main.flight.core
	return null


func _process(dt: float) -> void:
	var fc := _core()
	flying = fc != null
	if not flying:
		quad.visible = false
		holes.clear()
		trail.clear()
		return
	ship_pos = Vector3(fc.pos.x, fc.y, fc.pos.y)
	var gy: float = main.ground_height(fc.pos.x, fc.pos.y)
	ship_alt = fc.y - gy
	var cam: Camera3D = main.rig.camera
	var vh := float(main.get_viewport().get_visible_rect().size.y)
	var k_card := smoothstep(150.0, 550.0, ship_alt)
	quad.visible = ship_alt > 12.0          # low flight too: painted land past the streamed 3D patch (old game: endless land)
	if not quad.visible:
		return
	var w = main.get("weather")
	var cloud: float = w.cur["cloud"] if w != null else 0.5
	var wd: Vector2 = w.wind_dir if w != null else Vector2(0.9, 0.44)
	var ws: float = w.wind_now if w != null else 3.0
	drift += wd * maxf(ws, 2.0) * dt * 3.0
	mat.set_shader_parameter("ship", Vector4(ship_pos.x, ship_pos.y - base_y, ship_pos.z, gy - base_y))
	mat.set_shader_parameter("base_y", base_y)
	var fl = main.get("far_land")
	mat.set_shader_parameter("mesh_on", 1.0 if fl != null and fl.enabled else 0.0)
	var pl = main.get("place")
	mat.set_shader_parameter("lake_y", (pl.water_y - base_y) if pl != null and pl.get("has_water") == true else -1.0e9)
	mat.set_shader_parameter("sun", main.get("_sun_dir"))
	mat.set_shader_parameter("cover", clampf(0.35 + 0.6 * cloud, 0.0, 1.0))
	mat.set_shader_parameter("card_k", k_card)
	mat.set_shader_parameter("shade_k", k_card if CLOUD_SHADOWS else 0.0)
	mat.set_shader_parameter("globe_k", smoothstep(25000.0, 100000.0, ship_alt))
	mat.set_shader_parameter("mpp", cam.size / maxf(vh, 1.0))
	mat.set_shader_parameter("view_h", cam.size)
	mat.set_shader_parameter("drift", drift)
	_step_holes(dt)
	_step_far()


func _in_band(y: float) -> bool:
	for b in BANDS:
		if y > b[0] and y < b[1]:
			return true
	return false


## tunnels only where she flew through; a short still drag where she came out
func _step_holes(dt: float) -> void:
	var inside := _in_band(ship_pos.y - base_y)
	if inside and (_last_hole == Vector3.INF or _last_hole.distance_to(ship_pos) > 35.0):
		_last_hole = ship_pos
		holes.append({"p": ship_pos - Vector3(drift.x, base_y, drift.y), "r": 55.0, "t": 0.0})   # rides with the cloud
		if holes.size() > 12:
			holes.pop_front()
	if _was_in and not inside:
		_out_t = 0.0
	_was_in = inside
	_out_t += dt
	if _out_t < 1.6 and (_last_crumb == Vector3.INF or _last_crumb.distance_to(ship_pos) > 9.0):
		_last_crumb = ship_pos
		trail.append({"p": ship_pos - Vector3(0.0, base_y, 0.0), "t": 0.0, "s": 1.0 - _out_t / 1.6})
		if trail.size() > 12:
			trail.pop_front()
	var hu := []
	for h in holes:
		h["t"] += dt
		var r: float = h["r"] * (1.0 - smoothstep(14.0, 24.0, h["t"]))
		hu.append(Vector4(h["p"].x, h["p"].z, r, h["p"].y))
	while hu.size() < 12:
		hu.append(Vector4.ZERO)
	var tu := []
	for c in trail:
		c["t"] += dt
		tu.append(Vector4(c["p"].x, c["p"].y, c["p"].z, maxf(0.0, c["s"] * (1.0 - c["t"] / 6.0))))
	while tu.size() < 12:
		tu.append(Vector4.ZERO)
	mat.set_shader_parameter("holes", hu)
	mat.set_shader_parameter("trail", tu)


# ------------------------------------------------------------------ the far land
func _step_far() -> void:
	var map = main.get("map")
	if map == null:
		return
	var meshed: bool = main.get("far_land") != null and main.far_land.enabled
	if not meshed and ship_alt > 12.0 and (not _far.has("n") or Vector2(ship_pos.x, ship_pos.z).distance_to(Vector2(_far["n"]["cx"], _far["n"]["cz"])) > 2500.0):
		if not _far.has("n") or _far["n"]["done"]:
			# paint ahead of her: the new square is centred where she will be in ~10 s
			var fc := _core()
			var ahead := fc.vel * 10.0 if fc else Vector2.ZERO
			var nf := _new_far(ship_pos.x + ahead.x, ship_pos.z + ahead.y, 8000.0)
			if _far.has("n"):
				nf["old"] = true
			_far["n"] = nf
	if ship_alt > 250.0 and (not _far.has("a") or Vector2(ship_pos.x, ship_pos.z).distance_to(Vector2(_far["a"]["cx"], _far["a"]["cz"])) > 16000.0):
		_far["a"] = _new_far(ship_pos.x, ship_pos.z, 64000.0)
	if ship_alt > 5000.0 and not _far.has("b"):
		var an: Vector2 = main.place.anchor
		_far["b"] = _new_far(-an.x, -an.y, PlanetMap.SIZE)
	var t0 := Time.get_ticks_usec()
	for key in ["n", "a", "b"]:
		if not _far.has(key) or _far[key]["done"]:
			continue
		var f: Dictionary = _far[key]
		while Time.get_ticks_usec() - t0 < 3000 and f["row"] < FAR_PX:
			_paint_row(map, f)
		if f["row"] >= FAR_PX:
			f["done"] = true
			var tex := ImageTexture.create_from_image(f["img"])
			mat.set_shader_parameter("far_" + key, tex)
			mat.set_shader_parameter("far_r" + key, Vector4(f["cx"], f["cz"], f["span"], 1.0))
		break


func _new_far(cx: float, cz: float, span: float) -> Dictionary:
	var img := Image.create(FAR_PX, FAR_PX, false, Image.FORMAT_RGB8)
	return {"img": img, "row": 0, "cx": cx, "cz": cz, "span": span, "done": false, "prev": PackedFloat32Array()}


func _paint_row(map, f: Dictionary) -> void:
	var an: Vector2 = main.place.anchor
	var step: float = f["span"] / FAR_PX
	var y: int = f["row"]
	var z: float = f["cz"] - f["span"] * 0.5 + (y + 0.5) * step
	var row := PackedFloat32Array()
	row.resize(FAR_PX)
	var prev: PackedFloat32Array = f["prev"]
	var img: Image = f["img"]
	for x in FAR_PX:
		var lx: float = f["cx"] - f["span"] * 0.5 + (x + 0.5) * step
		var mx := lx + an.x
		var mz := z + an.y
		var h: float = map.height(mx, mz)
		row[x] = h
		var col: Color = map.colour(map.biome(mx, mz, h))
		var hl := row[x - 1] if x > 0 else h
		var hu := prev[x] if prev.size() == FAR_PX else h
		var sh := clampf(1.0 + ((hl - h) + (hu - h)) / step * 1.6, 0.62, 1.3)   # light from the upper left
		img.set_pixel(x, y, Color(col.r * sh, col.g * sh, col.b * sh))
	f["prev"] = row
	f["row"] = y + 1
