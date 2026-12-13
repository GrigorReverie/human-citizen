extends SceneTree
## Stills of the Halden demo: xvfb-run godot --rendering-driver opengl3 --path . -s res://tests/halden_shots.gd -- out=/tmp/a.png frames=60 wx=storm at=-30,64 zoom=30 stance=1
var main
var f := 0
var frames := 60
var out := "/tmp/shot.png"
var walk := Vector2.ZERO          # walk=dx,dz: move the captain at 1.5 m/s that way (prints + dust)
func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "frames": frames = int(kv[1])
		if kv.size() == 2 and kv[0] == "out": out = kv[1]
		if kv.size() == 2 and kv[0] == "walk": walk = Vector2(float(kv[1].split(",")[0]), float(kv[1].split(",")[1])).normalized()
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
func _process(d):
	f += 1
	if walk != Vector2.ZERO and f > 5 and f < frames:
		var c = main.captain
		var p: Vector3 = c.global_position + Vector3(walk.x, 0, walk.y) * 1.5 * d
		p.y = main.place.height_at(p.x, p.z)
		c.global_position = p
		c.velocity = Vector3(walk.x, 0, walk.y) * 1.5
		c.rotation.y = atan2(-walk.x, -walk.y)
	if f == frames:
		var img = root.get_viewport().get_texture().get_image()
		img.save_png(out)
		print("saved ", out, " hf ", main.hf.origin, " ", main.hf.extent, " mask ", main.hf._mask_wait, " ", img.get_size(), " captain ", main.captain.global_position, " cover ", main.cover_now, " wx ", main.weather.readout())
		return true
	return false
