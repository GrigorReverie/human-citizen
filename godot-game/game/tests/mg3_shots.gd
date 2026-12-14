extends SceneTree
## Stills of the half-sheet mobiGlas + Tactics (UI round 3):
## xvfb-run godot --rendering-driver opengl3 --resolution 786x1704 -s res://tests/mg3_shots.gd -- out=/tmp/a.png \
##     dpr=2 safe=59,0,34,0 squad=rook,kaia shot=you|comms|map|jobs|ship|tac|tacplay
var main
var f := 0
var out := "/tmp/shot.png"
var opts := {}
var shot := "you"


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
	if f == 90:
		if shot in ["you", "comms", "map", "jobs", "ship"]:
			main.vitals.water = 0.25
			main.mobiglas.open(shot)
			if shot == "comms":
				main.people.do(main.people.by_id["kaia"], "report")
		else:
			plan()
	if f == 96 and shot == "comms":
		var cm = main.mobiglas.apps["comms"]
		cm._pick(main.people.by_id["rook"])
	if f == 96 and shot == "map":
		var mp = main.mobiglas.apps["map"]
		mp.tap_spot(Vector2(main.captain.global_position.x + 18, main.captain.global_position.z - 10))
	if f == 100 and shot == "tacplay":
		main.tactics.go()
	if f == (150 if shot == "tacplay" else 116):
		var img = root.get_viewport().get_texture().get_image()
		img.save_png(out)
		print("saved ", out)
		return true
	return false


func plan() -> void:
	var t: Tactics = main.tactics
	t.open()
	var c: Vector2 = SquadIntel.flat(main.captain.global_position)
	# Rook: two waypoints then cover; Kaia: overwatch toward the nearest watcher; you: a move
	t.select(1)
	t.mode = "move"
	t.units[1]["steps"].append({"k": "move", "p": c + Vector2(-8, -6)})
	t.units[1]["steps"].append({"k": "run", "p": c + Vector2(-14, -16)})
	var bc: Array = t._best_cover(c + Vector2(-18, -20))
	t.units[1]["steps"].append({"k": "cover", "p": bc[0], "full": bc[1]})
	if t.units.size() > 2:
		var w = main.nearest_watcher()
		var dir := Vector2(1, -1).normalized()
		if w:
			dir = (SquadIntel.flat(w.global_position) - t.unit_pos(t.units[2])).normalized()
		t.units[2]["steps"].append({"k": "watch", "p": t.unit_pos(t.units[2]), "dir": dir})
		t.units[2]["on_call"] = false
	t.units[0]["steps"].append({"k": "move", "p": c + Vector2(6, -4)})
	t.mode = "cover"
	t._refresh()
