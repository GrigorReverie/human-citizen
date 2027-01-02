extends SceneTree
## The squad stands on the floor he stands on, in both hand-made caves' raised parts (01-01: up on the ledge with him they
## were drawn 4 m lower, pale shapes in the rock). godot --headless --fixed-fps 30 --path . -s res://tests/play_cave_crew_test.gd [-- out=/tmp/x, drawn]
var main
var f := 0
var fails := 0
var out := ""
var sites := ["cave", "w_cave_root"]
var at := 0
var c := Vector2.ZERO

func ok(k: bool, what: String) -> void:
	print(("PASS " if k else "FAIL ") + what)
	if not k:
		fails += 1

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
			DirAccess.make_dir_recursive_absolute(out)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "14", "at": "430.6,-63", "zoom": "12", "hud": "0"})
	root.add_child(main)

func _process(_d) -> bool:
	f += 1
	if f < 40:
		return false
	var cv = main.play.cave
	var k := f - 40
	if k == 0:
		cv.go_site(sites[at])
		main.captain.position = Vector3(CaveSite.at.x - 3.0, 0, CaveSite.at.y + 5.0)
	if k == 30:
		var d: Dictionary = cv.deep.drop_info()
		c = d["mid"] + d["up"] * 0.9
		main.scatter.below = true
		main.captain.position = Vector3(c.x, cv._floor(c.x, c.y), c.y)
		var i := 0
		for n in ["Rook", "Kaia", "Odile"]:
			main.play.crew.orders[n] = "hold"
			main.rover.crew[n]["state"] = "order"
			main.rover.crew[n]["node"].visible = true
			var p: Vector2 = c + d["up"] * (0.8 + 0.8 * i)
			main.rover.crew[n]["node"].global_position = Vector3(p.x, 0, p.y)
			main.play.crew._hold_at[n] = Vector3(p.x, 0, p.y)
			i += 1
	if k == 90:
		var low: float = cv._floor(cv.deep.drop_info()["mid"].x - cv.deep.drop_info()["up"].x * 1.5, cv.deep.drop_info()["mid"].y - cv.deep.drop_info()["up"].y * 1.5)
		ok(main.captain.position.y - low > 3.0, "%s: he is %.1f m up on the ledge" % [sites[at], main.captain.position.y - low])
		for n in ["Rook", "Kaia", "Odile"]:
			var p: Vector3 = main.rover.crew[n]["node"].global_position
			ok(Vector2(p.x, p.z).distance_to(c) < 5.0 and absf(p.y - cv._floor(p.x, p.z)) < 0.1 and p.y - low > 2.5, "%s stands on it too, %.1f m up" % [n, p.y - low])
		if out != "":
			root.get_texture().get_image().save_png("%s/%s.png" % [out, sites[at]])
		at += 1
		f = 39
		if at >= sites.size():
			print("DONE fails=%d" % fails)
			quit(fails)
			return true
	return false
