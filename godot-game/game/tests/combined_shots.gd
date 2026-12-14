extends SceneTree
## Stills of the combined slice (Halden + Brask + T-20 + pond), phone sized:
## xvfb-run godot --rendering-driver opengl3 --resolution 786x1704 -s res://tests/combined_shots.gd -- out=/tmp/a.png dpr=2 safe=59,0,34,0
##   lp=x,y (aboard, Blender deck coords)  menu=1 (MENU open)  t20=board|fly (in the T-20 seat / flying it)  start=deck|hold  at=x,z  frames=N  zoom=N
var main
var f := 0
var frames := 90
var out := "/tmp/shot.png"
var opts := {}
func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2:
			opts[kv[0]] = kv[1]
	frames = int(opts.get("frames", "90"))
	out = opts.get("out", out)
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
func _process(d):
	f += 1
	if f == 3:
		if opts.has("zoom"):
			main.rig._goal = float(opts["zoom"])
			main.rig.snap()
		if opts.has("t20"):
			main.go_to_t20()
			main.hud.press("t20_board")
			if opts["t20"] == "fly":
				main.hud.press("t20_up")
		if opts.has("menu"):
			main.ui.show_panel(true)
		if opts.has("lp"):          # aboard at Blender x,y (interior spot)
			var xy = opts["lp"].split(",")
			main.captain.place_ship(Vector2(float(xy[0]), -float(xy[1])))
		if opts.has("walkto"):
			main.captain.walk_to(Interior.spot(opts["walkto"]))
	if opts.get("t20", "") == "fly" and f > 3:
		main.t20.up = f < 50
		main.touch.stick = Vector2(0.8, -0.3) if f > 120 else Vector2.ZERO
	if f == frames:
		var img = root.get_viewport().get_texture().get_image()
		img.save_png(out)
		print("saved ", out, " ", img.get_size(), " cap ", main.captain.global_position, " mode ", main.captain.mode)
		return true
	return false
