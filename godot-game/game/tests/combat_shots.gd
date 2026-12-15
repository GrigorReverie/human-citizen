extends SceneTree
## Stills of the status pop-out, view cones and a fight:
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 786x1704 -s res://tests/combat_shots.gd -- dpr=2 safe=59,0,34,0 out=/tmp/c.png shot=menu|cones|fight
var main
var f := 0
var out := "/tmp/c.png"
var opts := {}
var shot := "cones"
var h: Watcher


func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2:
			opts[kv[0]] = kv[1]
	out = opts.get("out", out)
	shot = opts.get("shot", shot)
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func _process(_d) -> bool:
	f += 1
	if f == 60:
		main.people.join_squad(main.people.by_id["rook"])
		main.people.join_squad(main.people.by_id["kaia"])
		var c: Vector3 = main.captain.global_position
		main.people.by_id["rook"].place("world", Vector2(c.x + 4, c.z + 3))
		main.people.by_id["kaia"].place("world", Vector2(c.x + 4, c.z - 3))
		main.people.by_id["rook"].roe = "will"
		main.set_status("sneak" if shot == "cones" else "combat")
		main.combat.place_hostile(c.x + 16, c.z + 1)
		h = main.combat.hostiles[0]
		h.rotation.y = atan2(-1.0, 0.0)
		main.rig.camera.size = 40.0
	if f == 70 and shot == "menu":
		main.hud.open_status()
	if f == 70 and shot == "fight":
		h.notice = 1.3
	var at := 100 if shot != "fight" else 112
	if f == at:
		var img = root.get_viewport().get_texture().get_image()
		img.save_png(out)
		print("saved ", out)
		return true
	return false
