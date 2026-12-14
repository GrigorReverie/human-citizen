extends SceneTree
## Moving lights at night (greybox night colours forced just before each draw, since Halden's weather owns the sky):
## xvfb-run -a godot --rendering-driver opengl3 --resolution 780x1000 --path . -s res://tests/lamp_shots.gd -- \
##     out=/tmp/a.png [face=x,z] [at=x,z] [zoom=26] [start=air alt=20 ...] [frames=50]
## Prints the lamps in use, so it doubles as a check that the flashlight / landing lights switch on.
var main
var f := 0
var frames := 50
var out := "/tmp/lamp.png"
var face := Vector2.ZERO
var box := Vector2(INF, INF)     # box=x,z: a 1 x 2.5 x 1 m crate there (in the height buffer) to check lamp shadows


func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() != 2:
			continue
		if kv[0] == "frames": frames = int(kv[1])
		if kv[0] == "out": out = kv[1]
		if kv[0] == "box": box = Vector2(float(kv[1].split(",")[0]), float(kv[1].split(",")[1]))
		if kv[0] == "face": face = Vector2(float(kv[1].split(",")[0]), float(kv[1].split(",")[1])).normalized()
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
	RenderingServer.frame_pre_draw.connect(_night)


func _night():
	main.night = 1.0
	RenderingServer.global_shader_parameter_set("sun_color", Color(0.2, 0.25, 0.4))
	RenderingServer.global_shader_parameter_set("sky_color", Color(0.1, 0.12, 0.22))
	RenderingServer.global_shader_parameter_set("shade_color", Color(0.06, 0.07, 0.14))
	RenderingServer.global_shader_parameter_set("bounce_color", Color(0.07, 0.06, 0.08))


func _process(_d):
	f += 1
	main.night = 1.0
	if f == 3 and box.x != INF:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.0, 2.5, 1.0)
		mi.mesh = bm
		main.add_child(mi)
		mi.global_position = Vector3(box.x, main.ground_height(box.x, box.y) + 1.25, box.y)
		main.hf.add_caster(mi)
		main.hf.mark_dirty()
	if face != Vector2.ZERO:
		main.captain.facing = face
	if f == frames:
		var img = root.get_viewport().get_texture().get_image()
		img.save_png(out)
		print("saved ", out, " lamps ", main.lights.used, " torch ", main.lights.torch.on, " landing ", main.lights.landing[0].on, " ship ", main.ship.global_position, " captain ", main.captain.global_position)
		return true
	return false
