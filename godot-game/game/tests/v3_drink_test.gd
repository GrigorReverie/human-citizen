extends SceneTree
## Which water can be drunk, and what bad water does (01-01, Grigor: "clear water, yes, but if it is dirty water ... maybe I
## poison myself"). xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 --disable-render-loop --path . -s res://tests/v3_drink_test.gd
var main
var fails := 0


func ok(c: bool, t: String) -> void:
	print("PASS " if c else "FAIL ", t)
	fails += 0 if c else 1


func _initialize() -> void:
	_run()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _start(o: Dictionary) -> void:
	if main != null:
		main.queue_free()
		await _wait(2)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "new": "1", "time_run": "0", "wx": "0", "fly": "0", "welcome": "0", "traffic": "0"}.merged(o, true))
	root.add_child(main)
	await _wait(30)


func _go(q: Vector2) -> void:
	main.captain.global_position = Vector3(q.x, main.ground.height_at(q.x, q.y), q.y)


func _ids() -> Array:
	return main.play.body.gather_options().filter(func(e): return e[1] in ["fill", "murk"]).map(func(e): return e[0])


func _water(what: String) -> Vector2:
	var c: Vector3 = main.captain.global_position
	for k in 9000:
		var q := Vector2(c.x, c.z) + Vector2(sqrt(float(k)) * 30.0, 0).rotated(k * 2.4)
		if WaterKind.at(main, q.x, q.y) == what and WaterKind.reach(main, q)["what"] == what:
			return q
	return Vector2.INF


func _run() -> void:
	await _start({"at": "-80,56"})
	var b: V3Body = main.play.body
	var s: V3Surface = main.play.surface
	s._seen_t = 1e9
	ok(_ids().is_empty(), "no water, no button")
	# the creek: clean
	_go(Vector2(1000, ValleyMap.creek_z(1000)))
	b.canteen = 0
	ok(b.drink_here() == WaterKind.CLEAN and _ids() == ["FILL WATER 0/%d" % b.canteen_max()], "the creek: fill %s" % str(_ids()))
	b.press("fill")
	ok(b.canteen == b.canteen_max() and _ids() == ["DRINK HERE"] and b.bad == 0.0, "filled, then drink here, and nobody gets sick")
	s._soaked = 1.0
	ok(b.drink_here() == WaterKind.DIRTY and _ids() == ["MURKY WATER"], "after heavy rain the creek is brown: %s" % str(_ids()))
	s._soaked = 0.0
	# the seep pool: dirty
	_go(ValleyMap.POOL + Vector2(0, -30))
	b.canteen = 0
	b.water = 0.3
	ok(_ids() == ["MURKY WATER"], "the seep pool: %s" % str(_ids()))
	b.press("fill")
	ok(b.canteen == 0, "it never goes into the canteen")
	var say := b.press("murk")
	ok(b.water < 0.31 and say.contains("sick") and _ids() == ["DRINK ANYWAY"], "the first press warns: %s" % say)
	seed(1)
	var sick := 0
	for i in 40:
		b.bad = 0.0
		b._sniff = Time.get_ticks_msec() * 0.001
		b.press("murk")
		sick += 1 if b.bad > 0.0 else 0
	ok(sick > 20 and sick < 40 and b.water > 0.5, "drinking it anyway quenches the thirst, and makes sick more often than not (%d of 40)" % sick)
	ok(_ids() == ["MURKY WATER"], "and it asks again next time")
	# what it does
	b.bad = 0.0
	b.hp = 1.0
	b.injury = &""
	b.poison()
	ok(not b.ill() and b.can_run(), "not at once")
	for i in 40:
		b._sick(0.5)
	b._injury_tick()
	ok(b.ill() and b.injury == &"sick" and not b.can_run() and b.speed_factor() < 0.9, "then his stomach turns: slower, no running")
	ok(b.effects().any(func(e): return String(e[0]).begins_with("Sick")), "his page says so")
	var w0 := b.water
	for i in 200:
		b._sick(0.5)
		b._life(0.5)
	ok(b.hp < 0.9 and b.hp >= b.BAD_FLOOR and b.water < w0, "it costs health and water (%.2f)" % b.hp)
	var d := b.save_state()
	b.bad = 0.0
	b.load_state(d)
	ok(b.bad > 0.1, "still sick after loading")
	for i in 1200:
		b._sick(0.5)
	ok(b.bad == 0.0 and b.hp >= b.BAD_FLOOR - 0.01 and not b.dead, "it passes, and does not kill him (%.2f)" % b.hp)
	b.poison()
	b.bad_wait = 0.0
	b._injury_tick()
	main.play.kit.pack.add("medkit", 1)
	say = b.heal()
	b._injury_tick()
	ok(b.bad == 0.0 and b.can_run(), "a med kit cures it: %s" % say)
	# out on the planet
	for e in [["grass", "clean"], ["grass", "dirty"], ["wetland", "dirty"], ["coast", "none"]]:
		await _start({"go": e[0], "t": "14"})
		b = main.play.body
		var q := _water(e[1])
		ok(q != Vector2.INF, "%s: %s water found" % e)
		if q != Vector2.INF:
			_go(q)
			b.canteen = 0
			var want: String = {"clean": "FILL WATER 0/%d" % b.canteen_max(), "dirty": "MURKY WATER", "none": ""}[e[1]]
			ok(_ids() == ([want] if want != "" else []), "  %s" % str(_ids()))
			if e[1] == "clean":
				ok(WaterKind.runs(main.ground.planet.sights, q.x, q.y) or main.ground.planet.sights.liquid(q.x, q.y)[1] > 0.0, "  it runs")
	# lava
	await _start({"go": "lava", "t": "14"})
	var si: PlanetSights = main.ground.planet.sights
	var c: Vector3 = main.captain.global_position
	var n := 0
	for k in 20000:
		var q := Vector2(c.x, c.z) + Vector2(sqrt(float(k)) * 6.0, 0).rotated(k * 2.4)
		if si.liquid_at(q.x, q.y) == "lava":
			n += 1
			_go(q)
			if not _ids().is_empty():
				ok(false, "a drink beside lava at %s" % str(q))
				break
			if n > 60:
				break
	ok(n > 10, "never a drink beside lava (%d spots)" % n)
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
