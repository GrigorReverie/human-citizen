extends SceneTree
## Stills of water and mud (12-29): walks the captain through each spot and saves the picture.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_surface_shots.gd -- out=/tmp/ws only=wade
## each: name, options, walk direction (x, z), seconds of walking before the picture, squad comes too
var SHOTS := [
	["mud", {"at": "1068,166.6", "zoom": "13", "t": "15"}, Vector2(1, 0.12), 3.0, false],
	["mud_wide", {"at": "1068,166.6", "zoom": "40", "t": "15"}, Vector2(1, 0.12), 3.0, true],
	["wade", {"at": "1081,169", "zoom": "13", "t": "15"}, Vector2(0.2, 1), 9.0, false],
	["wade_squad", {"at": "1052,176", "zoom": "16", "t": "15"}, Vector2(-0.1, 1), 4.2, true],
	["swim", {"at": "-560,215", "zoom": "13", "t": "15"}, Vector2(0, 1), 24.0, false],
	["swim_squad", {"at": "-560,215", "zoom": "22", "t": "15"}, Vector2(0, 1), 26.0, true],
	["wet_out", {"at": "1060,174", "zoom": "11", "t": "15"}, Vector2(-0.1, -1), 6.0, false],
	["cold_squad", {"at": "1064,162", "zoom": "13", "t": "6.6"}, Vector2(0, 0), 3.0, true],
	["cold", {"at": "1064,166.6", "zoom": "11", "t": "6.6"}, Vector2(0, 0), 3.0, false],
	["rover_mud", {"at": "1066.5,164.3", "zoom": "14", "t": "15"}, Vector2(1, 0.12), 3.9, false],
	["cave_pool", {"at": "441,-88.9", "zoom": "13", "t": "14"}, Vector2(0, 0), 1.0, false],
]
var out := "/tmp/ws"
var i := 0
var f := 0
var main


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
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
	var o: Dictionary = {"save": "0", "new": "1", "time_run": "0", "hud": "0"}
	o.merge(SHOTS[i][1], true)
	for a in OS.get_cmdline_user_args():           # any link option, to compare (mud=0)
		var kv := a.split("=")
		if kv.size() == 2 and not kv[0] in ["out", "only"]:
			o[kv[0]] = kv[1]
	main.set_meta("opts", o)
	root.add_child(main)
	f = 0


func stick_for(d: Vector2) -> Vector2:
	var cb: Basis = main.rig.camera.global_basis
	var r := Vector2(cb.x.x, cb.x.z).normalized()
	var u := Vector2(-cb.z.x, -cb.z.z).normalized()
	return Vector2(d.dot(r), d.dot(u)).normalized() * 0.7


func _process(_d) -> bool:
	f += 1
	if i >= SHOTS.size():
		return true
	var s: Array = SHOTS[i]
	# frames nobody sees are not drawn (needs --fixed-fps): the last 12 before the picture are, for the height buffer
	RenderingServer.render_loop_enabled = f < 4 or f > int(float(s[3]) * 30.0) - 2 or s[0] == "rover_mud" and f > 70
	for ui in main.find_children("*", "CanvasLayer", true, false):
		ui.offset = Vector2(5000, 0)            # (its own code shows it again: out of the picture instead)
	if f == 6 and s[4]:
		var k := 0
		for n in main.play.crew.members():
			main.play.crew.orders[n] = "follow"
			var c: Dictionary = main.play.crew.members()[n]
			c["state"] = "order"
			c["node"].visible = true
			var p: Vector3 = main.captain.position + Vector3(1.6 * (k - 2), 0, -2.2)
			c["node"].global_position = Vector3(p.x, main.ground.height_at(p.x, p.z), p.z)
			k += 1
	if f == 10 and (s[2] as Vector2) != Vector2.ZERO:
		main._stick_id = 99
		main._stick = stick_for(s[2])
	if s[0] == "rover_mud" and f == 6:
		main._stick = Vector2.ZERO
		main.captain.position += Vector3(0, 0, -0.6)
		var rv = main.rover
		rv.position = Vector3(1048.5, main.ground.height_at(1048.5, 166.8), 166.8)
		rv.heading = -0.05
	if s[0] == "rover_mud" and f > 10:
		main._stick_id = -1
		main._stick = Vector2.ZERO
		var rv = main.rover
		rv.speed = 5.0
		pass
		rv.position.y = main.ground.height_at(rv.position.x, rv.position.z)
		rv._effects(1.0 / 30.0, main.ground.kinds_at(rv.position.x, rv.position.z), 0.0)
		if f % 30 == 0:
			print("grit em ", rv._grit.emitting, " vis ", rv._grit.visible, " bog ", rv._in_mud, " wet ", rv._wet, " z ", rv.position, " gp ", rv._grit.global_position, " amt ", rv._grit.amount)
	if s[0] == "cold_squad" and f >= 20:
		for id in main.play.surface.st:
			main.play.surface.st[id]["cold"] = 0.9
	if s[0] == "cold" and f == 20:
		main.play.surface._new(main.cs)
		main.play.surface.st[main.cs.get_instance_id()]["cold"] = 0.9
	if f == 10 + int(float(s[3]) * 30.0):
		var img := root.get_texture().get_image()
		img.save_png("%s/%s.png" % [out, s[0]])
		var u: Dictionary = main.play.surface.of(main.cs)
		print("%s at %s move %s sink %.2f y %.2f %s" % [s[0], str(main.captain.position.round()), main.cs._name_of(main.cs.move), main.cs.sink, main.cs.position.y, str(u)])
		if s[4]:
			for n in main.play.crew.members():
				var c: Dictionary = main.play.crew.members()[n]
				print("  ", n, " ", c["state"], " ", main.play.crew.orders.get(n, "-"), " ", (c["node"] as Node3D).global_position.round(), " vis ", c["node"].visible, " ", c["cs"]._name_of(c["cs"].move), " dip ", snappedf(c["cs"].sink, 0.01))
		i += 1
		_next()
	return false
