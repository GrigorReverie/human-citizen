extends SceneTree
## Pip: deep snow on the planet carves tracks (and the landed ship settles into it).
## xvfb-run godot --rendering-driver opengl3 --path . -s res://tests/snow_track_test.gd --fixed-fps 30 -- out=/tmp/snow.png
var main
var f := 0
var fails := 0
var o := {}
var start_pos := Vector3.ZERO

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2: o[kv[0]] = kv[1]
	var map := PlanetMap.new(7)
	var found := Vector2.ZERO
	var ok := false
	for r in range(40, 700, 20):
		for k in 16:
			var a := TAU * k / 16.0
			var p := Vector2(cos(a), sin(a)) * r * 1000.0
			var l := map.landing_near(p)
			if map.biome(l.x, l.y) == &"snow":
				found = l
				ok = true
				break
		if ok: break
	print("snow at km ", found, " ", ok)
	PlanetMain.next_anchor = found
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)

func check(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c: fails += 1

func _process(_d) -> bool:
	f += 1
	if f == 150:
		var cap = main.captain
		start_pos = cap.global_position
		var surf = main.fx.surface_at(start_pos)
		var dep = main.fx.snow_depth(start_pos)
		print("surface ", surf, " depth ", dep, " biome ", main.place.biome_at(start_pos.x, start_pos.z))
		check(surf == &"snow", "he starts on snow")
		check(dep >= 0.4 and dep <= 1.0, "snow depth between knee and waist (%.2f)" % dep)
		cap.go_to("world", Vector2(start_pos.x + 14.0, start_pos.z + 6.0), false)
	if f == 420:
		var moved = main.captain.global_position.distance_to(start_pos)
		print("moved ", moved, " holes ", main.fx.snow_holes, " ship sink ", main.flight.snow_sink, " phase ", main.flight.phase)
		check(moved > 4.0, "he walked through the snow")
		check(main.fx.snow_holes > 0, "his steps carved the snow")
		check(main.flight.snow_sink > 0.02 or main.fx.snow_depth(main.flight.ship.global_position) < 0.02, "the landed ship settled into the snow")
		var dm = main.fx.deform
		print("deform mats ", dm._mats.size(), " at captain ", dm.depth_at(main.captain.global_position), " at start ", dm.depth_at(start_pos), " origin ", dm.origin, " cap ", main.captain.global_position)
		main.rig._goal = 9.0
		main.rig.snap()
	if f == 430:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(o.get("out", "/tmp/snow.png"))
		print("snow_track_test: ", fails, " failed")
		quit()
	return false
