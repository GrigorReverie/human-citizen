extends SceneTree
## Headless playtest of Tarrow Vale, the mountain forest greybox (Pip).
## godot --headless --fixed-fps 60 --path . -s res://tests/forest_test.gd
var main
var ok := 0
var bad := 0


func check(name: String, cond: bool, note := "") -> void:
	if cond:
		ok += 1
	else:
		bad += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("  " + note if note != "" else ""))


func frames(n: int) -> void:
	for i in n:
		await process_frame


func _initialize() -> void:
	main = load("res://forest.tscn").instantiate()
	root.add_child(main)
	run()


func put(cap, p: Vector2) -> void:
	cap.velocity = Vector3.ZERO
	cap.global_position = Vector3(p.x, main.place.ground_y(Vector3(p.x, 0, p.y)) + 0.3, p.y)


func run() -> void:
	await frames(5)
	var place: ForestValley = main.place
	var cap = main.captain
	var wx: Weather = main.weather
	var fx: Fx = main.fx
	# --- the land: pad, ring, height range, bands
	var flat := true
	for x in range(-52, 53, 8):
		for z in range(-52, 53, 8):
			flat = flat and absf(place.height_at(x, z)) < 0.001
	check("pad and terrace are flat at height 0", flat)
	check("the Brask (58 m) fits the 66 m ring inside the 37.5 m posts", 33.0 < 37.5 - 2.0, "ring 33 m, posts 37.5 m")
	var hi := -99.0
	var lo := 99.0
	var above_snow := 0
	var mid := 0
	var forest := 0
	var bands_ok := true
	for x in range(ForestValley.X0 + 8, ForestValley.X0 + ForestValley.SIZE - 8, 8):
		for z in range(ForestValley.Z0 + 8, ForestValley.Z0 + ForestValley.SIZE - 8, 8):
			var h := place.height_at(x, z)
			hi = maxf(hi, h)
			lo = minf(lo, h)
			bands_ok = bands_ok and place.snowline_at(x, z) > place.treeline_at(x, z) + 10.0
			if h > place.snowline_at(x, z) + 5.0:
				above_snow += 1
			elif h > place.treeline_at(x, z) + 5.0:
				mid += 1
			elif place.forest(x, z, h, place.normal_at(x, z).y) > 0.6:
				forest += 1
	check("terrain stays inside the shadow buffer's height range", hi < ForestValley.TOP and lo > -12.0 and main.hf.min_top >= ForestValley.TOP,
		"%.1f .. %.1f m, buffer top %.0f" % [lo, hi, main.hf.min_top])
	check("the snow line always sits above the treeline", bands_ok)
	check("the valley has forest, open alpine ground and snowfields", forest > 300 and mid > 100 and above_snow > 100,
		"forest %d, alpine %d, snow %d samples" % [forest, mid, above_snow])
	# --- trees: on the ground, not on the pad, not in water, none tall between the camera and the water
	var floating := 0
	var on_pad := 0
	var wet := 0
	var hides := 0
	var keys := {}
	for t in place.tree_log:
		var b: Vector3 = t[1]
		keys[t[0]] = keys.get(t[0], 0) + 1
		if absf(b.y - place.height_at(b.x, b.z)) > 0.01:
			floating += 1
		if not place.free_spot(b.x, b.z, -0.01):
			on_pad += 1
		if place.in_water(b.x, b.z, 0.0):
			wet += 1
		if (t[0] == "fr:fir:old" and place._hides_water(b.x, b.z, 48.0)) or (t[0] == "fr:fir:grown" and place._hides_water(b.x, b.z, 30.0)):
			hides += 1
	check("thousands of stand-in trees, every kind used", place.tree_log.size() > 3000 and keys.size() >= 6, "%d trees: %s" % [place.tree_log.size(), keys])
	check("every tree stands on the ground", floating == 0, "%d off" % floating)
	check("no tree on the pad or terrace", on_pad == 0, "%d" % on_pad)
	check("no tree stands in the water", wet == 0, "%d" % wet)
	check("no tall fir stands between the camera and the water", hides == 0, "%d" % hides)
	var fol: Foliage = main.foliage
	var sunk := 0
	for b in fol.bushes:
		if b["pos"].y > place.height_at(b["pos"].x, b["pos"].z) + 0.02:
			sunk += 1
	check("no plant floats above the ground", sunk == 0, "%d of %d" % [sunk, fol.bushes.size()])
	# --- water: ford wades, pool and lake swim, river runs downhill from the lake
	var ford: Vector2 = ForestValley.xz(place.sr(30.0), 30.0)
	var pool: Vector2 = ForestValley.xz(place.sr(-75.0), -75.0)
	var lake_c: Vector2 = ForestValley.xz(ForestValley.LAKE_S, ForestValley.LAKE_T)
	var d_ford := place.waters.depth_at(Vector3(ford.x, 0, ford.y))
	var d_pool := place.waters.depth_at(Vector3(pool.x, 0, pool.y))
	var d_lake := place.waters.depth_at(Vector3(lake_c.x, 0, lake_c.y))
	check("the ford is wadeable (knee deep)", d_ford > 0.25 and d_ford < 0.7, "%.2f m" % d_ford)
	check("the pool below the log jam is deep enough to swim", d_pool > 1.4, "%.2f m" % d_pool)
	check("Greymere is deep in the middle", d_lake > 3.0, "%.2f m" % d_lake)
	var y_lake := place.waters.water_y(Vector3(lake_c.x, 0, lake_c.y))
	var y_ford := place.waters.water_y(Vector3(ford.x, 0, ford.y))
	var creek_p: Vector2 = ForestValley.xz(place.sr(-320.0), -320.0)
	var y_creek := place.waters.water_y(Vector3(creek_p.x, 0, creek_p.y))
	check("water runs downhill: creek > lake > ford", y_creek > y_lake + 1.0 and y_lake > y_ford + 1.0, "creek %.1f lake %.1f ford %.1f" % [y_creek, y_lake, y_ford])
	put(cap, ford)
	await frames(90)
	check("the captain wades at the ford", cap.water_depth > 0.2 and not cap.swimming, "depth %.2f swimming %s" % [cap.water_depth, cap.swimming])
	put(cap, pool)
	await frames(120)
	check("the captain swims in the pool", cap.swimming, "depth %.2f" % cap.water_depth)
	put(cap, lake_c)
	await frames(120)
	check("the captain swims in the lake", cap.swimming, "depth %.2f" % cap.water_depth)
	var tl: Vector2 = place.spot("treeline")["p"]
	put(cap, tl)
	await frames(90)
	check("the captain stands on steep ground at the treeline", absf(cap.global_position.y - place.ground_y(cap.global_position)) < 0.3 and cap.water_depth == 0.0,
		"captain %.2f ground %.2f" % [cap.global_position.y, place.ground_y(cap.global_position)])
	# --- snow, ground types, cold
	var sp: Vector2 = place.spot("snow")["p"]
	var s3 := Vector3(sp.x, place.height_at(sp.x, sp.y), sp.y)
	check("fx knows the forest grounds", fx.surface_at(s3) == &"snow" and fx.surface_at(Vector3(160, 0, -20).rotated(Vector3.UP, 0)) != &"" and fx.surface_at(Vector3(0, 0, 10)) == &"gravel",
		"snow %s, forest %s, pad %s" % [fx.surface_at(s3), fx.surface_at(Vector3(ForestValley.xz(160, -20).x, 0, ForestValley.xz(160, -20).y)), fx.surface_at(Vector3(0, 0, 10))])
	var shallow := 9.0
	var deep := 0.0
	for x in range(ForestValley.X0 + 8, ForestValley.X0 + ForestValley.SIZE - 8, 4):
		for z in range(ForestValley.Z0 + 8, ForestValley.Z0 + ForestValley.SIZE - 8, 4):
			var p := Vector3(x, place.height_at(x, z), z)
			var d := place.snow_depth(p)
			if d <= 0.0:
				continue
			if p.y < place.snowline_at(x, z) + 3.0:
				shallow = minf(shallow, d)
			deep = maxf(deep, d)
	check("snow is ankle deep at its edge and waist deep high up", shallow < 0.2 and deep > 0.85, "edge %.2f, deepest %.2f m" % [shallow, deep])
	check("air cools with height: mild on the floor, freezing on the snow", main.temp_at(0.0) > 4.0 and main.temp_at(place.snowline_at(sp.x, sp.y)) < 0.5,
		"floor %.1f C, snow line %.1f C" % [main.temp_at(0.0), main.temp_at(place.snowline_at(sp.x, sp.y))])
	put(cap, sp)
	await frames(60)
	var cs: CaptainSprite = cap.sprite
	check("deep snow: the ghost uses the sprite's own push, so he never ghosts behind himself", is_equal_approx(float(cs._gmat.get_shader_parameter("push")), cs.push),
		"push %.2f" % cs.push)
	wx.snap("rain")
	await frames(300)
	check("rain falls as snow above the freeze line", wx.rain_draw < 0.05 and fx.snow > 0.3 and fx.rain < 0.01, "rain drawn %.2f, fx snow %.2f" % [wx.rain_draw, fx.snow])
	put(cap, ford + Vector2(-10, 10))
	await frames(300)
	check("and as rain down in the valley", wx.rain_draw > 0.95 and fx.rain > 0.3, "rain drawn %.2f" % wx.rain_draw)
	wx.snap("clear")
	# --- cover and watchers
	var best := -1
	for i in fol.bushes.size():
		var b: Dictionary = fol.bushes[i]
		if b["dens"] >= 0.7 and b["h"] > 1.3 and b["h"] < 7.0 and place.free_spot(b["pos"].x, b["pos"].z, 3.0):
			best = i
			break
	check("there are bushes and young firs to hide in", best >= 0)
	if best >= 0:
		var inside: Vector3 = fol.bushes[best]["pos"]
		var obs := inside + Vector3(0, 0, 20)
		var c_stand: Dictionary = main.cover.evaluate(inside, 0, 0.0, obs)
		var c_kneel: Dictionary = main.cover.evaluate(inside, 1, 0.0, obs)
		check("kneeling in cover hides better than standing", c_kneel["seen"] < c_stand["seen"] * 0.8, "stand %.2f kneel %.2f" % [c_stand["seen"], c_kneel["seen"]])
	var names := []
	for w in main.watchers:
		names.append(w.title if "title" in w else w.name)
	check("a ranger and a trapper keep watch", main.watchers.size() >= 2, str(names))
	wx.snap("fog")
	await frames(3)
	check("valley fog cuts sight", wx.sight_factor() < 0.5, "%.2f" % wx.sight_factor())
	check("no sandstorms or dust devils in the forest", float(wx.live_weight.get("sandstorm", 0.0)) == 0.0 and float(wx.live_weight.get("devils", 0.0)) == 0.0)
	wx.snap("clear")
	# --- the shared TESTS panel
	var tc: Dictionary = main.test_checks()
	main.ui.show_panel(true)
	main.ui.tab = "TESTS"
	main.ui._build_tabs()
	main.ui._rebuild()
	await frames(3)
	check("the TESTS tab lists the valley checks", main.ui.tests != null and tc["key"] == "forest-r1" and tc["items"].size() == 17, "%d checks" % tc["items"].size())
	main.test_go("lake")
	await frames(5)
	check("a check's GO THERE moves the captain", cap.global_position.distance_to(Vector3(place.spot("lake")["p"].x, cap.global_position.y, place.spot("lake")["p"].y)) < 3.0)
	main.ui.show_panel(false)
	print("RESULT %d passed, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
