extends SceneTree
## Video memory of one run before a camp, while it goes up, with it standing and after it is packed (xvfb, opengl3, --fixed-fps 60)
const LOOK := [290, 1000, 2000, 4700, 7600]
var main
var f := 0

func _initialize() -> void:
	seed(7)
	var o := {"t": "15.8", "at": "60,30", "zoom": "30", "hud": "1"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("at="):
			o["at"] = a.substr(3)
	RenderingServer.render_loop_enabled = false
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)

func _process(_d) -> bool:
	f += 1
	var r = main.rover
	if f == 10:
		var c: Vector3 = main.captain.position
		r.position = Vector3(c.x + 6, main.ground.height_at(c.x + 6, c.z - 9), c.z - 9)
		for n in r.crew:
			r.crew[n]["node"].global_position = c + Vector3(randf_range(-4, 4), 0, 2 + randf_range(-2, 2))
	if f == 300:
		r.set_camp(true)
	if f == 4800:
		r.set_camp(false)
	RenderingServer.render_loop_enabled = LOOK.any(func(k): return f > k - 40 and f <= k)      # no GPU here: only the frames before a reading are drawn
	if f in LOOK:
		print("MEM f %d phase %s vid %.1f tex %.1f" % [f, main.play.camp.phase, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])
		if f in [290, 4700]:
			var seen := {}
			_tex(root, seen)
			for k in seen:
				print("TEX %d %s" % [f, k])
	if f > LOOK[-1]:
		quit()
	return false

func _tex(n: Node, seen: Dictionary) -> void:
	for p in n.get_property_list():
		if p["type"] == TYPE_OBJECT:
			var v = n.get(p["name"])
			_add(v, seen)
			if v is ShaderMaterial and v.shader != null:
				for u in v.shader.get_shader_uniform_list():
					_add(v.get_shader_parameter(u["name"]), seen)
	for c in n.get_children():
		_tex(c, seen)

func _add(v, seen: Dictionary) -> void:
	if v is Texture2D and v.resource_path != "":
		seen["%s %dx%d" % [v.resource_path, v.get_width(), v.get_height()]] = true
