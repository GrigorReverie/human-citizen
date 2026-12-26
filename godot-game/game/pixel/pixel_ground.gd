class_name PixelGround
extends Node3D
## Pixel pivot: the land as two grid meshes that follow the camera, raised to the baked height picture in the shader
## (near grid fine, far ring coarse and a little lower), plus their copies in the global height buffer so ridges and
## cliffs cast shadows. The CPU reads the same pictures for walking, landing and scatter (height_at, kinds_at).

const SHADER := preload("res://pixel/ground.gdshader")
const HSHADER := preload("res://pixel/ground_height.gdshader")
const NEAR_N := 160
const FAR_N := 128

var rect := Vector4(-768, -768, 3072, 1536)
var hrange := Vector2(-20, 140)
var mat: ShaderMaterial
var far_mat: ShaderMaterial
var hmat: ShaderMaterial
var near: MeshInstance3D
var far: MeshInstance3D
var near_h: MeshInstance3D
var _himg: Image
## extra walkable floors over the land (the parked Brask's ramp + hold): (x, z) -> height or NAN
var overlay := Callable()
var _kimg: Image
var _cell := 2.0
var _snap := Vector2(1.0e9, 1.0e9)
var _far_snap := Vector2(1.0e9, 1.0e9)


func setup(h_path: String, k_path: String, r: Vector4, hr: Vector2) -> void:
	rect = r
	hrange = hr
	var ht: Texture2D = load(h_path)
	var kt: Texture2D = load(k_path)
	_himg = ht.get_image()
	_kimg = kt.get_image()
	if _himg.is_compressed():
		_himg.decompress()
	if _kimg.is_compressed():
		_kimg.decompress()
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("hmap", ht)
	mat.set_shader_parameter("kmap", kt)
	mat.set_shader_parameter("rect", rect)
	mat.set_shader_parameter("hrange", hrange)
	far_mat = mat.duplicate()
	far_mat.set_shader_parameter("sink", 0.6)
	hmat = ShaderMaterial.new()
	hmat.shader = HSHADER
	hmat.set_shader_parameter("hmap", ht)
	hmat.set_shader_parameter("rect", rect)
	hmat.set_shader_parameter("hrange", hrange)
	near = MeshInstance3D.new()
	near.mesh = _grid(NEAR_N)
	near.material_override = mat
	near.extra_cull_margin = 400.0
	add_child(near)
	far = MeshInstance3D.new()
	far.mesh = _grid(FAR_N)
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


func materials() -> Array:
	return [mat, far_mat]


static func _grid(n: int) -> ArrayMesh:
	# unit grid -0.5..0.5 in x and z, n x n cells
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n + 1:
		for i in n + 1:
			st.add_vertex(Vector3(float(i) / n - 0.5, 0.0, float(j) / n - 0.5))
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			st.add_index(a)
			st.add_index(a + 1)
			st.add_index(a + n + 1)
			st.add_index(a + 1)
			st.add_index(a + n + 2)
			st.add_index(a + n + 1)
	return st.commit()


## keep the near grid round the focus; its cell grows with the view so the near grid always covers the screen
func follow(center: Vector2, view_m: float) -> void:
	var cell := 2.0
	while cell * NEAR_N < view_m * 3.2 and cell < 32.0:
		cell *= 2.0
	var s := Vector2(snappedf(center.x, cell * 2.0), snappedf(center.y, cell * 2.0))
	if cell != _cell or s != _snap:
		_cell = cell
		_snap = s
		var t := Transform3D(Basis.from_scale(Vector3(cell * NEAR_N, 1, cell * NEAR_N)), Vector3(s.x, 0, s.y))
		near.transform = t
		near_h.transform = t
		# one near cell in from its edge: the far ring fills from there out (its own cells are bigger)
		var hw := cell * NEAR_N * 0.5 - cell
		far_mat.set_shader_parameter("hole", Vector4(s.x - hw, s.y - hw, s.x + hw, s.y + hw))
	var fc := 48.0
	while fc * FAR_N < view_m * 9.0 and fc < 256.0:
		fc *= 2.0
	var fs := Vector2(snappedf(center.x, fc * 4.0), snappedf(center.y, fc * 4.0))
	if fs != _far_snap:
		_far_snap = fs
		far.transform = Transform3D(Basis.from_scale(Vector3(fc * FAR_N, 1, fc * FAR_N)), Vector3(fs.x, 0, fs.y))
	for m in [mat, far_mat]:
		m.set_shader_parameter("view_m", view_m)


func _h_px(i: int, j: int) -> float:
	i = clampi(i, 0, _himg.get_width() - 1)
	j = clampi(j, 0, _himg.get_height() - 1)
	var c := _himg.get_pixel(i, j)
	return hrange.x + (c.r8 * 256.0 + c.g8) / 65535.0 * (hrange.y - hrange.x)


func height_at(x: float, z: float) -> float:
	var tx := (x - rect.x) / rect.z * _himg.get_width() - 0.5
	var tz := (z - rect.y) / rect.w * _himg.get_height() - 0.5
	var i := floori(tx)
	var j := floori(tz)
	var fx := tx - i
	var fz := tz - j
	var h := lerpf(lerpf(_h_px(i, j), _h_px(i + 1, j), fx), lerpf(_h_px(i, j + 1), _h_px(i + 1, j + 1), fx), fz)
	if overlay.is_valid():
		var o: float = overlay.call(x, z)
		if not is_nan(o):
			h = maxf(h, o)
	return h


## ground kinds at a point: r forest, g water depth / 2, b rock, a path
func kinds_at(x: float, z: float) -> Color:
	var i := clampi(int((x - rect.x) / rect.z * _kimg.get_width()), 0, _kimg.get_width() - 1)
	var j := clampi(int((z - rect.y) / rect.w * _kimg.get_height()), 0, _kimg.get_height() - 1)
	return _kimg.get_pixel(i, j)


func normal_at(x: float, z: float) -> Vector3:
	var e := 2.0
	return Vector3(height_at(x - e, z) - height_at(x + e, z), 2.0 * e, height_at(x, z - e) - height_at(x, z + e)).normalized()
