extends SceneTree
## Drives the rover in a straight line for 12 s of game time: how long the slow frames are, and stills on the way.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/drive_hitch.gd -- out=<dir> opts=bake:1
var main
var rv
var f := 0
var out := ""
var last := 0
var ms := []

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	var o := {"t": "17", "time_run": "0", "at": "-12,38", "save": "0"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		if a.begins_with("opts="):
			for kv in a.substr(5).split(","):
				o[kv.get_slice(":", 0)] = kv.get_slice(":", 1)
	main.set_meta("opts", o)
	root.add_child(main)

func _process(_d: float) -> bool:
	f += 1
	var now := Time.get_ticks_usec()
	if f > 60:
		ms.append((now - last) / 1000.0)
	last = now
	if f == 30:
		rv = main.rover
		rv.get_in(true)
		rv.directional = false
		rv.position.z += 6.0
		main._stick_id = 99
	if f > 30:
		main._stick = Vector2(0, 1)
	if out != "" and f >= 90 and f % 45 == 0:
		root.get_texture().get_image().save_png("%s/drive%03d.png" % [out, f])
		last = Time.get_ticks_usec()
	if f == 420:
		var m := ms.duplicate()
		m.sort()
		print("DRIVE median %.0f ms, 95%% %.0f, worst five %s, over 1.5x median: %d of %d, at %s" % [m[m.size() / 2], m[int(m.size() * 0.95)],
			m.slice(-5).map(func(x): return roundi(x)), m.filter(func(x): return x > m[m.size() / 2] * 1.5).size(), m.size(), rv.position])
		quit()
	return false
