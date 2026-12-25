extends SceneTree
## Burro rover stills (Pip's look round). xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --path . -s res://tests/burro_shots.gd -- out=/tmp/bs
var ONLY := ""
var SHOTS := [
	["parked_dusk", {"t": "19.0", "at": "-11,37", "zoom": "30"}, ""],
	["parked_3d", {"t": "19.0", "at": "-11,37", "zoom": "30", "rover3d": "1"}, ""],
	["parked_nomerge", {"t": "19.0", "at": "-11,37", "zoom": "30", "merge": "0"}, ""],
	["squad_aboard", {"t": "16.5", "at": "-11,37", "zoom": "24"}, "mount"],
	["squad_close", {"t": "15", "at": "-11,37", "zoom": "13"}, "mount"],
	["drive_day", {"t": "11", "drive": "1", "zoom": "40"}, "drive"],
	["drive_night", {"t": "21.6", "drive": "1", "zoom": "36"}, "drive"],
	["creek_ford", {"t": "9.5", "drive": "1", "rover_at": "300,222", "rover_h": "-1.5708", "zoom": "34"}, "ford"],
	["scan_ping", {"t": "17.5", "at": "-13,39", "zoom": "70"}, "scan"],
	["camp_night", {"t": "21.4", "at": "-10,31", "zoom": "22"}, "camp"],
	["wet_out", {"t": "10", "drive": "1", "rover_at": "300,222", "rover_h": "-1.5708", "zoom": "30"}, "wet"],
	["game_wide", {"t": "17.8", "drive": "1", "zoom": "60"}, "drive"],
]
var out := "/tmp/bs"
var i := -1
var f := 0
var main: Node
var stats := []

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		if a.begins_with("only="):
			ONLY = a.substr(5)
	DirAccess.make_dir_recursive_absolute(out)
	_next()

func _next():
	if main:
		main.queue_free()
		main = null
	i += 1
	while i < SHOTS.size() and ONLY != "" and not (SHOTS[i][0] in ONLY.split(",")):
		i += 1
	if i >= SHOTS.size():
		for s in stats:
			print(s)
		quit()
		return
	var o: Dictionary = SHOTS[i][1].duplicate()
	o["time_run"] = "0"
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)
	f = 0

func _process(_d):
	if main == null:
		return false
	f += 1
	var act: String = SHOTS[i][2]
	var rv = main.rover
	var shot_at := 150
	if act == "mount":
		if f == 20:
			rv.mount_up()
		if f == 230:
			rv.get_in(true)
		shot_at = 260
	elif act == "drive" or act == "ford":
		if f == 40:
			main._stick_id = 99
			main._stick = Vector2(0.25, 1.0) if act == "drive" else Vector2(0, 0.7)
		shot_at = 150 if act == "drive" else 175
	elif act == "camp":
		if f == 20:
			rv.set_camp(true)
		shot_at = 260
	elif act == "wet":
		if f == 40:
			main._stick_id = 99
			main._stick = Vector2(0, 0.7)
		shot_at = 360
	elif act == "scan":
		if f == 30:
			rv.mount_up()
		if f == 200:
			rv.scan()
		shot_at = 212
	if f == shot_at:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s/%s.png" % [out, SHOTS[i][0]])
		var rs := RenderingServer
		stats.append("%s fps %d draws %d speed %.1f" % [SHOTS[i][0], Engine.get_frames_per_second(), rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), rv.speed])
		_next()
	return false
