class_name WaterBody
extends Node3D
## One body of liquid in a place: a pond, a lake, a flooded cave floor, a river. Every water mechanic (wading,
## swimming, treading, being carried by a current, floating bits, prints, rings, the wet coat) asks a WaterBody,
## never a particular pond, so anything a place adds plugs straight in (Grigor 2026-12-13: swimming must work
## for ANYTHING swimmable anywhere).
##
## A place keeps its bodies in one Waters registry (waters.gd), which Fx, Cover and the bodies' movers read.
##
## What a body answers (override in a subclass when the shape needs it):
##   depth_at(x, z)     metres of liquid over the bed (0 = dry)
##   surface_y(x, z)    height of the surface there (still water: level; a river slopes)
##   water_y(p)         surface height at p, or -INF where it is dry (what Fx.water_fn wants)
##   flow_at(x, z)      current, m/s along world x, z (still water: zero)
##   carve(x, z, h)     the place's ground height with this body's bed cut in (h = the ground without it)
##   contains(x, z)     cheap box test
##   drift_spot(rng, k) where a floating bit of kind k starts
##   surface(x, z, h)   ground type in and around the water (&"" = leave it to the place)
## The generic body keeps a baked depth map over a rectangle (R = depth, G = metres out from the shore) and draws
## the painted water (water.gdshader) over it.

const WATER_SHADER := preload("res://mechanics/water/water.gdshader")

var liquid := &""                  # &"" = the world's own liquid (WorldRules.liquid); &"water", &"brine" ...
var level := 0.0                   # surface height of still water
var rect := Rect2()                # the area the depth map covers (world x, z)
var cell := 0.125                  # depth map cell size (m)
var map: Image
var map_tex: ImageTexture
var water: MeshInstance3D
var water_mat: ShaderMaterial
var palette := 0                   # painted water look: 0 seep green, 1 clear teal, 2 silty brown-green
var drift: WaterDrift              # floating bits; they part round movers
var movers: Array = []             # who pushes floating bits and makes wakes (captain, walkers, NPCs)
var fx: Fx                         # wind and rings (set by hook_fx)


# ------------------------------------------------------------------ queries (override as needed)
func contains(x: float, z: float) -> bool:
	return rect.has_point(Vector2(x, z))


func depth_at(x: float, z: float) -> float:
	if map == null or not contains(x, z):
		return 0.0
	var n := map.get_size()
	var f := (Vector2(x, z) - rect.position) / cell - Vector2(0.5, 0.5)
	if f.x < 0.0 or f.y < 0.0 or f.x > n.x - 1.001 or f.y > n.y - 1.001:
		return 0.0
	var i := int(f.x)
	var j := int(f.y)
	var fx_ := f.x - i
	var fz := f.y - j
	var a := lerpf(map.get_pixel(i, j).r, map.get_pixel(i + 1, j).r, fx_)
	var b := lerpf(map.get_pixel(i, j + 1).r, map.get_pixel(i + 1, j + 1).r, fx_)
	return maxf(lerpf(a, b, fz), 0.0)


func surface_y(_x: float, _z: float) -> float:
	return level


func water_y(p: Vector3) -> float:
	return surface_y(p.x, p.z) if depth_at(p.x, p.z) > 0.0 else -INF


func flow_at(_x: float, _z: float) -> Vector2:
	return Vector2.ZERO


func carve(_x: float, _z: float, h: float) -> float:
	return h


func surface(_x: float, _z: float, _ground_h: float) -> StringName:
	return &""


## metres in from the shore (negative outside); the generic body only knows it from the baked map
func inward(x: float, z: float) -> float:
	if map == null or not contains(x, z):
		return -99.0
	var n := map.get_size()
	var f := ((Vector2(x, z) - rect.position) / cell).floor()
	var i := clampi(int(f.x), 0, n.x - 1)
	var j := clampi(int(f.y), 0, n.y - 1)
	return -map.get_pixel(i, j).g


func keep_out(x: float, z: float, margin := 1.0) -> bool:
	return contains(x, z) and inward(x, z) > -margin


