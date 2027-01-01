class_name PixelGround
extends Node3D
## Pixel pivot: the land as two grid meshes that follow the camera, raised to the baked height picture in the shader
## (near grid fine, far ring coarse and a little lower), plus their copies in the global height buffer so ridges and
## cliffs cast shadows. The CPU reads the same pictures for walking, landing and scatter (height_at, kinds_at).

const SHADER := preload("res://pixel/ground.gdshader")
const HSHADER := preload("res://pixel/ground_height.gdshader")
const NEAR_N := 160
const FAR_N := 128
## Health round 1 (12-31): the land's height is worked out in every corner of these grids, 42 000 of them however little
## of the land he sees; on foot most lay far outside the picture. Close up the grids are smaller, the cells are the same
## (the shadows' copy keeps its full size: link corner=0 keeps all of them full)
const NEAR_LESS := [64, 80, 112, 128]
const FAR_LESS := 32

var rect := Vector4(-768, -768, 3072, 1536)
var hrange := Vector2(-20, 140)
var mat: ShaderMaterial
var far_mat: ShaderMaterial
var hmat: ShaderMaterial
var near: MeshInstance3D
var far: MeshInstance3D
var near_h: MeshInstance3D
## the two pictures the shaders read (pixel/land.gdshaderinc): the valley on top, the land round it below
var tex_h: ImageTexture
var tex_k: ImageTexture
var planet: Planet = null          # the whole planet past the wide land (pixel/planet/planet.gd; link planet=0: none)
var corner_on := true              # link corner=0: every pixel works the far land's shape out for itself (before 12-31)
var wide_on := true                # link wide=0: the valley alone, its edge smeared on (before 12-29)
var _wh := PackedFloat32Array()    # the wide land's heights (m), WideMap.N squared
var _wk := PackedByteArray()       # and its kinds, 4 bytes a texel
var _himg: Image
var _hb := PackedByteArray()       # the valley's heights as they lie in the picture, two bytes a texel (12-30: asked for hundreds of times a frame)
var _hw := 0
var _hh := 0
## extra walkable floors over the land (the parked Brask's ramp + hold): (x, z) -> height or NAN
var overlay := Callable()
## a flat, dry, empty spot outside the land, where the inside of a flying ship stands (ShipAloft); no size = there is none
var nowhere := Rect2()
var nowhere_y := 0.0
## how far a floor lies under the land here (Lowhollow's cut and, for a body inside it, the cave), asked in sink_rect
var sink := Callable()
var sink_rect := Rect2()
var _kimg: Image
var _cell := 2.0
var _snap := Vector2(1.0e9, 1.0e9)
var _far_snap := Vector2(1.0e9, 1.0e9)


func setup(h_path: String, k_path: String, r: Vector4, hr: Vector2) -> void:
	rect = r
	hrange = hr
	var kt: Texture2D = load(k_path)
	var packed := h_path.get_basename() + ".bin"      # the same heights, exactly, in 60% of the room (tools/pack_valley.gd)
	_himg = ValleyMap.unpack(packed) if FileAccess.file_exists(packed) else (load(h_path) as Texture2D).get_image()
	_kimg = kt.get_image()
	if _himg.is_compressed():
		_himg.decompress()
	if _kimg.is_compressed():
		_kimg.decompress()
	_atlas()
	_himg = null                       # (its bytes are in _hb)
	mat = ShaderMaterial.new()
	AppStart.begin()
	mat.shader = SHADER
	mat.set_shader_parameter("hmap", tex_h)
	mat.set_shader_parameter("kmap", tex_k)
	mat.set_shader_parameter("wide_on", 1.0 if wide_on else 0.0)
	mat.render_priority = -1            # 12-30: the ground is the dearest thing to draw: last, so what stands on it hides it for free
	mat.set_shader_parameter("ledge_at", _ledges())
	mat.set_shader_parameter("gs_own", GroundKits.own())
	far_mat = mat.duplicate()
	far_mat.set_shader_parameter("sink", 0.6)
	hmat = ShaderMaterial.new()
	hmat.shader = HSHADER
	hmat.set_shader_parameter("hmap", tex_h)
	hmat.set_shader_parameter("kmap", tex_k)            # (the planet reads how a land is shaped from it)
	hmat.set_shader_parameter("wide_on", 1.0 if wide_on else 0.0)
	planet_moved()
	near = MeshInstance3D.new()
	near.mesh = _grid_of(NEAR_N)
	if corner_on:
		for n in NEAR_LESS + [FAR_LESS]:      # now, not in the middle of a pinch
			_grid_of(n)
	near.material_override = mat
	near.extra_cull_margin = 400.0
	add_child(near)
	far = MeshInstance3D.new()
	far.mesh = _grid_of(FAR_N)
	far.material_override = far_mat
	far.extra_cull_margin = 400.0
	add_child(far)
	near_h = MeshInstance3D.new()
	near_h.mesh = near.mesh
	near_h.layers = 2
	near_h.material_override = hmat
	near_h.extra_cull_margin = 400.0
	add_child(near_h)
	near.layers = 1
	far.layers = 1


