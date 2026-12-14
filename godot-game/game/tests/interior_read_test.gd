extends SceneTree
## Ship interior readability (Grigor 2026-12-14): deck pictures carry depth maps (so walls hide the captain and his
## ghost shows), floor lines at wall bases + doorway bars, every walkable doorway has an animated door that opens as
## he comes near and closes behind him. Run from the game folder:
##   godot --headless --fixed-fps 30 -s res://tests/interior_read_test.gd
var main
var f := 0
var fails := 0
var door
func ok(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
		fails += 1
func _initialize():
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	f += 1
	var it: Interior = main.interior
	if f == 3:
		for id in ["main", "up"]:
			ok(it._mats[id][0].get_shader_parameter("has_h") == true, "%s deck picture has its depth map" % id)
		ok(it.door_fx.size() == Interior.DOORS.size(), "every walkable doorway has a door (%d of %d)" % [it.door_fx.size(), Interior.DOORS.size()])
		var far := 0.0
		for d in it.door_fx:
			var best := 1e9
			for g in Interior.DOORS:
				best = minf(best, d["centre"].distance_to(Vector2(g[0], -g[1])))
			far = maxf(far, best)
		ok(far < 0.5, "door strips sit on their doorways (worst %.2f m)" % far)
		ok(it.lines.size() == 2 and it.lines_through.size() > 10, "floor lines built (%d rooms with outlines)" % it.lines_through.size())
		main.captain.place_ship(Interior.spot("corr_mid"))
		door = it.door_fx[0]
		for d in it.door_fx:
			if d["centre"].distance_to(main.captain.lp) < door["centre"].distance_to(main.captain.lp):
				door = d
	if f == 60:
		ok(door["state"] in ["opening", "open"], "the nearest door opens as he stands by it")
		ok(main.interior.lines_through.has("corridor") and main.interior.lines_through["corridor"].visible, "his own room's outline shows through walls")
		main.captain.place_ship(Interior.spot("chair_side"))
	if f == 160:
		ok(door["state"] in ["closing", "shut"], "it closes behind him")
		print("RESULT %s (%d fails)" % ["PASS" if fails == 0 else "FAIL", fails])
		quit(1 if fails else 0)
	return false
