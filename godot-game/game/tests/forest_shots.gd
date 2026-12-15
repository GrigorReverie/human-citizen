extends SceneTree
## Stills of Tarrow Vale: xvfb-run godot --rendering-driver opengl3 --path . -s res://tests/forest_shots.gd -- out=/tmp/a.png frames=60 go=ford zoom=40 wx=rain
## walk=dx,dz moves the captain at 1.5 m/s that way (prints); map=1 also writes a top-down layout map next to out
var main
var f := 0
var frames := 60
var out := "/tmp/shot.png"
var walk := Vector2.ZERO
var want_map := false
func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "frames": frames = int(kv[1])
		if kv.size() == 2 and kv[0] == "out": out = kv[1]
		if kv.size() == 2 and kv[0] == "map": want_map = kv[1] == "1"
		if kv.size() == 2 and kv[0] == "walk": walk = Vector2(float(kv[1].split(",")[0]), float(kv[1].split(",")[1])).normalized()
	main = load("res://forest.tscn").instantiate()
	root.add_child(main)
func _process(d):
	f += 1
	if walk != Vector2.ZERO and f > 5 and f < frames:
		var c = main.captain
		var p: Vector3 = c.global_position + Vector3(walk.x, 0, walk.y) * 1.5 * d
		p.y = main.place.height_at(p.x, p.z)
		c.global_position = p
		c.velocity = Vector3(walk.x, 0, walk.y) * 1.5
	if f == frames:
		var img = root.get_viewport().get_texture().get_image()
		img.save_png(out)
		print("saved ", out, " captain ", main.captain.global_position, " trees ", main.place.trees_placed, " fps ", Engine.get_frames_per_second(),
			" draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if want_map:
			_map(out.get_basename() + "_map.png")
		return true
	return false

## top-down layout: height shaded, water blue, snow white, forest green, rock grey, the pad and the spots marked
func _map(path: String) -> void:
	var pl: ForestValley = main.place
	var n := ForestValley.N
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for j in n:
		for i in n:
			var x := ForestValley.X0 + i * ForestValley.STEP
			var z := ForestValley.Z0 + j * ForestValley.STEP
			var h: float = pl.hm[j * n + i]
			var m: Color = pl.mk[j * n + i]
			var c := Color(0.55, 0.5, 0.38).lerp(Color(0.3, 0.45, 0.25), 1.0 - m.a)
			var wl: float = pl.water_level(x, z)
			if wl > h:
				c = Color(0.2, 0.4, 0.7).darkened(clampf((wl - h) / 3.0, 0.0, 0.6))
			if m.b > 0.5:
				c = Color(0.95, 0.95, 1.0)
			if pl.slope_at(x, z) > 42.0:
				c = c.lerp(Color(0.4, 0.4, 0.42), 0.7)
			var band := fposmod(h, 20.0) < 0.6
			if band:
				c = c.darkened(0.3)
			if maxf(absf(x), absf(z)) < 52.5:
				c = Color(0.7, 0.7, 0.7)
			img.set_pixel(i, j, c)
	img.save_png(path)
	print("map ", path)