## tells every shader where on the planet the game's x, z = 0 lies now (at the start, and after each of Planet's jumps)
func planet_moved() -> void:
	RenderingServer.global_shader_parameter_set("planet_on", 1.0 if planet != null else 0.0)
	RenderingServer.global_shader_parameter_set("planet_uv", planet.uv() if planet != null else Vector2.ZERO)


## 0 on the hand-made land, 1 out on the planet
func planet_w(x: float, z: float) -> float:
	return Planet.weight(x, z) if planet != null else 0.0


## one picture for the heights (RG8) and one for the kinds, each holding the valley and the wide land (one texture unit
## each: the ground shader is close to a phone's 16)
func _atlas() -> void:
	var vw := _himg.get_width()
	var vh := _himg.get_height()
	var n := WideMap.N
	var hs := WideMap.heights()
	var wh := Image.create_from_data(n, n, false, Image.FORMAT_RG8, hs[0])
	_wh = hs[1]
	var wk := WideMap.picture(WideMap.K_BIN)
	wk.convert(Image.FORMAT_RGBA8)
	_wk = wk.get_data()
	var ah := Image.create(vw, vh + n, false, Image.FORMAT_RG8)
	var v2 := _himg.duplicate() as Image
	v2.convert(Image.FORMAT_RG8)
	_hb = v2.get_data()
	_hw = vw
	_hh = vh
	ah.blit_rect(v2, Rect2i(0, 0, vw, vh), Vector2i.ZERO)
	ah.blit_rect(wh, Rect2i(0, 0, n, n), Vector2i(0, vh))
	var ak := Image.create(vw, vh + n + 256, false, Image.FORMAT_RGBA8)
	if _kimg.get_format() != Image.FORMAT_RGBA8:
		_kimg.convert(Image.FORMAT_RGBA8)
	ak.blit_rect(_kimg, Rect2i(0, 0, vw, vh), Vector2i.ZERO)
	ak.blit_rect(wk, Rect2i(0, 0, n, n), Vector2i(0, vh))
	if planet != null:                       # it fits in the room left beside the wide land
		planet.into(ah, ak)
	tex_h = ImageTexture.create_from_image(ah)
	tex_k = ImageTexture.create_from_image(ak)


## the world rectangle the whole picture would cover at the valley's scale: for maps that only read the valley part
static func atlas_land() -> Vector4:
	return Vector4(ValleyMap.X0, ValleyMap.Z0, ValleyMap.W, ValleyMap.D + WideMap.N * ValleyMap.TEX)


## 0 inside the valley, 1 outside, crossing over in its last metres (land_wide in land.gdshaderinc)
func _wide_w(x: float, z: float) -> float:
	if not wide_on:
		return 0.0
	var d := minf(minf(x - rect.x, z - rect.y), minf(rect.x + rect.z - x, rect.y + rect.w - z))
	return 1.0 - smoothstep(0.0, WideMap.JOIN, d)


static func _mir(i: int) -> int:
	if i < 0:
		i = -1 - i
	if i >= WideMap.N:
		i = 2 * WideMap.N - 1 - i
	return clampi(i, 0, WideMap.N - 1)


