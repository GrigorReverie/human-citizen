extends SceneTree
## stills for the nav round: out=<dir>
var main
var f := 0
var out := "/tmp/navshots"

func shot(n: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out, n])

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "17.2", "time_run": "0", "save": "0", "at": "-6,40", "fly": "1", "falt": "60", "move": "tap", "alt": "slider"})
	root.add_child(main)

func _process(_d):
	f += 1
	if f == 30:
		main.ctl.alt_set = 120.0
		if main.play and main.play.world:
			main.play.world.waypoint = Vector2(1080, -260)
	if f == 200:
		shot("1_slider_arrow")
		main.hud.open_ring("ship")
	if f == 215:
		shot("2_ship_ring")
		main.hud.close_ring()
		var fp: Vector3 = main._fly_focus.global_position
		main.ctl.goto = Vector3(fp.x + 90, main.ground.height_at(fp.x + 90, fp.z - 30), fp.z - 30)
	if f == 240:
		shot("3_tap_to_go_air")
		quit()
	return false
