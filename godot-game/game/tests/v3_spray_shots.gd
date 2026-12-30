extends SceneTree
## Stills of what the rover's tyres throw up on each kind of ground (12-30: "The lift off of dust or whatever behind the
## tires should also be adaptive like that"). She is carried along the same line every time at 9 m/s.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_spray_shots.gd -- out=/tmp/sp only=pad
## each: name, options, where she starts (x, z), heading, metres
var SHOTS := [
	["sand", {"zoom": "26", "t": "15"}, Vector2(-80, 56), 0.0, 25.0],
	["town", {"zoom": "26", "t": "15"}, Vector2(62, -15), 0.0, 25.0],
	["meadow", {"zoom": "26", "t": "13"}, Vector2(1880, 137), 0.0, 25.0],
	["forest", {"zoom": "26", "t": "13"}, Vector2(1355, 319), 0.0, 25.0],
	["rock", {"zoom": "26", "t": "15"}, Vector2(-23, 341), 0.0, 25.0],
	["mud", {"zoom": "26", "t": "15"}, Vector2(1044, 166.6), 0.0, 24.0],
	["salt", {"zoom": "26", "t": "15"}, Vector2(-5020, 2297), 0.0, 25.0],
	["red", {"zoom": "26", "t": "15"}, Vector2(4680, 3297), 0.0, 25.0],
	["rain", {"zoom": "26", "t": "15"}, Vector2(-80, 56), 0.0, 25.0],
	["creek", {"zoom": "26", "t": "15"}, Vector2(300, 0), PI * 0.5, 16.0],
	["pad", {"zoom": "26", "t": "15"}, Vector2(-7, 17), 0.0, 25.0],
	["pad_sand", {"zoom": "26", "t": "15"}, Vector2(46, 17), PI, 25.0],
	["pad_mud", {"zoom": "26", "t": "15"}, Vector2(46, 17), PI, 25.0],
	["pad_wet", {"zoom": "26", "t": "15"}, Vector2(46, 17), PI, 25.0],
	["skid", {"zoom": "26", "t": "15"}, Vector2(-7, 17), 0.0, 25.0],
	["drive", {"zoom": "60", "t": "15"}, Vector2(-80, 56), 0.0, 25.0],
	["dusk", {"zoom": "26", "t": "21"}, Vector2(-80, 56), 0.0, 25.0],
]
var out := "/tmp/sp"
var i := 0
var f := 0
var main
var s0 := Vector2.ZERO
var gone := 0.0
var v := 9.0
var o_draw := 6           # frames drawn at the end (before 12-30 the spray only moved while it was drawn: draw=50)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("draw="):
			o_draw = int(a.substr(5))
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
	var o: Dictionary = {"save": "0", "new": "1", "time_run": "0", "hud": "0", "wx": "0"}
	o.merge(SHOTS[i][1], true)
	s0 = SHOTS[i][2]
	if SHOTS[i][0] == "creek":                      # over the ford, wherever the creek runs there
		s0.y = float((load("res://pixel/valley_map.gd") as GDScript).creek_z(s0.x)) + 17.0
	# the captain stands beside her tail where she ends up
	var d := Vector2(cos(SHOTS[i][3]), -sin(SHOTS[i][3]))
	var e: Vector2 = s0 + d * (float(SHOTS[i][4]) - 5.5) + (Vector2(0, 3.6) if absf(d.x) > 0.5 else Vector2(-3.6, 0))
	o["at"] = "%f,%f" % [e.x, e.y]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)
	f = 0
	gone = 0.0
	v = 9.0


func _process(_d) -> bool:
	f += 1
	if i >= SHOTS.size():
		return true
	var s: Array = SHOTS[i]
	var end := 10 + int(float(s[4]) / 9.0 * 30.0)
	RenderingServer.render_loop_enabled = f < 4 or f > end - o_draw         # (needs --fixed-fps)
	for ui in main.find_children("*", "CanvasLayer", true, false):
		ui.offset = Vector2(5000, 0)
	var rv = main.rover
	if s[0] == "rain" and f > 6:
		main.ground.mat.set_shader_parameter("mud_soak", 0.9)
		main.play.surface._soaked = 0.9
	if f >= 8:
		var h: float = s[3]
		if s[0] == "skid" and gone > 18.0:                             # a hard stop
			v = maxf(v - 9.0 / 30.0, 0.0)
		gone += v / 30.0
		var p := s0 + Vector2(cos(h), -sin(h)) * gone
		rv.heading = h
		rv.steer = 0.0
		rv.position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)
		if s[0].begins_with("pad_") and p.x > 32.0 and "_load" in rv:
			var l: Vector3 = {"pad_sand": Vector3(1, 0, 0), "pad_mud": Vector3(0, 1, 0), "pad_wet": Vector3(0, 0, 1)}[s[0]]
			rv._load = [l, l]
		rv.speed = v                                                       # her own step does the rest
	if f == end:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, s[0]])
		print("%s spray %s | rover %s kinds %s load %s soak %s skid %.2f" % [s[0], [rv.speed, rv._spray.flying, rv._spray.visible, rv._spray.thrown, rv._spray._t, rv._spray.last[0]] if "_spray" in rv else "", rv.position.round(), main.ground.kinds_at(rv.position.x, rv.position.z), rv.get("_load"), main.play.surface._soaked, rv._skid])
		i += 1
		_next()
	return false
