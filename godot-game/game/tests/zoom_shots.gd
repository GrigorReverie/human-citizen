extends SceneTree
## Stills and video memory of a place at several zooms: one launch, one place after the other.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 786x1704 --fixed-fps 60 --path . -s res://tests/zoom_shots.gd --
##   fly=58 (from the ship, that many metres up; the view is then the ship's own unless zoom is over 0)
##   out=/tmp/z shots=name:x:z:zoom[:hour];... (x = @forest: out in that land of the planet, z = metres to the right of where he lands) [opts=k:v;k:v] [tex=1] (tex=1: the largest pictures held in video memory)
var out := "/tmp/z"
var shots: Array = []
var o := {"time_run": "0", "save": "0", "hud": "0", "fps": "0", "readout": "0", "welcome": "0", "wx": "0"}
var tex := false
var fly := 0.0
var i := 0
var f := 0
var main
var here := ""
var went := false
var spot := Vector3.ZERO


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("shots="):
			shots = Array(a.substr(6).split(";"))
		elif a.begins_with("opts="):
			for kv in a.substr(5).split(";"):
				o[kv.get_slice(":", 0)] = kv.get_slice(":", 1).replace("|", ";")
		elif a.begins_with("fly="):
			fly = float(a.substr(4))
		elif a == "tex=1":
			tex = true
	DirAccess.make_dir_recursive_absolute(out)
	seed(7)
	var s: PackedStringArray = shots[0].split(":")
	o.merge({"at": "%s,%s" % [s[1], s[2]] if s[1][0] != "@" else "-25,40", "zoom": s[3], "t": s[4] if s.size() > 4 else "16.5"}, true)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)


func _process(_d) -> bool:
	f += 1
	RenderingServer.render_loop_enabled = f < 6 or f > 285 or (f > 60 and f % 12 < 3)      # (settling is not drawn; needs --fixed-fps)
	if f == 290:
		main.hf.mark_dirty()
	var sh: PackedStringArray = shots[i].split(":")
	if f == 4 and sh[1][0] == "@":
		if here != sh[1]:
			here = sh[1]
			for e in main.planet_jump.spots() if main.get("planet_jump") != null else main.jump_spots():
				if e["id"] == here.substr(1):
					print("JUMP ", here, " ", main.jump_to(e["ll"]))
			went = true
		main.rig._goal = float(sh[3])
	if went and f == 100:
		went = false
		spot = main.captain.position
	if f == 110 and sh[1][0] == "@":
		var to := Vector3(spot.x + float(sh[2]), 0, spot.z - float(sh[2]))
		to.y = main.ground.height_at(to.x, to.z)
		main.captain.position = to
	if fly > 0.0 and f == 120:
		if main.ship == null:
			main._ship_at = main.captain.position
			main.opts["falt"] = str(fly)
			main._take_off(true)
		main.core.pos = Vector2(main.captain.position.x, main.captain.position.z)
		main.core.y = main.ground.height_at(main.core.pos.x, main.core.pos.y) + fly
		if float(sh[3]) > 0.0:
			main.rig._goal = float(sh[3])
	if f == 4 and i > 0 and sh[1][0] != "@":
		var s: PackedStringArray = sh
		main.captain.position = Vector3(float(s[1]), main.captain.position.y, float(s[2]))
		main.rig._goal = float(s[3])
	if f == 345:
		var n: String = shots[i].get_slice(":", 0)
		root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
		print("SHOT %s view %.1f m, world %s, %.1f MB video, %d draws, at %s" % [n, main.rig.camera.size, main.pixel.low_size(), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), main.captain.position])
		if main.get("zoom_detail") != null:
			print("  fine %s %.2f, close %.0f, pictures held %s" % [main.zoom_detail.on, main.zoom_detail.k, main.pieces.close_r, main.pieces._atlas_on.keys().filter(func(a): return main.pieces._atlas_on[a])])
		if tex:
			_textures()
		i += 1
		f = 0
		if i >= shots.size():
			quit()
	return false


func _textures() -> void:
	# (the engine has no list to ask: every picture a drawn thing's material holds, plus the windows drawn into)
	var seen := {}
	var ask := func(m) -> void:
		if m is ShaderMaterial and m.shader != null:
			for u in m.shader.get_shader_uniform_list():
				var v = m.get_shader_parameter(u["name"])
				if v is Texture2D and v.get_width() > 0 and not (v is ViewportTexture):
					seen[v] = "%s.%s" % [m.shader.resource_path.get_file(), u["name"]]
	for m in main.pieces.mats.values():
		ask.call(m)
	var todo: Array = [root]
	var vps := 0.0
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		todo.append_array(n.get_children())
		if n is GeometryInstance3D:
			ask.call(n.material_override)
			if n is MeshInstance3D and n.mesh != null:
				for k in n.mesh.get_surface_count():
					ask.call(n.get_active_material(k))
		elif n is CanvasItem:
			ask.call(n.material)
		if n is SubViewport:
			print("  window %s %s hdr %s" % [n.get_path(), n.size, n.use_hdr_2d])
	var rows: Array = []
	var sum := 0.0
	for v in seen:
		var im: Image = v.get_image()
		if im == null:
			continue
		var mb := im.get_data_size() / 1048576.0
		sum += mb
		rows.append([mb, "%s %s mip %s %s  <- %s" % [im.get_size(), im.get_format(), im.has_mipmaps(), v.resource_path, seen[v]]])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	print("TEX %.1f MB in %d pictures" % [sum, rows.size()])
	for r in rows.slice(0, 40):
		print("  %6.2f  %s" % r)
