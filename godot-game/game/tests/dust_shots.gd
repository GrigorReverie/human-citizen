extends SceneTree
## Dust colour stills (old=1 = the table's pale dust, as before 2026-12-18). Based on planet_shots: xvfb-run godot --rendering-driver opengl3 --path . -s res://tests/planet_shots.gd -- biome=forest out=/tmp/a.png frames=60
## biome = home|desert|canyon|forest|salt_pan|cold_desert|scrub  (finds a landing of that biome on map seed 7), or ax=,az= map metres
var main
var f := 0
var frames := 4000
var out := "/tmp/pshot.png"
var zoom := 0.0
var idle_at := -1
var cpos := Vector2(-34, 58)
var old := false
func _initialize():
	var biome := "home"
	var ax := INF
	var az := 0.0
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "frames": frames = int(kv[1])
		if kv.size() == 2 and kv[0] == "out": out = kv[1]
		if kv.size() == 2 and kv[0] == "zoom": zoom = float(kv[1])
		if kv.size() == 2 and kv[0] == "biome": biome = kv[1]
		if kv.size() == 2 and kv[0] == "ax": ax = float(kv[1])
		if kv.size() == 2 and kv[0] == "az": az = float(kv[1])
		if kv.size() == 2 and kv[0] == "cx": cpos.x = float(kv[1])
		if kv.size() == 2 and kv[0] == "cz": cpos.y = float(kv[1])
		if kv.size() == 2 and kv[0] == "old": old = kv[1] == "1"
	var map := PlanetMap.new(7)
	var anchor := Vector2.ZERO
	if ax != INF:
		anchor = Vector2(ax, az)
	elif biome != "home":
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for t in 4000:
			var a := map.landing_near(Vector2(rng.randf_range(-480000, 480000), rng.randf_range(-480000, 480000)))
			if String(map.biome(a.x, a.y)) == biome and map._landable(a):
				anchor = a
				break
	print("anchor ", anchor, " biome ", map.biome(anchor.x, anchor.y))
	PlanetMain.next_anchor = anchor
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
func _process(d):
	f += 1
	if f == 8:
		main.captain.global_position = Vector3(cpos.x, main.place.height_at(cpos.x, cpos.y) + 0.05, cpos.y)
		if zoom > 0.0:
			main.rig._goal = zoom
		main.rig.snap()
	if f > 8 and (idle_at < 0 or f < idle_at + 10) and (cpos != Vector2(-34, 58)):
		main.captain.global_position = Vector3(cpos.x, main.place.height_at(cpos.x, cpos.y) + 0.3, cpos.y)
	if f > 90 and idle_at < 0 and main.place.idle():
		idle_at = f
	if idle_at > 0 and f == idle_at + 44 and f < frames:
		frames = f
	if idle_at > 0 and f == idle_at + 1 and old:
		main.fx.ground_col_fn = Callable()
	if idle_at > 0 and f > idle_at and f < idle_at + 40 and f % 4 == 0:
		var cp: Vector3 = main.captain.global_position
		for i in 3:
			var q := cp + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5))
			q.y = main.place.height_at(q.x, q.z)
			main.fx.puff(q, Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized(), 5.0, main.place.surface_at(q), false, 2.5)
	if f == frames:
		root.get_viewport().get_texture().get_image().save_png(out)
		print("saved ", out, " fps ", Engine.get_frames_per_second())
		return true
	return false
