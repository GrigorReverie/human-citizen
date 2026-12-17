extends SceneTree
## Stills of the half-sheet mobiGlas + Tactics (UI round 3):
## xvfb-run godot --rendering-driver opengl3 --resolution 786x1704 -s res://tests/mg3_shots.gd -- out=/tmp/a.png \
##     dpr=2 safe=59,0,34,0 squad=rook,kaia shot=you|comms|map|jobs|ship|tac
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
	if f == 329 and shot == "tac":
		print("goal ", main.rig._goal, " size ", main.rig.camera.size, " tac ", main.tactics.is_open, " base ", main.tactics._base, " applied ", main.tactics._applied)
		var cp: Vector2 = main.captain.pos2()
		for q in main.people.squad:
			print(q.first, " lp ", q.lp, " rel ", q.get_meta("rel", null), " order ", q.order, " vis ", q.visible, " cap ", cp, " screen ", main.rig.camera.unproject_position(q.world_pos()))
	if f == (330 if shot == "tac" else 116):
		var img = root.get_viewport().get_texture().get_image()
		img.save_png(out)
		print("saved ", out)
		return true
	return false


func plan() -> void:
	# the tactical view: on, with the squad sent out to places round the captain
	var t: Tactics = main.tactics
	t.open()
	var c: Vector2 = SquadIntel.flat(main.captain.global_position)
	var i := 0
	for p in main.people.squad:
		p.place("world", c + Vector2(1.5 + i * 1.2, 2.0))
		p.set_meta("sel", true)
		i += 1
	main.people.send("world", c + Vector2(-9, -7), Vector2(1, -1).normalized(), 2.6, "line")