## the wide land's height and slope (x: height, y: rise along x, z: rise along z), the same B-spline as the shader's
func _wide_hs(x: float, z: float) -> Vector3:
	var pw := planet_w(x, z)
	if pw <= 0.0:
		return _map_hs(x, z)
	var pg := planet.ground(x, z)
	var o := Vector3(pg.x, pg.y, pg.z)
	return o if pw >= 1.0 else _map_hs(x, z).lerp(o, pw)


func _map_hs(x: float, z: float) -> Vector3:
	var tx := (x - WideMap.X0) / WideMap.TEX - 0.5
	var tz := (z - WideMap.Z0) / WideMap.TEX - 0.5
	var i := floori(tx)
	var j := floori(tz)
	var f := tx - i
	var g := 1.0 - f
	var w0 := g * g * g / 6.0
	var w1 := (3.0 * f * f * f - 6.0 * f * f + 4.0) / 6.0
	var w2 := (3.0 * g * g * g - 6.0 * g * g + 4.0) / 6.0
	var w3 := f * f * f / 6.0
	var d0 := -0.5 * g * g
	var d1 := 1.5 * f * f - 2.0 * f
	var d2 := -1.5 * g * g + 2.0 * g
	var d3 := 0.5 * f * f
	var fz := tz - j
	var gz := 1.0 - fz
	var i0 := _mir(i - 1)
	var i1 := _mir(i)
	var i2 := _mir(i + 1)
	var i3 := _mir(i + 2)
	var out := Vector3.ZERO
	for b in 4:
		var row := _mir(j + b - 1) * WideMap.N
		var h0 := _wh[row + i0]
		var h1 := _wh[row + i1]
		var h2 := _wh[row + i2]
		var h3 := _wh[row + i3]
		var r := h0 * w0 + h1 * w1 + h2 * w2 + h3 * w3
		var wz: float
		var dz: float
		match b:
			0:
				wz = gz * gz * gz / 6.0
				dz = -0.5 * gz * gz
			1:
				wz = (3.0 * fz * fz * fz - 6.0 * fz * fz + 4.0) / 6.0
				dz = 1.5 * fz * fz - 2.0 * fz
			2:
				wz = (3.0 * gz * gz * gz - 6.0 * gz * gz + 4.0) / 6.0
				dz = -1.5 * gz * gz + 2.0 * gz
			_:
				wz = fz * fz * fz / 6.0
				dz = 0.5 * fz * fz
		out.x += r * wz
		out.y += (h0 * d0 + h1 * d1 + h2 * d2 + h3 * d3) * wz / WideMap.TEX
		out.z += r * dz / WideMap.TEX
	return out


## the wide land's kinds, mixed between texels as the shader does (a = the tint, 0 red .. 0.5 plain .. 1 salt)
func _wide_k(x: float, z: float) -> Color:
	var pw := planet_w(x, z)
	if pw <= 0.0:
		return _map_k(x, z)
	return planet.kinds(x, z) if pw >= 1.0 else _map_k(x, z).lerp(planet.kinds(x, z), pw)


func _map_k(x: float, z: float) -> Color:
	var n := WideMap.N
	var tx := (x - WideMap.X0) / WideMap.TEX - 0.5
	var tz := (z - WideMap.Z0) / WideMap.TEX - 0.5
	var i := floori(tx)
	var j := floori(tz)
	var fx := tx - i
	var fz := tz - j
	var a := (_mir(j) * n + _mir(i)) * 4
	var b := (_mir(j) * n + _mir(i + 1)) * 4
	var c := (_mir(j + 1) * n + _mir(i)) * 4
	var d := (_mir(j + 1) * n + _mir(i + 1)) * 4
	var wa := (1.0 - fx) * (1.0 - fz) / 255.0
	var wb := fx * (1.0 - fz) / 255.0
	var wc := (1.0 - fx) * fz / 255.0
	var wd := fx * fz / 255.0
	return Color(_wk[a] * wa + _wk[b] * wb + _wk[c] * wc + _wk[d] * wd,
			_wk[a + 1] * wa + _wk[b + 1] * wb + _wk[c + 1] * wc + _wk[d + 1] * wd,
			_wk[a + 2] * wa + _wk[b + 2] * wb + _wk[c + 2] * wc + _wk[d + 2] * wd,
			((_wk[a + 3] * wa + _wk[b + 3] * wb + _wk[c + 3] * wc + _wk[d + 3] * wd) * 255.0 - 5.0) / 250.0)


