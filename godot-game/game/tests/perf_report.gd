extends SceneTree
## Performance report (Grigor 12-21 "is there a performance review at some point?"): stands the captain in a few
## places and prints frame time, draw calls, objects and video memory, then the biggest textures in memory.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --path . -s res://tests/perf_report.gd
var main
var f := 0
var spots := [["pad", Vector2(-12, 38)], ["halden", Vector2(100, -20)], ["forest", Vector2(1880, 150)],
	["wreck", Vector2(1060, -230)], ["creek", Vector2(140, 250)], ["farm", Vector2(119, 32)]]
var si := 0
var t0 := 0
var frames := 0
var rows: Array = []
var proc_sum := 0.0
var seq0 := 0
var bakes0 := 0

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var o := {"t": "16.5", "time_run": "0", "at": "-12,38", "hud": "0"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("opt="):
			var kv := a.substr(4).split(":")
			o[kv[0]] = kv[1]
		if a.begins_with("only="):
			var keep: Array = []
			for sp in spots:
				if a.substr(5).split(",").has(sp[0]):
					keep.append(sp)
			for id in a.substr(5).split(","):      # and the places out on the wide land
				if WideMap.PLACES.has(id):
					keep.append([id, WideMap.PLACES[id]["at"] + Vector2(3, 12)])
			spots = keep
	main.set_meta("opts", o)
	root.add_child(main)

func _go(p: Vector2) -> void:
	main.captain.global_position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)

func _process(_d):
	f += 1
	if OS.get_cmdline_user_args().has("uncap"):
		Engine.max_fps = 0
	if f == 5:
		_go(spots[0][1])
		Engine.max_fps = 0
	# each spot: 90 frames to settle (chunks, height field), then 60 frames measured
	var k := (f - 5) % 150
	if f > 5 and k == 90:
		t0 = Time.get_ticks_usec()
		frames = 0
		proc_sum = 0.0
		seq0 = main.hf._seq
		bakes0 = main.hf.mask_bakes
	if f > 5 and k > 90:
		frames += 1
		proc_sum += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	if f > 5 and k == 149:
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0 / maxf(frames, 1)
		var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var objs := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		var vm := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0
		var tm := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0
		var bm := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0
		var line := "SPOT %-7s %6.1f ms (scripts+process %5.1f ms)  draws %4d  objects %4d  vmem %5.0f MB (tex %4.0f, buf %4.0f)" % [spots[si][0], ms, proc_sum / maxf(frames, 1), draws, objs, vm, tm, bm]
		print(line + "  hf seq +%d bakes +%d mask_ok %s px %d" % [main.hf._seq - seq0, main.hf.mask_bakes - bakes0, str(main.hf._mask_ok), main.hf.px])
		si += 1
		if si < spots.size():
			_go(spots[si][1])
		else:
			_tex_report()
			quit(0)
	return false


var _seen := {}
var _texs: Array = []

func _add_tex(t, where: String) -> void:
	if t == null or not (t is Texture2D) or _seen.has(t.get_rid()):
		return
	_seen[t.get_rid()] = true
	var mip := 1.0
	if t is ImageTexture or t is CompressedTexture2D:
		var im: Image = t.get_image() if t is ImageTexture else null
		if im != null and im.has_mipmaps():
			mip = 1.33
		if t is CompressedTexture2D:
			mip = 1.33 if (t as CompressedTexture2D).get_image() != null and (t as CompressedTexture2D).get_image().has_mipmaps() else 1.0
	var mb: float = t.get_width() * t.get_height() * 4.0 * mip / 1048576.0
	_texs.append([mb, t.get_width(), t.get_height(), t.resource_path if t.resource_path != "" else where])

func _mat(m, where: String) -> void:
	if m is ShaderMaterial:
		for u in (m as ShaderMaterial).shader.get_shader_uniform_list():
			_add_tex(m.get_shader_parameter(u["name"]), where + ":" + u["name"])
	elif m is BaseMaterial3D:
		_add_tex(m.albedo_texture, where)

func _walk(n: Node) -> void:
	if n is GeometryInstance3D:
		_mat(n.material_override, n.name)
		if n is MeshInstance3D and n.mesh != null:
			for i in n.mesh.get_surface_count():
				_mat(n.get_active_material(i), n.name)
	if n is Sprite3D:
		_add_tex(n.texture, n.name)
	if n is CanvasItem and n.get("texture") != null:
		_add_tex(n.get("texture"), n.name)
	if n is GPUParticles3D or n is CPUParticles3D:
		pass
	for c in n.get_children():
		_walk(c)

func _tex_report() -> void:
	_walk(root)
	for g in ProjectSettings.get_property_list():
		var nm: String = g["name"]
		if nm.begins_with("shader_globals/"):
			var v = ProjectSettings.get_setting(nm)
			var key := nm.substr(15)
			var val = RenderingServer.global_shader_parameter_get(key)
			_add_tex(val, "global " + key)
	_texs.sort_custom(func(a, b): return a[0] > b[0])
	var tot := 0.0
	for e in _texs:
		tot += e[0]
	print("TEXTURES found %d, ~%.0f MB" % [_texs.size(), tot])
	for i in mini(40, _texs.size()):
		var e: Array = _texs[i]
		print("TEX %6.1f MB %5dx%-5d %s" % [e[0], e[1], e[2], e[3]])
