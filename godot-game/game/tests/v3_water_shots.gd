extends SceneTree
## Stills of clean and dirty water (01-01). ... -s res://tests/v3_water_shots.gd -- out=/tmp/wa only=creek,pool [zoom=30]
## each: name, options, what to look for near there ("" = stand just there), which land
var SHOTS := [
	["creek", {"at": "1060,173", "t": "14"}, ""], ["pool", {"at": "-560,212", "t": "14"}, ""], ["rain_creek", {"at": "1060,173", "t": "14"}, "soak"],
	["river", {"go": "grass", "t": "13"}, "clean"], ["grass_pool", {"go": "forest", "t": "13"}, "dirty"], ["swamp", {"go": "wetland", "t": "13"}, "dirty"], ["jungle", {"go": "jungle", "t": "13"}, "dirty"],
	["sea", {"go": "coast", "t": "13"}, "none"],
]
var main
var given := {}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		given[kv[0]] = kv[1]
	DirAccess.make_dir_recursive_absolute(given.get("out", "/tmp/wa"))
	_run()
func _wait(n: int, draw := 0) -> void:
	for i in n:
		RenderingServer.render_loop_enabled = i >= n - draw
		await process_frame
func _run() -> void:
	for s in SHOTS:
		if given.has("only") and not String(given["only"]).split(",").has(s[0]):
			continue
		var o := {"save": "0", "new": "1", "time_run": "0", "hud": "0", "wx": "0", "zoom": "26", "fly": "0", "welcome": "0", "traffic": "0"}
		o.merge(s[1], true)
		for k in given:
			if not k in ["out", "only", "tag"]:
				o[k] = given[k]
		main = load("res://pixel/pixel_valley.tscn").instantiate()
		main.set_meta("opts", o)
		root.add_child(main)
		await _wait(40, 2)
		var c: Vector3 = main.captain.global_position
		if s[2] == "soak":
			main.ground.mat.set_shader_parameter("mud_soak", 1.0)
			main.play.surface._soaked = 1.0
			main.play.surface._seen_t = 1e9
		elif s[2] != "":
			var n := 0
			for k in 6000:
				var q := Vector2(c.x, c.z) + Vector2(sqrt(float(k)) * 30.0, 0).rotated(k * 2.4)
				if WaterKind.at(main, q.x, q.y) == s[2]:
					# its bank: back towards dry land
					for j in 40:
						var b := q + Vector2(0.7, -0.7) * float(j)
						if WaterKind.at(main, b.x, b.y) == "" and WaterKind.reach(main, b)["what"] == s[2] and main.ground.planet.ground(b.x, b.y).w < 0.0 and not main._solid(Vector3(b.x, 0, b.y)):
							c = Vector3(b.x, 0, b.y)
							n = 1
							break
				if n > 0:
					break
			print("found at ", c, " n ", n, " reach ", WaterKind.reach(main, Vector2(c.x, c.z)))
			main.captain.global_position = Vector3(c.x, main.ground.height_at(c.x, c.z), c.z)
		for i in 110:
			RenderingServer.render_loop_enabled = i < 2 or i >= 40
			for ui in main.find_children("*", "CanvasLayer", true, false):
				ui.offset = Vector2(5000, 0)
			await process_frame
		root.get_texture().get_image().save_png("%s/%s%s.png" % [given.get("out", "/tmp/wa"), s[0], given.get("tag", "")])
		var p: Vector3 = main.captain.global_position
		print("SHOT ", s[0], " at ", p.round(), " here: ", main.play.body.drink_here(), " ", main.play.body.gather_options())
		main.queue_free()
		await process_frame
	quit()
