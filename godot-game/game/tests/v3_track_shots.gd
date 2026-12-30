extends SceneTree
## Stills of the rover's tracks on each kind of ground (12-30, "Tracks should be adapting to the terrain and surface").
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_track_shots.gd -- out=/tmp/ts only=pad
## each: name, options, where she starts (x, z), heading, metres, how much she weaves
var SHOTS := [
	["pad", {"at": "27,22", "zoom": "34", "t": "15"}, Vector2(46, 24), PI + 0.15, 34.0, 0.10],
	["sand", {"at": "-64,59", "zoom": "26", "t": "15"}, Vector2(-78, 56), 0.0, 24.0, 0.12],
	["town", {"at": "100,-23", "zoom": "26", "t": "15"}, Vector2(86, -26), 0.0, 24.0, 0.05],
	["meadow", {"at": "1896,140", "zoom": "26", "t": "13"}, Vector2(1882, 137), 0.0, 24.0, 0.12],
	["forest", {"at": "1371,322", "zoom": "26", "t": "13"}, Vector2(1357, 319), 0.0, 24.0, 0.12],
	["rock", {"at": "-7,344", "zoom": "26", "t": "15"}, Vector2(-21, 341), 0.0, 24.0, 0.12],
	["mud", {"at": "1064,164.6", "zoom": "22", "t": "15"}, Vector2(1048, 166.6), 0.0, 22.0, 0.0],
	["salt", {"at": "-5004,2300", "zoom": "26", "t": "15"}, Vector2(-5018, 2297), 0.0, 24.0, 0.12],
	["red", {"at": "4696,3300", "zoom": "26", "t": "15"}, Vector2(4682, 3297), 0.0, 24.0, 0.12],
	["rain", {"at": "-64,59", "zoom": "26", "t": "15"}, Vector2(-78, 56), 0.0, 24.0, 0.12],
	["creek_pad", {"at": "27,22", "zoom": "34", "t": "15"}, Vector2(46, 24), PI + 0.15, 34.0, 0.10],
	["skid", {"at": "20,21", "zoom": "22", "t": "15"}, Vector2(28, 24), PI + 0.05, 22.0, 0.0],
	["wide", {"at": "-60,60", "zoom": "80", "t": "15"}, Vector2(-110, 40), 0.0, 60.0, 0.10],
	["boots", {"at": "-60,60", "zoom": "12", "t": "15"}, Vector2(-90, 80), 0.0, 2.0, 0.0],
]
var out := "/tmp/ts"
var i := 0
var f := 0
var main
var s0 := Vector2.ZERO
var gone := 0.0
var walk_from := Vector3.ZERO


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("only="):
			var keep: PackedStringArray = a.substr(5).split(",")
			SHOTS = SHOTS.filter(func(e): return keep.has(e[0]))
	DirAccess.make_dir_recursive_absolute(out)
	_next()


func _next() -> void:
	if main != null:
		main.queue_free()
	if i >= SHOTS.size():
		quit()
		return
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var o: Dictionary = {"save": "0", "new": "1", "time_run": "0", "hud": "0", "wx": "0"}
	o.merge(SHOTS[i][1], true)
	s0 = SHOTS[i][2]
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2 and not kv[0] in ["out", "only"]:
			o[kv[0]] = kv[1]
	main.set_meta("opts", o)
	root.add_child(main)
	f = 0
	gone = 0.0


func _process(_d) -> bool:
	f += 1
	if i >= SHOTS.size():
		return true
	var s: Array = SHOTS[i]
	var v := 8.0
	var end := 14 + int(float(s[4]) / v * 30.0)
	RenderingServer.render_loop_enabled = f < 4 or f > end - 12         # (needs --fixed-fps)
	for ui in main.find_children("*", "CanvasLayer", true, false):
		ui.offset = Vector2(5000, 0)
	var rv = main.rover
	if s[0] == "rain" and f > 6:
		main.ground.mat.set_shader_parameter("mud_soak", 0.9)
	if f >= 8 and f < end:
		# she is moved by hand along a weaving line, so the same track is laid every time
		var h: float = float(s[3]) + sin(gone * 0.22) * float(s[5]) * 3.0
		var p := s0 if f == 8 else Vector2(rv.position.x, rv.position.z)
		if s[0] == "skid" and gone > 5.0 and gone < 9.0:       # a hard stop, then on again
			v = sqrt(maxf(64.0 - 2.0 * 8.0 * (gone - 5.0), 1.0))
		if f > 8:
			p += Vector2(cos(h), -sin(h)) * v / 30.0
			gone += v / 30.0
		rv.heading = h
		rv.speed = 0.0
		rv.position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)
		rv.steer = 0.0
		if p.x > 31.0 and s[0] == "creek_pad" and "_load" in rv:
			rv._load = [Vector3(0, 1, 0), Vector3(0, 1, 0)]
		rv.speed = v
		rv._effects(1.0 / 30.0, main.ground.kinds_at(p.x, p.y), 0.0)
		rv.speed = 0.0
	if s[0] == "boots" and f > 8:
		main._stick_id = 99
		main._stick = Vector2(0.6, 0.1)
		end = 110
		RenderingServer.render_loop_enabled = f < 4 or f > end - 12
	if f == end:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, s[0]])
		var k: Color = main.ground.kinds_at(rv.position.x, rv.position.z)
		print("%s rover %s kinds %s load %s" % [s[0], rv.position.round(), k, rv.get("_load")])
		i += 1
		_next()
	return false
