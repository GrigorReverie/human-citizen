extends SceneTree
## The wrist map over natural sights. godot ... -s res://tests/sights_map_shots.gd -- at=13.8,24.4 spans=900,3000,9000 out=/tmp/m
var main: Node
var o := {"t": "12", "save": "0", "time_run": "0", "welcome": "0", "wx": "0", "traffic": "0", "squad": "pick", "at": "13.8,24.4", "spans": "1200,4000,12000", "out": "/tmp/m"}

func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		o[kv[0]] = kv[1]
	o["go"] = o["at"]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)
	_run()

func _wait(n: int, draw := 0) -> void:
	for i in n:
		RenderingServer.render_loop_enabled = i >= n - draw      # (it needs --fixed-fps)
		await process_frame

func _run() -> void:
	await _wait(80, 2)
	main.hud.device.toggle()
	await _wait(20, 1)
	for s in String(o["spans"]).split(","):
		main.hud.device.span = float(s)
		await _wait(14, 4)
		root.get_texture().get_image().save_png("%s_%s.png" % [o["out"], s])
		print("SHOT ", s, " ", main.place_name(), " ", main.play.world.sights.map(func(e): return e["name"]))
	quit()
