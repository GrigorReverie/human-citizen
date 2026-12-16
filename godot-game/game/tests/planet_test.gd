extends SceneTree
## Planet map test: godot --headless --path . -s tests/planet_test.gd [-- out.png]
## Checks the 1,000 km map is deterministic, home is a flat desert, there is variety, and writes the chart.

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _init() -> void:
	var t0 := Time.get_ticks_msec()
	var m := PlanetMap.new(7)
	var m2 := PlanetMap.new(7)
	check(m.height(1234.0, -5678.0) == m2.height(1234.0, -5678.0), "same seed gives the same ground")
	check(PlanetMap.new(8).height(1234.0, -5678.0) != m.height(1234.0, -5678.0), "another seed gives other ground")
	check(m.biome(0, 0) == &"desert", "home is desert flats")
	check(absf(m.height(0, 0) - 160.0) < 1.0 and m.slope(0, 0) < 0.01, "home pad is flat")
	check(m.temp(0, 0) > 20.0, "home is warm (%.1f C)" % m.temp(0, 0))
	var c := PlanetChart.new(m, 400)
	while c.step(16):
		pass
	var n := 400 * 400
	for k in c.counts:
		print("  %-12s %5.1f %%" % [k, 100.0 * c.counts[k] / n])
	check(c.counts.size() >= 6, "at least 6 biomes appear (%d)" % c.counts.size())
	check(float(c.counts.get(&"lake", 0)) / n > 0.01, "lakes cover over 1 percent")
	check(float(c.counts.get(&"lake", 0)) / n < 0.2, "lakes cover under 20 percent")
	check(float(c.counts.get(&"desert", 0)) / n > 0.1, "desert is a big part")
	var pl := m.places()
	var towns := m.places_of("town")
	var caves := m.places_of("cave")
	print("  places: %d towns, %d caves" % [towns.size(), caves.size()])
	check(towns.size() >= 4, "at least 4 towns")
	check(caves.size() >= 8, "at least 8 caves")
	var t1 := Time.get_ticks_msec()
	var outs := m.places_of("outpost")
	print("  small places: %d outposts, %d caves in %d ms" % [outs.size(), m.places_of("cave").size(), Time.get_ticks_msec() - t1])
	check(outs.size() > 600, "hundreds of outposts (%d)" % outs.size())
	check(m.places_of("cave").size() > 300, "hundreds of caves")
	for p in outs:
		check(m.height(p["pos"].x, p["pos"].y) > 0.0, "%s is on dry land" % p["name"])
		if fails > 5:
			break
	for p in pl:
		var pp: Vector2 = p["pos"]
		if p["kind"] != "cave":
			check(m.height(pp.x, pp.y) > 0.0, "%s is on dry land" % p["name"])
	# fog: never seen = black, then a walk reveals
	var f := PlanetChart.new(m, 200)
	while f.step(32):
		pass
	check(f.image.get_pixel(100, 100) == Color.BLACK, "unseen chart is black")
	f.reveal(Vector2.ZERO, 60_000.0)
	f.repaint()
	check(f.image.get_pixel(100, 100) != Color.BLACK, "walked ground shows")
	var out := "/tmp/planet_chart.png"
	for a in OS.get_cmdline_user_args():
		out = a
	c.fog = false
	c.repaint()
	c.with_markers(Vector2(120_000, -80_000), Vector2.ZERO).save_png(out)
	f.with_markers(Vector2.INF, Vector2.ZERO).save_png(out.replace(".png", "_fog.png"))
	print("chart saved %s, %d ms" % [out, Time.get_ticks_msec() - t0])
	print("planet_test: %d failed" % fails)
	quit(1 if fails > 0 else 0)
