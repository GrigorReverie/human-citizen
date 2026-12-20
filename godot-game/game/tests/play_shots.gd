extends SceneTree
## Gameplay port stills: the away team following the captain, Kesh found by the cave mouth.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --path . -s res://tests/play_shots.gd -- out=/tmp/ps
var SHOTS := [
	["team_follow", {"t": "18.4", "at": "-20,46", "zoom": "30", "hud": "0"}, "team"],
	["trail_night", {"t": "20.9", "at": "-40,70", "zoom": "40", "hud": "0"}, "trail"],
	["beacon_close", {"t": "20.9", "at": "-40,70", "zoom": "8", "hud": "0"}, "beacon"],
	["pump_fix", {"t": "9.5", "at": "60,-5.4", "zoom": "16", "hud": "0"}, "pump"],
	["camp_night", {"t": "21.6", "at": "-300,140", "zoom": "16", "hud": "0"}, "camp"],
	["rope_climb", {"t": "16.2", "at": "534,325", "zoom": "26", "hud": "0"}, "rope"],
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
	if what == "trail":
		if f == 15:
			main.play.press("beacon")
			main._stick_id = 99
			main._stick = Vector2(0.5, 0.45)
		if f > 15 and f < 120 and f % 16 == 0:
			main.play.press("chalk")
		if f == 120:
			main._stick = Vector2.ZERO
	if what == "beacon" and f == 15:
		main.captain.facing = Vector2(1, 0.3).normalized()
		main.play.press("beacon")
		main.play.press("chalk")
	if (what == "beacon" or what == "trail") and f == 255:
		main.play.kit._blink = 0.0
	if what == "camp" and f == 15:
		main.captain.facing = Vector2(1, -0.4).normalized()
		main.play.press("camp")
		main.play.body.rest = 0.4
		main.play.press("rest")
	if what == "rope" and f == 15:
		main.captain.facing = Vector2(0, 1)
		main.play.kit.pack.add("rope", 1)
		main.play.press("rope_rig")
		var cb: Basis = main.rig.camera.global_basis
		var r := Vector2(cb.x.x, cb.x.z).normalized()
		var u := Vector2(-cb.z.x, -cb.z.z).normalized()
		main._stick_id = 99
		main._stick = Vector2(Vector2(0, 1).dot(r), Vector2(0, 1).dot(u)).normalized() * 0.7
	if what == "pump" and f == 200:
		main.captain.facing = Vector2(0, -1)
		main.cs.facing = main.captain.facing
		main.play.press("tool:town_pump")
	if what == "team" and f == 200:
		main._stick = Vector2.ZERO
	if f == 260:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s/%s.png" % [out, SHOTS[i][0]])
		print("shot ", SHOTS[i][0])
		i += 1
		_next()
	return false
