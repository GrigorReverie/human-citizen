extends SceneTree
## Still of the captain hidden behind the nearest tree (ghost check, 2026-12-18).
## xvfb-run godot --rendering-driver opengl3 --path . -s res://tests/ghost_shot.gd -- out=/tmp/g.png
var main
var f := 0
var out := "/tmp/ghost.png"
func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "out": out = kv[1]
	main = load("res://forest.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	f += 1
	if f == 30 or f == 31:
		var cap = main.captain
		var cam: Camera3D = main.rig.camera
		var back := Vector3(-cam.global_transform.basis.z.x, 0, -cam.global_transform.basis.z.z).normalized()
		var best = null
		var bd := 1e9
		for t in main.place.tree_log:
			var tp: Vector3 = t[1]
			var d := tp.distance_to(cap.global_position)
			if d < bd and d > 3.0:
				bd = d
				best = tp
		var p: Vector3 = best + back * 4.0
		p.y = main.place.height_at(p.x, p.z)
		cap.global_position = p
	if f == 90:
		root.get_viewport().get_texture().get_image().save_png(out)
		print("saved ", out)
		quit()
	return false
