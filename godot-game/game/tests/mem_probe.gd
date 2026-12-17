extends SceneTree
## memory probe: top textures after load, then scale toggling churn
var main
var f := 0
func _initialize():
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
func vm() -> String:
	return "vid=%.0fMB tex=%.0fMB buf=%.0fMB stat=%.0fMB" % [Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.0, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1048576.0, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)/1048576.0, Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0]
func _add(t, seen, where):
	if t is Texture2D and not seen.has(t.get_rid()):
		var mb: float = t.get_width() * t.get_height() * 4.0 / 1048576.0
		if t is ImageTexture or t is CompressedTexture2D or t is PortableCompressedTexture2D:
			pass
		seen[t.get_rid()] = [mb * (1.33 if t.has_mipmaps() else 1.0), "%dx%d %s %s (%s)" % [t.get_width(), t.get_height(), t.get_class(), t.resource_path, where]]
func _mat(m, seen, where):
	if m == null: return
	if m is ShaderMaterial and m.shader:
		for u in m.shader.get_shader_uniform_list():
			_add(m.get_shader_parameter(u["name"]), seen, where + ":" + u["name"])
	elif m is BaseMaterial3D:
		_add(m.albedo_texture, seen, where)
	if m.next_pass: _mat(m.next_pass, seen, where)
func _scan(n, seen):
	if n is GeometryInstance3D:
		_mat(n.material_override, seen, n.name)
		if n is MeshInstance3D and n.mesh:
			for i in n.mesh.get_surface_count():
				_mat(n.mesh.surface_get_material(i), seen, n.name)
				_mat(n.get_surface_override_material(i), seen, n.name)
		if n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
			for i in n.multimesh.mesh.get_surface_count():
				_mat(n.multimesh.mesh.surface_get_material(i), seen, n.name)
		if n is SpriteBase3D: _add(n.texture, seen, n.name)
	if n is CanvasItem:
		_mat(n.material, seen, n.name)
		if n.get("texture") != null: _add(n.texture, seen, n.name)
	for c in n.get_children(): _scan(c, seen)
func _process(_d):
	f += 1
	if OS.get_environment("AIR") != "":
		main.flight.stick = Vector2(0.15, -1.0)
		if f == 200: f = 199 if Time.get_ticks_msec() < 90000 else 200
	if f == 200:
		print("AFTER LOAD ", vm())
		var seen := {}
		_scan(root, seen)
		var lst := seen.values()
		lst.sort_custom(func(a, b): return a[0] > b[0])
		var tot := 0.0
		for e in lst: tot += e[0]
		print("textures: ", lst.size(), " total ~", tot, " MB (raw rgba estimate)")
		for i in mini(50, lst.size()):
			print("  %6.1f MB %s" % [lst[i][0], lst[i][1]])
	if OS.get_environment("AIR") != "" and f > 200: quit(); return false
	if f > 200 and f < 600:
		main.pixel.pix = [2, 3, 4][f % 3]
		main.pixel.auto = false
	if f == 600 or f == 400:
		print("AFTER %d scale switches " % (f - 200), vm())
	if f == 620:
		quit()
	return false
