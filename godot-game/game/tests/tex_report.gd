extends SceneTree
## Stability: which textures are alive in the pixel valley (by size), to find video memory to cut.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --path . -s res://tests/tex_report.gd [-- opts=k:v,...]
var main
var f := 0
var seen := {}

func _initialize():
	var o := {"t": "15", "time_run": "0", "save": "0"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("opts="):
			for kv in a.substr(5).split(","):
				var p := kv.split(":")
				o[p[0]] = p[1].replace(";", ",")
	if o.get("x_atlas", "") == "0":
		root.positional_shadow_atlas_size = 0
		RenderingServer.directional_shadow_atlas_set_size(256, false)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)

func _tex(t, where: String) -> void:
	if t is Texture2D and not seen.has(t):
		seen[t] = where

func _mat(m, where: String) -> void:
	if m is ShaderMaterial and m.shader:
		for u in m.shader.get_shader_uniform_list():
			_tex(m.get_shader_parameter(u["name"]), where + ":" + u["name"])
	elif m is StandardMaterial3D:
		_tex(m.albedo_texture, where)

func _walk(n: Node) -> void:
	if n is GeometryInstance3D:
		_mat(n.material_override, n.name)
		if n is MeshInstance3D and n.mesh:
			for s in n.mesh.get_surface_count():
				_mat(n.get_surface_override_material(s), n.name)
				_mat(n.mesh.surface_get_material(s), n.name)
	if n is CanvasItem:
		_mat(n.material, n.name)
		if n.get("texture") is Texture2D:
			_tex(n.get("texture"), n.name)
	if n is SubViewport:
		print("VIEWPORT %s %s 3d=%s hdr=%s msaa=%d upd=%d scale3d=%.2f" % [n.get_path(), n.size, not n.disable_3d, n.use_hdr_2d, n.msaa_3d, n.render_target_update_mode, n.scaling_3d_scale])
	if n is Sprite3D:
		_tex(n.texture, n.name)
	for c in n.get_children():
		_walk(c)

func _process(_d):
	f += 1
	if f == 100 and main.get_meta("opts").get("x_vp", "") != "":
		var rs := RenderingServer
		print("before %.0f" % (rs.get_rendering_info(rs.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0))
		var w: String = main.get_meta("opts")["x_vp"]
		for v in main.hf.find_children("*", "SubViewport", true, false):
			if w == "all" or (w == "soft" and v == main.hf.soft_vp) or (w == "mask" and v == main.hf.mask_vp):
				v.size = Vector2i(16, 16)
	if f == 120:
		if main.get_meta("opts").get("x_soft", "") == "0":
			pass
		print("ROOT %s scale3d %.2f mode %d" % [root.size, root.scaling_3d_scale, root.scaling_3d_mode])
		_walk(root)
		var rows := []
		var tot := 0.0
		for t in seen:
			var w: int = t.get_width()
			var h: int = t.get_height()
			var mb := w * h * 4 / 1048576.0
			tot += mb
			rows.append([mb, "%dx%d %s %s" % [w, h, t.resource_path.get_file() if t.resource_path != "" else t.get_class(), seen[t]]])
		rows.sort_custom(func(a, b): return a[0] > b[0])
		for r in rows.slice(0, 400):
			print("%.1f MB  %s" % r)
		var rs := RenderingServer
		print("TOTAL found %.0f MB (RGBA8, no mips) in %d textures; engine says tex %.0f MB vmem %.0f MB" % [tot, rows.size(),
			rs.get_rendering_info(rs.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0, rs.get_rendering_info(rs.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0])
		quit()
	return false
