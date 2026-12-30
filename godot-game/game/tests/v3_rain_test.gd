extends SceneTree
## Rain, downpour and fog (12-29): called, build, soak the land, raise the creek, shorten sight and hearing, send Halden
## indoors in a downpour only, keep out of rooms, clear, dry; one weather at a time; the picker never sends sand to the forest.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_rain_test.gd
var main
var f := 0
var fails := 0
var st
var rn
var stage := 0
var t0 := 0
var sight0 := 0.0
var bolts := 0
var said := ""
var sky0 := 0.0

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
		if not x.has("bld") and not x.has("extra") and x["node"].visible:
			n += 1
	return n

func hear() -> void:
	for e in main.hud._toasts:
		if not said.contains(str(e[0])):
			said += str(e[0]) + "|"
	for b in main.hud.bubbles:
		if not said.contains(str(b["text"])):
			said += str(b["text"]) + "|"

func _process(_d) -> bool:
	f += 1
	RenderingServer.render_loop_enabled = f < 40 or f % 10 == 0      # needs --fixed-fps
	if f < 40:
		return false
	st = main.storm
	rn = st.rain_node
	var cb = main.play.combat
	var here: Vector3 = main.captain.global_position
	hear()
	var s := (f - t0) / 30.0
	match stage:
		0:
			ok(not st.busy() and rn._tint == null and rn._fog == null, "nothing made or drawn in dry weather")
			sight0 = cb.range_k()
			st.thunder.connect(func(_m): bolts += 1)
			main.ui_device_press("t_storm")
			ok(main.ui_test_rows().any(func(r): return r["id"] == "t_storm=pour"), "the Weather row opens to rain, downpour, fog and sand")
			main.ui_device_press("t_storm=pour")
			ok(rn.on and st.now_name() == "Downpour", "DOWNPOUR starts one")
			stage = 1
			t0 = f
		1:
			if f - t0 == 90:
				ok(said.contains("thunder"), "Ines calls it")
				ok(st.rain() < 0.01 and rn.over > 0.0, "the clouds close before the drops fall")
			if f - t0 == 30 * 80:
				ok(st.rain() > 0.95, "it pours")
				ok(is_equal_approx(st.wet_at(here), st.rain()), "he gets wet in the open")
				var room: Rect2 = main.scatter.inside[0]["rect"]
				var c := room.get_center()
				ok(st.wet_at(Vector3(c.x, 1, c.y)) == 0.0, "nobody gets wet in a room")
				ok(st.wet_at(Vector3(1500, 0, 100)) > 0.0, "it rains in the forest too")
				ok(st.wet_ground() > 0.9, "the land is soaked (%.2f)" % st.wet_ground())
				ok(st.creek_up() > 0.1, "the creek comes up (%.2f m)" % st.creek_up())
				ok(absf(cb.range_k() / sight0 - 0.6) < 0.03, "seen x%.2f as far" % (cb.range_k() / sight0))
				ok(absf(st.ears_k() - 0.35) < 0.03, "heard x%.2f as far" % st.ears_k())
				ok(main.cs.weather == (&"wind" if st.rain_node.squall() > 0.5 else &"rain"), "he walks with his collar up, or leans into a gust (%s)" % main.cs.weather)
				ok(folk_out() == 0, "Halden is indoors (%d still out)" % folk_out())
				ok(bolts >= 1 and bolts <= 6, "far thunder now and then (%d)" % bolts)
				main.cs.weather = &"cold"
			if f - t0 == 30 * 80 + 12:                 # (people look at the wind three times a second)
				ok(main.cs.weather == (&"wind" if st.rain_node.squall() > 0.5 else &"cold"), "a shiver set by somebody else is left alone")
				main.cs.weather = &""
				main.ui_device_press("t_storm=off")
				stage = 2
				t0 = f
		2:
			if not rn.on:
				ok(s < 60.0, "it clears within a minute (%.0f s)" % s)
				ok(is_equal_approx(cb.range_k(), sight0) and is_equal_approx(st.ears_k(), 1.0), "sight and hearing are back")
				ok(main.cs.weather == &"", "he stands easy")
				ok(rn.soak > 0.6 and rn._tint.visible, "puddles stay a while")
				ok(st.next_in > 600.0, "the next weather is a while off")
				var kinds := {}
				for i in 300:
					kinds[st.pick()] = true
				ok(not kinds.has("sand") and kinds.has("fog") and kinds.has("rain"), "no sandstorm over wet ground")
				stage = 3
				t0 = f
		3:
			if f - t0 == 30 * 45:
				ok(folk_out() >= 8, "people are out again (%d)" % folk_out())
				rn.skip(400.0)
			if f - t0 == 30 * 45 + 4:
				ok(rn.soak == 0.0 and st.creek_up() == 0.0 and not rn._tint.visible and not rn._fall.visible, "dry again, nothing drawn")
				var sand := 0
				for i in 300:
					sand += 1 if st.pick() == "sand" else 0
				ok(sand > 60, "sandstorms come on dry ground (%d of 300)" % sand)
				main.ui_device_press("t_storm=fog")
				stage = 4
				t0 = f
		4:
			if f - t0 == 30 * 60:
				ok(st.fog() > 0.95 and st.rain() == 0.0 and st.wet_at(here) == 0.0, "fog lies, nobody gets wet")
				ok(cb.range_k() / sight0 < 0.55, "town: seen x%.2f as far" % (cb.range_k() / sight0))
				var cr := Vector3(260, 0, ValleyMap.creek_z(260))
				ok(rn.sight_k(cr) < rn.sight_k(here), "thicker by the creek (x%.2f)" % rn.sight_k(cr))
				ok(is_equal_approx(st.ears_k(), 1.0), "heard as well as ever")
				ok(folk_out() >= 8, "Halden goes about its day in it")
				main.ui_device_press("t_storm=1")
				ok(st.on, "a sandstorm asked for takes over")
			if f - t0 == 30 * 140:
				ok(not rn.on and not rn._fog.visible, "the fog has gone")
				main.captain.position = Vector3(1500, main.ground.height_at(1500, 0), 0)
				st.stop()
			if f - t0 == 30 * 140 + 5:
				var sand2 := 0
				for i in 300:
					sand2 += 1 if st.pick() == "sand" else 0
				ok(sand2 == 0, "never sand in the forest")
				print("DONE fails=%d" % fails)
				quit(1 if fails else 0)
	return false