## the far country's tint at a point: -1 red canyon .. 0 plain .. 1 salt (0 in the valley)
func tint_at(x: float, z: float) -> float:
	var w := _wide_w(x, z)
	return 0.0 if w <= 0.0 else (_wide_k(x, z).a * 2.0 - 1.0) * w


func materials() -> Array:
	return [mat, far_mat]


static func _grid(n: int) -> ArrayMesh:
	# unit grid -0.5..0.5 in x and z, n x n cells
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	v.resize((n + 1) * (n + 1))
	ix.resize(n * n * 6)
	var k := 0
	for j in n + 1:
		for i in n + 1:
			v[k] = Vector3(float(i) / n - 0.5, 0.0, float(j) / n - 0.5)
			k += 1
	k = 0
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			# (cut along the picture's own left to right, so a cliff that faces the camera has a straight rim, no teeth)
			ix[k] = a
			ix[k + 1] = a + 1
			ix[k + 2] = a + n + 2
			ix[k + 3] = a
			ix[k + 4] = a + n + 2
			ix[k + 5] = a + n + 1
			k += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


var _near_n := NEAR_N
var _far_n := FAR_N
var _grids := {}

func _grid_of(n: int) -> ArrayMesh:
	if not _grids.has(n):
		_grids[n] = _grid(n)
	return _grids[n]


## keep the near grid round the focus; its cell grows with the view so the near grid always covers the screen
func follow(center: Vector2, view_m: float) -> void:
	var cell := 2.0
	while cell * NEAR_N < view_m * 3.2 and cell < (32.0 if planet == null else 64.0):
		cell *= 2.0
	var s := Vector2(snappedf(center.x, cell * 2.0), snappedf(center.y, cell * 2.0))
	# what the picture shows of flat land, and 32 m more all round for a slope that falls away
	var n := NEAR_N
	if corner_on and cell == 2.0:
		for less in NEAR_LESS:
			if less * cell >= view_m * 3.2 + 64.0:
				n = less
				break
	if cell != _cell or s != _snap or n != _near_n:
		if n != _near_n:
			_near_n = n
			near.mesh = _grid_of(n)
		_cell = cell
		_snap = s
		var t := Transform3D(Basis.from_scale(Vector3(cell * NEAR_N, 1, cell * NEAR_N)), Vector3(s.x, 0, s.y))
		near.transform = Transform3D(Basis.from_scale(Vector3(cell * n, 1, cell * n)), t.origin)
		near_h.transform = t
		# close by, the pixels take the far land's shape from the grid's corners (health round 1: a good part of the
		# ground's cost in the city and on the planet); from high up the cells are too big for that
		mat.set_shader_parameter("corner", 1.0 if corner_on and cell <= 4.0 else 0.0)
		# one near cell in from its edge: the far ring fills from there out (its own cells are bigger)
		var hw := cell * n * 0.5 - cell
		far_mat.set_shader_parameter("hole", Vector4(s.x - hw, s.y - hw, s.x + hw, s.y + hw))
	var fc := 48.0
	while fc * FAR_N < view_m * 9.0 and fc < 256.0:
		fc *= 2.0
	var fn := FAR_LESS if corner_on and view_m <= 100.0 else FAR_N
	var fs := Vector2(snappedf(center.x, fc * 4.0), snappedf(center.y, fc * 4.0))
	if fs != _far_snap or fn != _far_n:
		if fn != _far_n:
			_far_n = fn
			far.mesh = _grid_of(fn)
		_far_snap = fs
		far.transform = Transform3D(Basis.from_scale(Vector3(fc * fn, 1, fc * fn)), Vector3(fs.x, 0, fs.y))
	for m in [mat, far_mat]:
		m.set_shader_parameter("view_m", view_m)


