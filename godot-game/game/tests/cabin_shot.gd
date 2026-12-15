extends SceneTree
## Still inside the T-20: floating line icons over the cabin spots.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 -s res://tests/cabin_shot.gd -- out=/tmp/c.png
var main
var f := 0
var out := "/tmp/cabin.png"


func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "out":
			out = kv[1]
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func _process(_d) -> bool:
	f += 1
	if f == 30:
		main.captain.global_position = main.t20.spot_world(Vector2(2.0, 0.0)) + Vector3(0, 0.1, 0)
	if f == 90:
		root.get_viewport().get_texture().get_image().save_png(out)
		quit()
	return false
