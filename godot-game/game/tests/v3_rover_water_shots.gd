extends SceneTree
## Stills of the rover in water (01-02): wading, afloat, turning, going in, lying there, climbing out, at night.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 590x1278 --fixed-fps 30 --path . -s res://tests/v3_rover_water_shots.gd -- out=/tmp/rw only=float
## each: name, options, from, heading, speed, the stick after that (world, x z), seconds
var SHOTS := [
	["wade", {"zoom": "24", "t": "15"}, Vector2(-601, 250), 0.0, 5.0, Vector2(0.55, 0), 1.0],
	["in", {"zoom": "24", "t": "15"}, Vector2(-613, 250), 0.0, 12.0, Vector2(1, 0), 1.35],
	["float", {"zoom": "24", "t": "15"}, Vector2(-580, 262), 0.2, 3.3, Vector2(1, -0.2), 7.0],
	["turn", {"zoom": "24", "t": "15"}, Vector2(-580, 262), 0.2, 3.4, Vector2(0, -1), 6.0],
	["lie", {"zoom": "24", "t": "15"}, Vector2(-560, 250), 2.4, 0.5, Vector2.ZERO, 6.0],
	["land", {"zoom": "24", "t": "15"}, Vector2(-556, 222), PI * 0.5, 3.4, Vector2(0, -1), 6.4],
	["far", {"zoom": "60", "t": "15"}, Vector2(-580, 262), 0.2, 3.3, Vector2(1, -0.2), 7.0],
	["night", {"zoom": "24", "t": "22"}, Vector2(-580, 262), 0.2, 3.3, Vector2(1, -0.2), 6.0],
	["salt", {"zoom": "24", "t": "12"}, Vector2(68366, 47879.5), 0.0, 5.0, Vector2(1, -0.1), 6.0],
	["river", {"zoom": "30", "t": "15"}, Vector2(55768, 29577), 0.0, 1.0, Vector2(1, 0), 5.0],
]
var out := "/tmp/rw"
var at := {}
var i := 0
var f := 0
var t := 0.0
var main


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("only="):
			var keep: PackedStringArray = a.substr(5).split(",")
			SHOTS = SHOTS.filter(func(e): return keep.has(e[0]))
		elif a.begins_with("at="):                    # another place for all of them: x,z
			var p := a.substr(3).split_floats(",")
			for s in SHOTS:
				s[2] = Vector2(p[0], p[1])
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
	var p: Vector2 = SHOTS[i][2]
	o["at"] = "%f,%f" % [p.x, p.y]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)
	f = 0
	t = 0.0


func _process(d) -> bool:
	f += 1
	if i >= SHOTS.size():
		return true
	var s: Array = SHOTS[i]
	var end: float = s[6]
	RenderingServer.render_loop_enabled = f < 4 or t > end - 0.4         # (needs --fixed-fps)
	for ui in main.find_children("*", "CanvasLayer", true, false):
		ui.offset = Vector2(5000, 0)
	var rv = main.rover
	if f == 8:
		rv.heading = s[3]
		rv.position = Vector3(s[2].x, main.ground.height_at(s[2].x, s[2].y), s[2].y)
		if "_body_y" in rv:
			rv._body_y = rv.position.y
		rv.get_in(true)
		rv.low = 0.0
		rv.speed = s[4]
	if f >= 8:
		t += d
		var b: Basis = main.rig.camera.global_basis
		var w: Vector2 = s[5]
		main._stick_id = 99
		main._stick = Vector2(w.dot(Vector2(b.x.x, b.x.z).normalized()), w.dot(Vector2(-b.z.x, -b.z.z).normalized()))
	if t >= end:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, s[0]])
		var r = rv.get("ride")
		print("SHOT %s at %s v %.1f %s" % [s[0], rv.position, rv.speed, [r.body.deep, r.body.sunk, r.grip, r.tuck] if r != null else ""])
		i += 1
		_next()
	return false
