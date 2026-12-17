extends SceneTree
## stills: godot --rendering-driver opengl3 --resolution 393x852 -s res://tests/far_shot.gd -- start=air alt=8 speed=0 mode=hover x=38000 out=/tmp/far.png
var main
var f := 0
var o := {}
func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2: o[kv[0]] = kv[1]
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	f += 1
	if f == 300:
		root.get_texture().get_image().save_png(o.get("out", "/tmp/far.png"))
		print("saved fine=", main.place.loaded_fine, " mid=", main.place.loaded_mid)
		quit()
	return false
