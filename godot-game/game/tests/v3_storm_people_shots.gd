extends SceneTree
## Stills: the captain, the squad, townsfolk and raiders in a sandstorm and in a downpour's gust, on open ground.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_storm_people_shots.gd -- out=/tmp/st
const SHOTS := [["people_storm", "1", 60.0, true], ["people_stand", "1", 60.0, false], ["people_gust", "pour", 60.0, true]]
const AT := Vector2(46, 42)
var main
var out := "/tmp"
var i := 0
var f := 0
var others := []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	_next()


func _next() -> void:
	if main != null:
		main.queue_free()
	others = []
	if i >= SHOTS.size():
		quit()
		return
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "new": "1", "t": "15.5", "at": "%d,%d" % [AT.x, AT.y], "time_run": "0", "zoom": "15"})
	root.add_child(main)
	f = 0


func _process(_d) -> bool:
	f += 1
	if i >= SHOTS.size():
		return true
	var s: Array = SHOTS[i]
	if f == 40:
		main.ui_device_press("t_storm")
		main.ui_device_press("t_storm=" + s[1])
		if s[1] == "pour":
			main.storm.rain_node.skip(s[2])
		else:
			main.storm.skip(s[2])
		var k := 0
		for n in main.play.crew.members():
			var c: Dictionary = main.play.crew.members()[n]
			main.play.crew.orders[n] = "follow"
			c["state"] = "order"
			c["node"].visible = true
			c["node"].global_position = _g(AT.x - 2.6 + 1.3 * k, AT.y + 1.6 + 0.6 * (k % 2))
			k += 1
		for look in [[Color(0.55, 0.40, 0.30), Color(0.75, 0.75, 0.72), Color(0.80, 0.66, 0.42), Color(0.42, 0.36, 0.30)], [Color(0.62, 0.46, 0.36), Color(0.12, 0.10, 0.09), Color(0.26, 0.24, 0.25), Color(0.18, 0.17, 0.17)]]:
			var n := Node3D.new()                     # a townsman and a raider (the real ones are indoors and at their camp)
			main.add_child(n)
			var cs := CaptainSprite.new()
			cs.camera = main.rig.camera
			n.add_child(cs)
			for q in 4:
				cs._mat.set_shader_parameter(["look_skin", "look_hair", "look_jacket", "look_pants"][q], Vector4(look[q].r, look[q].g, look[q].b, 1.0))
			others.append(n)
	var walk: bool = s[3]
	if f > 40:
		main._stick_id = 99 if walk else -1
		main._stick = Vector2(0.3, 0.55) if walk else Vector2.ZERO
		for j in others.size():
			var n: Node3D = others[j]
			var c: Vector3 = main.captain.position
			n.global_position = _g(c.x + (2.2 if j == 0 else -2.4), c.z - 1.6)
			for cs in n.get_children():
				if cs is CaptainSprite:
					cs.facing = main.cs.facing
					cs.drive(1.0 / 30.0, 1.4 if walk else 0.0)
	var go: bool = f > (160 if walk else 460) and (s[1] != "pour" or main.storm.rain_node.squall() > 0.8 or f > 900)
	RenderingServer.render_loop_enabled = f < 4 or f > (110 if walk else 400)
	if go:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, s[0]])
		var l := []
		for n in main.play.crew.members():
			var cs: CaptainSprite = main.play.crew.members()[n]["cs"]
			l.append(cs._name_of(cs.move))
		print(s[0], " he: ", main.cs._name_of(main.cs.move), " squad: ", l, " squall ", snappedf(main.storm.rain_node.squall(), 0.01))
		i += 1
		_next()
	return false


func _g(x: float, z: float) -> Vector3:
	return Vector3(x, main.ground.height_at(x, z), z)
