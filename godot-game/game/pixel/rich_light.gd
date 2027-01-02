class_name RichLight
extends Node3D
## Richer light (on since 01-01, link rich=0 = off; parts: richwin, richcone, richbloom = 0 switches one off). Three cheap layers drawn in the low-res
## picture, so their edges are art pixels too: lit windows thrown on the ground, lit air under the street lamps, and one pass
## that lets bright things bloom and warms the air by day. Window places: blender/pixel_town (T.window), [x, y, z, w, h, face].
const WINS := "res://pixel/rich_windows.json"
const WARM := [Color(1.0, 0.66, 0.34), Color(1.0, 0.74, 0.46), Color(1.0, 0.58, 0.27)]
var main: Node
var on := true          # off for a moment while the Speed check times the look before
var _win: MeshInstance3D
var _cone: MultiMeshInstance3D
var _bloom: MeshInstance3D
var _mats: Array = []


func setup(m: Node, o: Dictionary) -> void:
	main = m
	var t0 := Time.get_ticks_msec()
	if o.get("richwin", "1") != "0":
		_windows()
	if o.get("richcone", "1") != "0":
		_cones()
	if o.get("richbloom", "1") != "0":
		_bloom_quad()
	print("RICH layers %d ms" % (Time.get_ticks_msec() - t0))


func _mat(path: String, prio: int) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load(path)
	sm.render_priority = prio
	_mats.append(sm)
	return sm


func _windows() -> void:
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WINS))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for e in HaldenRecipe.PARTS["town"]:
		for w in book.get(e[0], []):
			var south: bool = w[5] == "S"
			var out := Vector2(0, 1) if south else Vector2(-1, 0)
			var side := Vector2(1, 0) if south else Vector2(0, 1)
			var at := Vector2(float(e[1]) + w[0], float(e[2]) - w[1])
			var high := clampf((float(w[2]) - 1.0) / 4.0, 0.0, 1.5)          # a window upstairs throws its light farther and weaker
			var reach := 3.6 + 3.2 * high
			var near := 0.1 + 1.6 * high
			var c: Color = WARM[int(abs(w[0] * 7.0 + e[1])) % 3]
			c.a = (1.0 - 0.45 * minf(high, 1.0)) * (0.8 + 0.2 * fmod(absf(w[0] * 3.7 + w[1]), 1.0))
			var half0 := float(w[3]) * 0.5 + 0.10
			var half1 := half0 + reach * 0.42
			for i in 5:
				var a := [i / 5.0, (i + 1) / 5.0]
				var q := []
				for v in a:
					for s in [-1.0, 1.0]:
						var p: Vector2 = at + out * (near + reach * v) + side * s * lerpf(half0, half1, v)
						q.append([Vector3(p.x, main.ground.height_at(p.x, p.y) + 0.05, p.y), Vector2(s, v)])
				for k in [0, 1, 2, 1, 3, 2]:
					st.set_color(c)
					st.set_uv(q[k][1])
					st.add_vertex(q[k][0])
			n += 1
	_win = MeshInstance3D.new()
	_win.mesh = st.commit()
	_win.material_override = _mat("res://pixel/rich_window.gdshader", 1)
	_win.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_win)
	print("RICH windows ", n)


func _cones() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = q
	var at := []
	for l in main._glow_fixed:
		if l.size() > 5 and l[5] and l[0].y - main.ground.height_at(l[0].x, l[0].z) > 3.5:
			at.append(l)
	mm.instance_count = at.size()
	for i in at.size():
		var p: Vector3 = at[i][0]
		var h: float = maxf(p.y - main.ground.height_at(p.x, p.z), 1.5)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(h * 1.7, h, 1.0)), p))
		mm.set_instance_color(i, at[i][1])
	_cone = MultiMeshInstance3D.new()
	_cone.multimesh = mm
	_cone.material_override = _mat("res://pixel/rich_cone.gdshader", 2)
	_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cone.extra_cull_margin = 20.0
	add_child(_cone)
	print("RICH cones ", at.size())


func _bloom_quad() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_bloom = MeshInstance3D.new()
	_bloom.mesh = q
	# In a browser (OpenGL) Godot binds the screen's picture once, to picture place 16 - 6 = 10 on a phone or a Mac, and any
	# see-through thing with 11 or more pictures takes that place: drawn after those, the glow read an animal's sheet and laid
	# it over the whole night (Mac, 01-02; the cloud has 32 places and never shows it). So there it is drawn before them all
	var gl := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	_bloom.material_override = _mat("res://pixel/rich_bloom.gdshader", -21 if gl else 126)
	_bloom.extra_cull_margin = 16000.0
	_bloom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.rig.camera.add_child(_bloom)
	_bloom.position = Vector3(0, 0, -20)


func tick(lit: float, night: float) -> void:
	RenderingServer.global_shader_parameter_set("px_rich", Vector4(1.0 if on else 0.0, night, 0.0, 0.0))
	for m in _mats:
		m.set_shader_parameter("lit", clampf(lit * 1.15 - 0.10, 0.0, 1.0))
		m.set_shader_parameter("night", night)
	if _win:
		_win.visible = lit > 0.1
	if _cone:
		_cone.visible = lit > 0.1
