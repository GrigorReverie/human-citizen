extends SceneTree
## Pip's headless check of the captain's round 8: which move each ground / weather / health picks, heel strikes,
## faint and get up, and the clothes (water line, wash-off, kneel and crawl marks, rain from the top, drying, wounds).
##   godot --headless --path . -s res://tests/captain_test.gd

var passed := 0
var failed := 0


func ok(c: bool, what: String) -> void:
	if c:
		passed += 1
		print("PASS  ", what)
	else:
		failed += 1
		print("FAIL  ", what)


func _initialize() -> void:
	seed(20261213)          # the dizzy timers use randf_range: a fixed seed keeps the per-minute counts steady
	var cs := CaptainSprite.new()
	root.add_child(cs)
	await process_frame
	# ------------------------------------------------ moves
	var pick := func(g: StringName, w: StringName, h: StringName, speed: float, stance := 0) -> String:
		cs.ground = g
		cs.weather = w
		cs.health = h
		return cs._walk_move(stance, speed) if speed > 0.15 else cs._idle_move(stance)
	ok(pick.call(&"snow", &"cold", &"leg", 1.0) == "snow", "deep snow wins over cold and a hurt leg")
	ok(pick.call(&"", &"rain", &"leg", 1.0) == "limp", "a hurt leg limps even in the rain")
	ok(pick.call(&"", &"", &"leg", 4.0) == "limp", "a hurt leg cannot run")
	ok(pick.call(&"", &"cold", &"", 4.0) == "run", "running beats the cold hunch")
	ok(pick.call(&"sand", &"wind", &"", 1.2) == "wind_walk", "leaning into the wind on sand")
	ok(pick.call(&"", &"", &"", 0.0, 2) == "prone", "lying still when crawling stops")
	ok(pick.call(&"", &"heat", &"tired", 0.0) == "pant_idle", "tired beats the heat when standing")
	cs.ground = &"snow"
	cs.health = &""
	ok(is_equal_approx(cs.top_speed(1.6), 0.72), "deep snow slows him to 0.72 m/s")
	cs.ground = &""
	# heel strikes: two per walk loop, the limp's right foot late
	for mv in ["walk", "limp", "dizzy_walk"]:
		if not cs.has_move(mv):
			continue
		cs.move = mv
		cs._once = ""
		cs._t = 0.0
		var hits := []
		var stride: float = CaptainSprite.STRIDE[mv]
		for i in 250:
			cs.advance(1.0 / 60.0, stride / 2.0)        # two seconds = one loop
			if cs.foot_side != 0:
				hits.append(cs.foot_side)
		var want: int = CaptainSprite.STRIKES.get(mv, [[0, 1], [0.5, -1]]).size()
		ok(hits.size() == want * 2, "%s: %d heel strikes in two loops (want %d)" % [mv, hits.size(), want * 2])
	# faint, stay down, get up
	cs.health = &""
	cs.weather = &""
	cs.faint()
	for i in 200:
		cs.drive(1.0 / 60.0, 0.0, 0)
	ok(cs.is_down() and cs.move == "down", "fainted: stays down")
	ok(cs.top_speed(1.6) == 0.0, "no walking while down")
	cs.get_up()
	for i in 400:
		cs.drive(1.0 / 60.0, 0.0, 0)
	ok(not cs.is_down() and cs.move == "idle", "gets back up")
	# dizzy (round 8b): the hand-to-head and the stumble come now and then, not every loop; the view sways a little
	cs.health = &"dizzy"
	var touches := 0
	var stumbles := 0
	var sway_max := 0.0
	for i in 60 * 60:                                   # one minute standing
		cs.drive(1.0 / 60.0, 0.0, 0)
		if cs._once == "dizzy_touch" and cs._t < 0.2:
			touches += 1
		sway_max = maxf(sway_max, Vector2(cs.cam_sway(1.0 / 60.0).x, 0).length())
	ok(touches >= 1 and touches <= 8, "dizzy standing: %d hand-to-head checks in a minute (1 to 8)" % touches)
	ok(sway_max > 0.03 and sway_max < 0.3, "dizzy: the view sways a little (%.2f m)" % sway_max)
	for i in 60 * 60:                                   # one minute walking
		cs.drive(1.0 / 60.0, 0.8, 0)
		if cs._once == "dizzy_stumble" and cs._t < 0.25:
			stumbles += 1
	ok(stumbles >= 2 and stumbles <= 12, "dizzy walking: %d stumbles in a minute (2 to 12)" % stumbles)
	cs.health = &""
	cs._once = ""
	for i in 60 * 5:
		cs.drive(1.0 / 60.0, 0.0, 0)
		cs.cam_sway(1.0 / 60.0)
	ok(cs.cam_sway(1.0 / 60.0) == Vector4.ZERO, "no sway once he is well again")
	# ------------------------------------------------ clothes
	var c := CaptainCoat.new()
	var at := func(arr: PackedFloat32Array, lane: int, u: float, z: float) -> float:
		return arr[(lane * CaptainCoat.ROWS + clampi(int(z / CaptainCoat.ZMAX * CaptainCoat.ROWS), 0, CaptainCoat.ROWS - 1)) * CaptainCoat.W + int(fposmod(u, 1.0) * CaptainCoat.W)]
	var run := func(secs: float, ctx: Dictionary) -> void:
		for i in int(secs * 10.0):
			c.update(0.1, ctx)
	run.call(6.0, {"ground": &"mud", "sink": 0.2, "speed": 0.8, "temp": 15.0})
	ok(at.call(c.mud, 1, 0.5, 0.1) > 0.8 and at.call(c.mud, 2, 0.0, 0.15) > 0.8, "mud cakes both boots and shins to the sink depth")
	ok(at.call(c.mud, 1, 0.5, 0.7) < 0.2, "but not the thighs")
	run.call(4.0, {"water": 0.6, "speed": 0.6, "temp": 15.0})
	ok(at.call(c.wet, 1, 0.3, 0.5) > 0.9 and at.call(c.wet, 0, 0.0, 1.4) < 0.1, "wading 0.6 m soaks to the waterline only")
	ok(at.call(c.mud, 1, 0.5, 0.1) < 0.2, "the river washes the mud off")
	c.clean(true)
	run.call(3.0, {"ground": &"mud", "sink": 0.2, "speed": 0.0, "stance": 1, "temp": 15.0})
	ok(at.call(c.mud, 2, 0.0, 0.45) > 0.5 and at.call(c.mud, 1, 0.0, 0.45) < 0.2, "kneeling in mud: the right knee, not the left")
	c.clean(true)
	run.call(3.0, {"ground": &"mud", "sink": 0.0, "speed": 0.4, "stance": 2, "temp": 15.0})
	ok(at.call(c.mud, 0, 0.0, 1.2) > 0.5 and at.call(c.mud, 0, 0.5, 1.2) < 0.1, "crawling in mud: the whole front, not the back")
	ok(at.call(c.mud, 3, 0.0, 1.0) > 0.5, "crawling: forearms in the mud too")
	c.clean(true)
	run.call(20.0, {"rain": 1.0, "temp": 12.0})
	ok(at.call(c.wet, 0, 0.0, 1.7) > at.call(c.wet, 1, 0.0, 0.3) + 0.2, "rain soaks the shoulders before the shins")
	c.soak(true)
	var w0: float = at.call(c.wet, 0, 0.0, 1.2)
	run.call(60.0, {"temp": 30.0, "wind": 8.0, "age": 10.0})
	ok(at.call(c.wet, 0, 0.0, 1.2) < w0 - 0.5, "clothes dry in the warm wind")
	c.clean(true)
	run.call(10.0, {"snow": 1.0, "temp": -8.0})
	ok(c.snow_top > 0.1, "falling snow settles on top of him")
	run.call(30.0, {"indoor": true, "temp": 20.0, "age": 4.0})
	ok(c.snow_top == 0.0, "it melts indoors")
	# progressive, never at once (Grigor 2026-12-13)
	c.clean(true)
	c.soak()
	run.call(0.3, {"temp": 15.0})
	var w_early: float = at.call(c.wet, 0, 0.0, 1.2)
	run.call(3.5, {"temp": 15.0})
	ok(w_early < 0.3 and at.call(c.wet, 0, 0.0, 1.2) > 0.9, "SOAK soaks him over a few seconds (%.2f after 0.3 s)" % w_early)
	c.clean()
	run.call(0.5, {"temp": 15.0})
	var w_mid: float = at.call(c.wet, 0, 0.0, 1.2)
	run.call(5.0, {"temp": 15.0})
	ok(w_mid > 0.6 and at.call(c.wet, 0, 0.0, 1.2) < 0.05, "CLEAN takes a few seconds too (%.2f after 0.5 s)" % w_mid)
	c.clean(true)
	run.call(0.5, {"water": 0.6, "speed": 0.6, "temp": 15.0})
	var wade_early: float = at.call(c.wet, 1, 0.3, 0.4)
	ok(wade_early > 0.1 and wade_early < 0.7, "wading in, the trousers soak through over a second or two (%.2f after 0.5 s)" % wade_early)
	c.clean(true)
	run.call(8.0, {"ground": &"snow", "sink": 0.25, "speed": 0.8, "temp": -5.0})
	ok(at.call(c.snow, 1, 0.5, 0.12) > 0.5 and at.call(c.snow, 1, 0.5, 0.42) < 0.15,
		"snow packs on the legs only up to the snow line, not higher (%.2f at 12 cm, %.2f at 42 cm in 25 cm snow)" % [at.call(c.snow, 1, 0.5, 0.12), at.call(c.snow, 1, 0.5, 0.42)])
	c.clean(true)
	c.injure(2, 0.5, 0.2)
	run.call(10.0, {"temp": 20.0})
	ok(c.inj[2].w > 0.25, "an open wound keeps bleeding")
	c.bandage(2)
	var b0: float = c.inj[2].w
	run.call(10.0, {"temp": 20.0})
	ok(c.inj[2].w == b0 and c.inj[2].x == 1.0, "a bandage stops it")
	print("RESULT %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
