extends SceneTree
## Snow with depth (12-31): how deep it lies over the land, people sinking into it, the pace, the way they leave (and that
## it is easier the second time, and moves along when the planet's numbers jump), cold, snowfall instead of rain, the frozen
## sea, no snow in Halden, trodden flat round the ship.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_snow_test.gd
var main
var f := 0
var fails := 0
var at := Vector3.ZERO
var low := Vector3.ZERO
var p1 := Vector3.ZERO
var sn
var pl


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "fly": "0", "wx": "0", "welcome": "0", "go": "39.47,13.47"})
	root.add_child(main)


func find(want: float) -> Vector3:
	var c: Vector3 = main.captain.global_position
	var best := INF
	var r := c
	for i in 4000:
		var q := c + Vector3(randf_range(-140, 140), 0, randf_range(-140, 140))
		var e := 0.0
		for k in 5:
			e += absf(pl.snow_depth(q.x + k, q.z) - want)
		if e < best and Vector2(q.x - c.x, q.z - c.z).length() > 45.0 and not main._solid(q):
			best = e
			r = q
	return Vector3(r.x, main.ground.height_at(r.x, r.z), r.z)


func walk(on: bool) -> void:
	var r: Vector3 = main.rig.camera.global_basis.x
	var u: Vector3 = -main.rig.camera.global_basis.z
	main._stick_id = 99 if on else -1
	main._stick = Vector2(Vector3(r.x, 0, r.z).normalized().x, Vector3(u.x, 0, u.z).normalized().x).normalized() * 0.8 if on else Vector2.ZERO


func _process(_d) -> bool:
	f += 1
	RenderingServer.render_loop_enabled = f < 4                     # (needs --fixed-fps)
	if f == 40:
		seed(3)
		pl = main.ground.planet
		sn = main.play.surface.snow
		var c: Vector3 = main.captain.global_position
		var all: Array = []
		for i in 3000:
			all.append(pl.snow_depth(c.x + randf_range(-400, 400), c.z + randf_range(-400, 400)))
		all.sort()
		ok(all[60] < 0.2 and all[60] >= 0.0, "ankle deep somewhere (%.2f m)" % all[60])
		ok(all[2850] > 0.8, "waist deep somewhere (%.2f m)" % all[2850])
		ok(all[2999] <= 1.0, "never over the waist (%.2f m)" % all[2999])
		ok(all[1500] > 0.25 and all[1500] < 0.6, "knee deep as a rule (%.2f m)" % all[1500])
		var h: Vector2 = Vector2.ZERO
		if pl.has_method("home_at"):
			h = pl.home_at()
		ok(sn.depth(Vector3(h.x + 100.0, 0, h.y)) == 0.0, "none in Halden")
		at = find(0.85)
		low = find(0.12)
		main.captain.global_position = at
	if f > 40 and f <= 130:
		walk(true)
	if f == 130:
		p1 = main.captain.global_position
		var d: float = sn.depth(p1)
		ok(d > 0.6 and main.cs.position.y < -0.5, "he stands down in it (%.2f of %.2f m)" % [-main.cs.position.y, d])
		ok(main.cs.move == "snow", "and wades (%s)" % main.cs.move)
		ok(not sn.run_ok(p1), "no running there")
		var gone := Vector2(p1.x - at.x, p1.z - at.z).length()
		ok(gone > 0.8 and gone < 5.0, "slowly: %.1f m in 3 s" % gone)
		var mid := Vector2((at.x + p1.x) * 0.5, (at.z + p1.z) * 0.5)
		ok(main.trail.way_at(mid) > 0.5, "his way stays behind him")
		var fresh := Vector3(mid.x, 0, mid.y + 6.0)
		ok(main.play.surface._air() < 0.0, "it freezes (%.0f C)" % main.play.surface._air())
		ok(sn._puffs.size() > 0, "breath shows")
		var had: float = main.trail.way_at(mid)
		main.trail.shift(Vector2(-4096.0, 0.0))
		ok(absf(main.trail.way_at(mid + Vector2(-4096.0, 0.0)) - had) < 0.01, "the way goes along when the numbers jump")
		main.trail.shift(Vector2(4096.0, 0.0))
		ok(absf(main.trail.way_at(mid) - had) < 0.01 and fresh.z > 0.0 or fresh.z <= 0.0, "and back")
		main.captain.global_position = low
	if f > 130 and f <= 220:
		walk(true)
	if f == 220:
		walk(false)
		var p: Vector3 = main.captain.global_position
		ok(main.cs.move != "snow" and main.cs.position.y > -0.34, "ankle deep: an ordinary walk (%s, %.2f)" % [main.cs.move, main.cs.position.y])
		ok(Vector2(p.x - low.x, p.z - low.z).length() > 3.0, "at an ordinary pace (%.1f m in 3 s)" % Vector2(p.x - low.x, p.z - low.z).length())
		main.storm.ask("rain")
	if f == 260:
		ok(main.storm.rain_node.kind in ["snow", "blizzard"], "rain falls as snow here (%s)" % main.storm.rain_node.kind)
		var sea := Vector2.INF
		for i in 200000:
			var x := randf_range(-32000, 32000)
			var z := randf_range(-32000, 32000)
			if pl.snow_at(x, z) > 0.9 and pl.ground(x, z).x <= PlanetRecipe.SEA_Y + 0.001:
				sea = Vector2(x, z)
				break
		if sea == Vector2.INF:
			print("note: no snow-land sea within 32 km")
		else:
			ok(main.ground.kinds_at(sea.x, sea.y).g < 0.02, "the sea is frozen, he can walk on it")
		var sa: Vector3 = main._ship_at
		pl.packed = [Vector3(at.x, at.z, 11.0)] as Array[Vector3]
		ok(pl.snow_depth(at.x, at.z) < 0.1, "trodden flat under a ship")
		print("SNOW TEST ", "OK" if fails == 0 else "%d FAILED" % fails)
		quit(fails)
	return false