## where a floating bit starts: anywhere on the water, fewer over deep water
func drift_spot(rng: RandomNumberGenerator, _kind: int) -> Vector2:
	for t in 200:
		var q := rect.position + Vector2(rng.randf(), rng.randf()) * rect.size
		var d := depth_at(q.x, q.y)
		if d < 0.06:
			continue
		if rng.randf() < 1.0 - 0.6 * smoothstep(0.9, 1.6, d):
			return q
	return rect.get_center()


## how many floating bits of each kind (leaves, dry leaves, duckweed, reed bits, fluff); 0 = none
func drift_counts() -> Array:
	var area := 0.0
	if map:
		area = rect.size.x * rect.size.y * 0.5
	var k := clampf(area / 300.0, 0.0, 3.0)
	return [roundi(60 * k), roundi(36 * k), roundi(26 * k), roundi(20 * k), roundi(24 * k)]


# ------------------------------------------------------------------ build
## Bake the depth map from the place's ground: height_fn(x, z) -> ground height WITH the bed cut in.
## shore_fn(x, z) -> metres out from the shore (optional; without it, 0 inside and 1 outside).
func bake(height_fn: Callable, shore_fn := Callable()) -> void:
	var nx := maxi(2, ceili(rect.size.x / cell))
	var nz := maxi(2, ceili(rect.size.y / cell))
	map = Image.create(nx, nz, false, Image.FORMAT_RGH)
	for j in nz:
		for i in nx:
			var x := rect.position.x + (i + 0.5) * cell
			var z := rect.position.y + (j + 0.5) * cell
			var d: float = surface_y(x, z) - height_fn.call(x, z)
			var out: float = shore_fn.call(x, z) if shore_fn.is_valid() else (0.0 if d > 0.0 else 1.0)
			map.set_pixel(i, j, Color(d, out, 0))
	map_tex = ImageTexture.create_from_image(map)


## x0, z0, size, surface y for the water shader (square maps; rectangles use the longer side)
func map_rect() -> Vector4:
	return Vector4(rect.position.x, rect.position.y, maxf(rect.size.x, rect.size.y), level)


## The painted water: a plane at the level over the map (rivers make a ribbon instead), and the floating bits.
func build_water() -> void:
	water = MeshInstance3D.new()
	water.name = "Water"
	water.mesh = _water_mesh()
	water_mat = ShaderMaterial.new()
	water_mat.shader = WATER_SHADER
	_water_params(water_mat)
	water.material_override = water_mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	drift = WaterDrift.new()
	drift.name = "Drift"
	add_child(drift)
	drift.setup(self)


func _water_mesh() -> Mesh:
	var pm := PlaneMesh.new()
	var s := maxf(rect.size.x, rect.size.y)
	pm.size = Vector2(s, s)
	pm.center_offset = Vector3(rect.position.x + s * 0.5, level, rect.position.y + s * 0.5)
	return pm


func _water_params(m: ShaderMaterial) -> void:
	if map_tex:
		# the shader's map is square: pad a rectangular map's texture coordinates by drawing over the long side
		m.set_shader_parameter("depth_map", _square_tex())
	m.set_shader_parameter("map_rect", map_rect())
	m.set_shader_parameter("pond_c", rect.get_center())
	m.set_shader_parameter("pond_u", Vector2(1, 0))
	m.set_shader_parameter("palette", palette)


func _square_tex() -> Texture2D:
	var n := map.get_size()
	if n.x == n.y:
		return map_tex
	var s := maxi(n.x, n.y)
	var sq := Image.create(s, s, false, Image.FORMAT_RGH)
	sq.fill(Color(-1.0, 9.0, 0))
	sq.blit_rect(map, Rect2i(Vector2i.ZERO, n), Vector2i.ZERO)
	return ImageTexture.create_from_image(sq)


func set_palette(k: int) -> void:
	palette = k
	if water_mat:
		water_mat.set_shader_parameter("palette", k)


func add_mover(n: Node3D) -> void:
	if not movers.has(n):
		movers.append(n)


## effects hooks: rings, wake, rain, wind on the water (Waters.hook_fx sets Fx's water and flow functions)
func hook_fx(f: Fx) -> void:
	if water_mat:
		f.register_water(water_mat)
	fx = f


## the liquid actually in this body (its own, or the world's)
func liquid_key() -> StringName:
	if liquid != &"":
		return liquid
	if fx and fx.rules:
		return fx.rules.liquid
	return &"water"
