extends SceneTree
## The squad camp at many spots: does it stand in time everywhere? godot --headless --fixed-fps 60 --path . -s res://tests/camp_spots.gd -- at=0,30
var main
var f := 0

func _initialize() -> void:
	seed(int(OS.get_environment("SEED")))
	var o := {"t": "15.8", "at": "60,30", "hud": "1"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("at="):
			o["at"] = a.substr(3)
	RenderingServer.render_loop_enabled = false
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)

func _process(_d) -> bool:
	f += 1
	var r = main.rover
	var cp = main.play.camp
	if f == 10:
		var c: Vector3 = main.captain.position
		r.position = Vector3(c.x + 6, main.ground.height_at(c.x + 6, c.z - 9), c.z - 9)
		for n in r.crew:
			r.crew[n]["node"].global_position = c + Vector3(randf_range(-4, 4), 0, 2 + randf_range(-2, 2))
	if f == 60:
		r.set_camp(true)
	if f > 70 and cp.phase in ["set", ""] or f > 60 + 60 * 150:
		var at: Vector3 = main.captain.position
		print("SPOT %d,%d %s after %d s, big %s, pieces %d" % [at.x, at.z, {"set": "PASS stands", "": "no room"}.get(cp.phase, "FAIL not done"), (f - 60) / 60, cp.big(), cp.things.size()])
		quit()
	return false
