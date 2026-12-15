extends SceneTree
## Close stills of the parked T-20: xvfb-run godot --rendering-driver opengl3 --resolution 1000x700 -s res://tests/t20_shots.gd -- out=/tmp/t.png zoom=24 frames=40
var main
var f := 0
var opts := {}
func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2:
			opts[kv[0]] = kv[1]
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
func _process(d):
	f += 1
	if f == 3:
		main.rig._goal = float(opts.get("zoom", "24"))
		main.rig.target = main.t20
		main.rig.snap()
	if f == 5 and opts.has("cap"):       # captain at the T-20's local Blender x,y (floor or ground)
		var xy = opts["cap"].split(",")
		var z := float(opts.get("capz", "0"))
		main.captain.place_world(main.t20.global_transform * Vector3(float(xy[0]), z, -float(xy[1])))
	if f == int(opts.get("frames", "40")):
		root.get_viewport().get_texture().get_image().save_png(opts.get("out", "/tmp/t.png"))
		return true
	return false
