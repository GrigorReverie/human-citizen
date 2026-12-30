extends SceneTree
## The sandstorm (12-28): it is called, arrives, shrinks everybody's sight, sends Halden indoors, pushes a low ship,
## clears, and everything goes back to how it was. No storm in the cave or the forest.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_storm_test.gd
var main
var f := 0
var fails := 0
var st
var stage := 0
var said := false
var t0 := 0
var homes := []
var sight0 := 0.0
var last_hud := ""

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "13", "at": "104,-10", "time_run": "0"})
	root.add_child(main)

func folk_out() -> int:
	var n := 0
	for x in main.folk.folk:
		if not x.has("bld") and not x.has("extra") and not x.has("stay") and x["node"].visible:
			n += 1
	return n

func toasts() -> String:
	var s := ""
	for e in main.hud._toasts:
		s += str(e[0]) + "|"
	for b in main.hud.bubbles:
		s += str(b["text"]) + "|"
	return s

func _process(_d) -> bool:
	f += 1
	# only every 10th frame is drawn (the log does not need pictures; needs --fixed-fps; draw all when saving a still)
	RenderingServer.render_loop_enabled = f < 40 or f % 10 == 0
	if f < 40:
		return false
	st = main.storm
	var cb = main.play.combat
	match stage:
		0:
			ok(not st.on and not st.auto, "scripted runs keep clear skies")
			ok(st._dust == null, "nothing made or drawn before the first storm")
			sight0 = cb.range_k()
			homes = main.folk.folk.map(func(x): return x["p"])
			ok(folk_out() >= 8, "people about in Halden (%d)" % folk_out())
			ok(main.ui_test_rows().any(func(r): return r["id"] == "t_storm"), "the YOU page has a Sandstorm row")
			main.ui_device_press("t_storm")
			ok(main.ui_test_rows().any(func(r): return r["id"] == "t_storm=2"), "it opens to Light / Heavy / Blackout")
			main.ui_device_press("t_storm=1")
			ok(st.on and st.level == 1, "HEAVY starts one")
			stage = 1
			t0 = f
		1:
			if st._arrive - st.t < 30.0:
				said = said or toasts().contains("northwest")
			if f - t0 == 45:
				ok(st.here() < 0.01 and is_equal_approx(cb.range_k(), sight0), "nothing changes before the wall arrives")
			if st.here() > 0.95:
				ok(said, "Ines calls it with the direction, half a minute ahead")
				ok(absf((f - t0) / 30.0 - V3Storm.AHEAD_ASK / 7.4) < 4.0, "the wall arrives when expected (%.0f s)" % ((f - t0) / 30.0))
				ok(absf(28.0 * cb.range_k() / sight0 - 7.0) < 1.0, "a scout sees him from about 7 m (%.1f)" % (28.0 * cb.range_k() / sight0))
				stage = 2
				t0 = f
		2:
			if f - t0 == 30 * 8:
				ok(main.cs.weather == &"dust" or st._lee > 0.5, "he leans into it")
			if f - t0 == 30 * 35:
				ok(folk_out() == 0, "Halden is indoors (%d still out)" % folk_out())
				ok(st.laid > 0.3, "sand settles")
				main.captain.position = Vector3(1500, main.ground.height_at(1500, 0), 0)
			if f - t0 == 30 * 35 + 3:
				ok(st.here() < 0.01, "no sandstorm in the forest")
				main.captain.position = Vector3(104, main.ground.height_at(104, -10), -10)
				main.ui_device_press("t_storm")
				main.ui_device_press("t_storm=off")
				stage = 3
				t0 = f
		3:
			if not st.on:
				ok((f - t0) / 30.0 < 34.0, "it clears in half a minute (%.0f s)" % ((f - t0) / 30.0))
				ok(is_equal_approx(cb.range_k(), sight0), "sight is back")
				ok(main.cs.weather == &"", "he stands easy again")
				ok(st.next_in > 600.0, "the next one is a while off")
				stage = 4
				t0 = f
		4:
			if f - t0 == 30 * 60:
				ok(folk_out() >= 8, "people are out again (%d)" % folk_out())
				var off := 0
				for i in homes.size():
					var x: Dictionary = main.folk.folk[i]
					if x["role"] in ["loiter", "kneel"] and not x.has("extra") and not x.has("stay") and (x["p"] as Vector2).distance_to(homes[i]) > 0.6:
						off += 1
				ok(off == 0, "everyone is back at their own spot (%d not)" % off)
				ok(not st._dust.visible or st.laid > 0.0, "the storm pass is off once the sand has blown away")
				# a second one with the ship low in it
				main._take_off(true)
				stage = 5
				t0 = f
		5:
			if f - t0 == 30 * 12:
				main.core.vel = Vector2.ZERO
				st.start(2)
				st.skip(75.0)
				ok(st.sight_k() < 0.2, "a blackout cuts sight to about 3 m (x%.2f)" % st.sight_k())
				t0 = f - 30 * 12 - 1
				homes = [main.core.pos]
				sight0 = 0.0
			elif f - t0 > 30 * 12:
				sight0 = maxf(sight0, main.core.vel.length())
				if f - t0 > 30 * 27:
					ok(sight0 > 0.15 and sight0 < 6.0, "low down she is pushed about, gently (%.2f m/s at most)" % sight0)
					ok(main.core.pos.distance_to(homes[0]) < 25.0, "but she holds her place (%.1f m off)" % main.core.pos.distance_to(homes[0]))
					print("DONE fails=%d" % fails)
					quit(1 if fails else 0)
	if f > 30 * 400:
		print("FAIL ran out of time at stage %d" % stage)
		print("DONE fails=%d" % (fails + 1))
		quit(1)
	return false
