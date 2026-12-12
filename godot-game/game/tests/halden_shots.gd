extends SceneTree
## Stills of the Halden demo: xvfb-run godot --rendering-driver opengl3 --path . -s res://tests/halden_shots.gd -- out=/tmp/a.png frames=60 wx=storm at=-30,64 zoom=30 stance=1
var main
var f := 0
var frames := 60
var out := "/tmp/shot.png"
func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "frames": frames = int(kv[1])
		if kv.size() == 2 and kv[0] == "out": out = kv[1]
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
func _process(d):
	f += 1
	if f == frames:
		var img = root.get_viewport().get_texture().get_image()
		img.save_png(out)
		print("saved ", out, " ", img.get_size(), " captain ", main.captain.global_position, " cover ", main.cover_now, " wx ", main.weather.readout())
		return true
	return false
