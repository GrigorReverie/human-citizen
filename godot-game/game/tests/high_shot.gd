extends SceneTree
## Still of the Brask high up: ring + read-outs at a readable size and the ship kept big enough to read.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/high_shot.gd -- start=air alt=2500 x=-60 z=60 hdg=150 speed=70 mode=flight auto=1 out=/tmp/high.png
var main
var f := 0
var out := "/tmp/high.png"
func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
func _process(_d) -> bool:
	f += 1
	if f == 60:
		# a course set the way the chart does it (PlanetChartView FLY THERE -> set_waypoint)
		main.set_waypoint(main.place.anchor + Vector2(60000, -40000))
	if f == 200:
		root.get_viewport().get_texture().get_image().save_png(out)
		print("HIGH SHOT arrow ", main.waypoint_local(), " cam ", main.rig.camera.size, " stand-in ", main.flight.fake_scale, " phase ", main.flight.phase, " ring alpha ", main.hud.ring.alpha)
		quit()
	return false