## the bare land, without the floors that stand on it
func land_at(x: float, z: float) -> float:
	if nowhere.has_point(Vector2(x, z)):
		return nowhere_y
	var h := 0.0
	if not wide_on or x > rect.x + WideMap.JOIN and z > rect.y + WideMap.JOIN and x < rect.x + rect.z - WideMap.JOIN and z < rect.y + rect.w - WideMap.JOIN:
		h = _valley_h(x, z)
	else:
		var ww := _wide_w(x, z)
		if ww < 1.0:
			h = _valley_h(x, z)
		if ww > 0.0:
			h = lerpf(h, _wide_hs(x, z).x, ww)
	return h


func height_at(x: float, z: float) -> float:
	var h := land_at(x, z)
	if overlay.is_valid():
		var o: float = overlay.call(x, z)
		if not is_nan(o):
			h = maxf(h, o)
	if sink_rect.has_point(Vector2(x, z)):
		h -= float(sink.call(x, z))
	return h


## lava lies here or within r metres (PlanetSights.lava): no place to set down a ship, a tent or a person
func lava_near(x: float, z: float, r := 1.0) -> bool:
	return planet != null and planet.sights.lava(x, z).x > -r


func _valley_h(x: float, z: float) -> float:
	var tx := (x - rect.x) / rect.z * _hw - 0.5
	var tz := (z - rect.y) / rect.w * _hh - 0.5
	var i := floori(tx)
	var j := floori(tz)
	var fx := tx - i
	var fz := tz - j
	var i0 := clampi(i, 0, _hw - 1) * 2
	var i1 := clampi(i + 1, 0, _hw - 1) * 2
	var a := clampi(j, 0, _hh - 1) * _hw * 2
	var b := clampi(j + 1, 0, _hh - 1) * _hw * 2
	var top := (_hb[a + i0] * 256 + _hb[a + i0 + 1]) * (1.0 - fx) + (_hb[a + i1] * 256 + _hb[a + i1 + 1]) * fx
	var low := (_hb[b + i0] * 256 + _hb[b + i0 + 1]) * (1.0 - fx) + (_hb[b + i1] * 256 + _hb[b + i1 + 1]) * fx
	return hrange.x + (top * (1.0 - fz) + low * fz) / 65535.0 * (hrange.y - hrange.x)


## ground kinds at a point: r forest, g water depth / 2, b rock, a path
func kinds_at(x: float, z: float) -> Color:
	if nowhere.has_point(Vector2(x, z)):
		return Color(0, 0, 0, 0)
	var ww := _wide_w(x, z)
	if ww >= 1.0:
		var kw := _wide_k(x, z)
		kw.a = 0.0
		return kw
	var kv := _valley_k(x, z)
	if ww > 0.0:
		var kj := _wide_k(x, z)
		kj.a = 0.0
		return kv.lerp(kj, ww)
	return kv


func _valley_k(x: float, z: float) -> Color:
	var i := clampi(int((x - rect.x) / rect.z * _kimg.get_width()), 0, _kimg.get_width() - 1)
	var j := clampi(int((z - rect.y) / rect.w * _kimg.get_height()), 0, _kimg.get_height() - 1)
	return _kimg.get_pixel(i, j)


func normal_at(x: float, z: float) -> Vector3:
	if _wide_w(x, z) >= 1.0:
		var s := _wide_hs(x, z)
		return Vector3(-s.y, 1.0, -s.z).normalized()
	var e := 2.0
	return Vector3(height_at(x - e, z) - height_at(x + e, z), 2.0 * e, height_at(x, z - e) - height_at(x, z + e)).normalized()


## the middles of the ledges at the cave mouths (ground.gdshader keeps the land out of their cuts): Lowhollow's, then the
## generated caves' (WideMap.PLACES of kind "cave"; their spot is the mouth, CaveSite.mouth())
func _ledges() -> PackedVector2Array:
	var out := PackedVector2Array([ValleyMap.CAVE + Vector2(0.5, -4.5)])
	for id in WideMap.PLACES:
		if WideMap.PLACES[id]["kind"] == "cave" and out.size() < 4:
			out.append(WideMap.PLACES[id]["at"] + Vector2(6.5, -5.5))
	while out.size() < 4:
		out.append(Vector2(1e6, 1e6))
	return out
