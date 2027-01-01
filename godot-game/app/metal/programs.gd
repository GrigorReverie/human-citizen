extends SceneTree
## Draws something with every drawing program of the game once, so that the renderer in use says what it can't take.
## xvfb-run -a godot --rendering-method mobile --rendering-driver vulkan --path GAME -s res://tests/metal_programs.gd
var f := 0
var n := 0


func _look(dir: String, out: Array) -> void:
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			_look(dir.path_join(d), out)
	for x in DirAccess.get_files_at(dir):
		if x.ends_with(".gdshader"):
			out.append(dir.path_join(x))


func _initialize() -> void:
	var all := []
	_look("res://", all)
	all.sort()
	var cam := Camera3D.new()
	cam.position.z = 5
	root.add_child(cam)
	var two := CanvasLayer.new()
	root.add_child(two)
	for p in all:
		var s: Shader = load(p)
		var m := ShaderMaterial.new()
		m.shader = s
		n += 1
		match s.get_mode():
			Shader.MODE_CANVAS_ITEM:
				var r := ColorRect.new()
				r.size = Vector2(8, 8)
				r.material = m
				two.add_child(r)
			Shader.MODE_SPATIAL:
				var i := MeshInstance3D.new()
				i.mesh = QuadMesh.new()
				i.material_override = m
				i.custom_aabb = AABB(Vector3.ONE * -50, Vector3.ONE * 100)
				i.extra_cull_margin = 1000
				root.add_child(i)
			_:
				print("PROGRAM of another kind: ", p)


func _process(_d: float) -> bool:
	f += 1
	if f == 6:
		print("PROGRAMS drawn: ", n, ", by ", RenderingServer.get_current_rendering_method())
		quit()
	return false
