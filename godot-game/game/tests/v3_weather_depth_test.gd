extends SceneTree
## No shader of the game may read the depth picture: on the iPhone it keeps old pixels, drawn as lines stuck to the
## screen (pixel/fx/scene_point.gdshaderinc has the story). And the weather passes still compile without it.
## godot --headless --path . -s res://tests/v3_weather_depth_test.gd

func _initialize():
	var bad := []
	var n := [0]
	_scan("res://pixel", bad, n)
	print("PASS" if n[0] > 20 and bad.is_empty() else "FAIL", "  no shader reads the depth picture (", n[0], " looked at) ", bad)
	for f in ["storm_tint", "storm_dust", "rain_tint", "rain_fall", "fog"]:
		var u := (load("res://pixel/fx/%s.gdshader" % f) as Shader).get_shader_uniform_list().map(func(e): return e["name"])
		print("PASS" if "folk" in u and not "depth_tex" in u else "FAIL", "  ", f, " gets who stands where, no depth picture")
	print("DONE")
	quit()


func _scan(dir: String, bad: Array, n: Array) -> void:
	for d in DirAccess.get_directories_at(dir):
		_scan(dir + "/" + d, bad, n)
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gdshader") or f.ends_with(".gdshaderinc") or f.ends_with(".gd"):
			n[0] += 1
			for l in FileAccess.get_file_as_string(dir + "/" + f).split("\n"):
				var code: String = l.get_slice("//", 0).get_slice("#", 0) if not l.begins_with("#") else l
				if "hint_depth_texture" in code or "DEPTH_TEXTURE" in code:
					bad.append(f)
