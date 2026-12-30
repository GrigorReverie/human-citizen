extends SceneTree
## the captain with somebody of a generated place, and the talk open: one picture a run
## xvfb-run -a godot --rendering-driver opengl3 --resolution 1179x2556 --fixed-fps 60 --path . -s res://tests/folk_shots.gd -- out=DIR who=harl [t=11] [talk=0]
var main
var a := {"out": "/tmp/w", "who": "harl", "t": "11", "talk": "1"}
var f := 0

func _initialize():
	for s in OS.get_cmdline_user_args():
		a[s.get_slice("=", 0)] = s.get_slice("=", 1)
	var c: Vector2 = WideMap.PLACES[PlaceFolk.person(a["who"])["place"]]["at"]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": a["t"], "time_run": "0", "save": "0", "wx": "0", "storm": "off", "dpr": "3", "wearnow": "1", "at": "%f,%f" % [c.x, c.y], "zoom": "26"})
	root.add_child(main)

func _process(_d) -> bool:
	f += 1
	var p: Dictionary = main.play.people.by_id.get(a["who"], {}) if f > 20 else {}
	if f == 60:
		var at: Vector2 = PlaceFolk.beside(main, p["folk"]["p"] + Vector2(0.6, 0.6), 0.6)
		main.captain.position = Vector3(at.x, main.ground.height_at(at.x, at.y), at.y)
	if f == 110 and a["talk"] != "0":
		main.convo_say("talk:" + a["who"])
		main.hud.talk.t = 1000.0
	if f == 170:
		DirAccess.make_dir_recursive_absolute(a["out"])
		root.get_texture().get_image().save_png("%s/%s.png" % [a["out"], a["who"]])
		quit()
	# only the frames before the picture are drawn (needs --fixed-fps; take out if the game gets GPU particles)
	RenderingServer.render_loop_enabled = f < 3 or f > 125
	return false
