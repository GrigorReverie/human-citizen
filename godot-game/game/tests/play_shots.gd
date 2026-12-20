extends SceneTree
## Gameplay port stills: the away team following the captain, Kesh found by the cave mouth.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --path . -s res://tests/play_shots.gd -- out=/tmp/ps
var SHOTS := [
	["team_follow", {"t": "18.4", "at": "-20,46", "zoom": "30", "hud": "0"}, "team"],
	["kesh_close", {"t": "12", "at": "-20,46", "zoom": "9", "hud": "0"}, "kesh"],
	["kesh_cave", {"t": "17.6", "at": "519,306", "zoom": "40", "hud": "0"}, "kesh"],
]
var out := "/tmp/ps"
var i := 0
var f := 0
var main


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	_next()


func _next() -> void:
	if main != null:
		main.queue_free()
	if i >= SHOTS.size():
		quit()
		return
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var o: Dictionary = SHOTS[i][1].duplicate()
	o["time_run"] = "0"
	main.set_meta("opts", o)
	root.add_child(main)
	f = 0


func _process(_d) -> bool:
	f += 1
	if main == null:
		return false
	var what: String = SHOTS[i][2]
	if f == 15:
		if what == "team":
			main.play.crew.order_all("follow")
			main._stick_id = 99
			main._stick = Vector2(0.55, 0.15)
		elif what == "kesh":
			main.play.jobs.offers.append({"id": "s", "kind": "find", "sub": "", "title": "Find Kesh", "pay": 500, "giver": "rhea", "text": ""})
			main.play.jobs.accept(main.play.jobs.offers.size() - 1)
			main.captain.facing = Vector2(0.5, 1).normalized()
			main.cs.facing = main.captain.facing
			if SHOTS[i][0] == "kesh_close":
				main.play.jobs.kesh["node"].position = main.captain.position + Vector3(2.0, 0, 0.5)
	if what == "team" and f == 200:
		main._stick = Vector2.ZERO
	if f == 260:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s/%s.png" % [out, SHOTS[i][0]])
		print("shot ", SHOTS[i][0])
		i += 1
		_next()
	return false
