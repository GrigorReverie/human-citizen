extends "res://tests/metal_shot.gd"
## Does every shadow card stamp only its picture's outline into the height picture, or a whole square? Run like metal_shot.gd.
## Each card set is drawn with and without; a set that stamps far more than its outline gets a second try in other ways.
var vp_img := {}

func _process(d):
	var r = super(d)
	if f == 131:
		_stamps()
		for t in ChipPictures._pictures(main.pieces, {}):
			if OS.get_cmdline_user_args().has("hurt=1") and t.resource_path.contains("nat_slabs"):        # (does the check see and mend one?)
				var i := t.get_image()
				i.fill(Color(0.5, 0, 0, 1))
				RenderingServer.texture_2d_update(t.get_rid(), i, 0)
			ChipPictures._look(t)
		print("STAMPS once more after looking at every picture, ", ChipPictures.says())
		_stamps()
	return r

func _grab(vp: SubViewport) -> Image:
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	RenderingServer.force_draw(false)
	return vp.get_texture().get_image()

## cells that the set changes: [changed, expected, cells in its squares]
func _count(mi: MultiMeshInstance3D, pic: Image, vp: SubViewport) -> Array:
	var hf = main.hf
	mi.visible = true
	var a := _grab(vp)
	mi.visible = false
	var b := _grab(vp)
	mi.visible = true
	var cell: float = hf.extent / hf.px
	var solid := 0
	for y in pic.get_height():
		for x in pic.get_width():
			solid += 1 if pic.get_pixel(x, y).a > 0.5 else 0
	var part := float(solid) / (pic.get_width() * pic.get_height())
	var n := 0
	var all := 0
	for i in mi.multimesh.instance_count:
		var t: Transform3D = mi.global_transform * mi.multimesh.get_instance_transform(i)
		var half := Vector2(t.basis.x.length(), t.basis.z.length()) * 0.5
		var c := Vector2(t.origin.x, t.origin.z)
		var p0: Vector2i = Vector2i(((c - half - hf.origin) / cell).ceil())
		var p1: Vector2i = Vector2i(((c + half - hf.origin) / cell).floor())
		if p0.x < 0 or p0.y < 0 or p1.x >= hf.px or p1.y >= hf.px:
			continue
		for y in range(p0.y, p1.y):
			for x in range(p0.x, p1.x):
				all += 1
				if a.get_pixel(x, y) != b.get_pixel(x, y):
					n += 1
	return [n, int(part * all), all]

func _stamps() -> void:
	var sets := 0
	var bad := 0
	var stack: Array = [main.pieces]
	while not stack.is_empty():
		var o: Node = stack.pop_back()
		stack.append_array(o.get_children())
		if not (o is MultiMeshInstance3D) or not (o.material_override is ShaderMaterial):
			continue
		var m: ShaderMaterial = o.material_override
		if not m.shader.resource_path.ends_with("ship_height.gdshader") or float(m.get_shader_parameter("bottom") if m.get_shader_parameter("bottom") != null else 0.0) > 0.5:
			continue
		if float(m.get_shader_parameter("paged")) > 0.5:
			continue
		var t: Texture2D = m.get_shader_parameter("hb")
		if t == null:
			continue
		var pic := MetalLook.picture(t.resource_path)
		if pic.is_compressed():
			pic.decompress()
		var c := _count(o, pic, main.hf.top_vp)
		if c[2] == 0:
			continue
		sets += 1
		var name := t.resource_path.get_file()
		if c[0] <= c[1] * 1.3 + 30:
			continue
		bad += 1
		print("STAMP %s: %d cells, should be %d, squares hold %d, %d in the set" % [name, c[0], c[1], c[2], o.multimesh.instance_count])
		if bad > 6:
			continue
		var say := []
		say.append("again %d" % _count(o, pic, main.hf.top_vp)[0])
		o.material_override = m.duplicate()
		say.append("new material %d" % _count(o, pic, main.hf.top_vp)[0])
		o.material_override.set_shader_parameter("hb", ImageTexture.create_from_image(pic))
		say.append("new picture %d" % _count(o, pic, main.hf.top_vp)[0])
		o.material_override = m
		var old: MultiMesh = o.multimesh
		o.multimesh = old.duplicate()
		say.append("new multimesh %d" % _count(o, pic, main.hf.top_vp)[0])
		o.multimesh = old
		say.append("custom %s" % old.get_instance_custom_data(0))
		for v in [["last step only", "if (t.a < 0.5) {\n\t\tdiscard;", "if (false) {\n\t\tdiscard;"], ["one discard", "if (up_pass != (bottom > 0.5)) {\n\t\tdiscard;", "if (false) {\n\t\tdiscard;"], ["textureLod", "texture(hb, uv)", "textureLod(hb, uv, 0.0)"]]:
			var sh := Shader.new()
			sh.code = m.shader.code.replace(v[1], v[2])
			if sh.code == m.shader.code:
				say.append(v[0] + " NOT FOUND")
				continue
			var m2: ShaderMaterial = m.duplicate()
			m2.shader = sh
			o.material_override = m2
			say.append("%s %d" % [v[0], _count(o, pic, main.hf.top_vp)[0]])
		o.material_override = m
		print("STAMP   ", ", ".join(say))
	print("STAMPS check while loading: ", ChipPictures.says())
	print("STAMPS %d sets looked at, %d stamp too much" % [sets, bad])
