extends SceneTree
## The large cities on the globe and the map (Grigor 12-31: "Large cities should be marked on the map and ... on the globe
## as well, as those don't really change and they're known. The rest could be discoverable.")
## xvfb-run -a -s "-screen 0 393x852x24" godot --path . --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 -s res://tests/v3_cities_test.gd
## -- PART=map | fly (Ines takes him to Redstair)
var main
var f := 0
var fails := 0
var part := "map"
var o := {"save": "0", "time_run": "0", "t": "11", "wx": "0", "welcome": "0"}
var said := []


func ok(c: bool, s: String) -> void:
	print(("PASS " if c else "FAIL ") + s)
	if not c:
		fails += 1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("PART="):
			part = a.substr(5)
	if part == "fly":
		o["fly"] = "1"
		o["falt"] = "300"
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)


func done() -> bool:
	print("DONE %s fails=%d" % [part, fails])
	quit()
	return true


func _process(_d) -> bool:
	f += 1
	RenderingServer.render_loop_enabled = f < 4 or part == "map" and f > 40      # (needs --fixed-fps)
	if f < 40:
		return false
	return call("_" + part)


func _map() -> bool:
	var w = main.play.world
	var pl: Planet = main.ground.planet
	var dev = main.hud.device
	if f == 40:
		ok(w.cities.size() == 6, "six large cities")
		var names := []
		for e in w.cities:
			var g := pl.ground(e["at"].x, e["at"].y)
			ok(g.w <= 0.0 and g.x > PlanetRecipe.SEA_Y and sqrt(g.y * g.y + g.z * g.z) < 0.12, "%s stands on level, dry land (%s, %.0f m, slope %.2f)" % [e["name"], pl.land_at(e["at"].x, e["at"].y)["name"], g.x, sqrt(g.y * g.y + g.z * g.z)])
			names.append(e["name"])
		var known: Array = w.places().filter(func(p): return p["known"]).map(func(p): return p["name"])
		known.sort()
		names.append_array(["Halden Flats", "Sennet pad"])
		names.sort()
		ok(known == names, "known from the start: the cities, Halden and its pad, nothing else (%s)" % ", ".join(known))
		dev.open("map")
		dev.span = 9000.0
	if f == 50:
		var tags: Array = dev._city_tags()
		ok(tags.size() == 3 and tags[0][0]["name"] == "Redstair", "zoomed out, the map's edge shows the three nearest")
		for i in tags.size():
			ok(dev._map_rect().encloses(tags[i][1]) and not range(i).any(func(k): return (tags[k][1] as Rect2).intersects(tags[i][1]))
				and not dev._map_buttons().any(func(b): return (b[1] as Rect2).intersects(tags[i][1])), "%s's tag has its own room" % tags[i][0]["name"])
		dev._map_tap((tags[0][1] as Rect2).get_center())
		ok(w.waypoint_name == "Redstair" and w.waypoint.distance_to(w.cities[0]["at"]) < 1.0, "a tap on it: " + w.waypoint_line())
		dev._set_waypoint(null, "")
		dev.span = 1000.0
		ok(dev._city_tags().is_empty(), "close in, no tags")
		dev._to_globe()
		dev.globe.follow = false
		dev.globe.at = Vector2(12, 20)
	if f == 60 or f == 70:
		var g: V3Globe = dev.globe
		var on: Array = w.cities.filter(func(e): return g.on_sheet(e["ll"]) != null)
		for e in on:
			var r: Rect2 = dev._names.get(e["id"], Rect2())
			ok(dev._map_rect().encloses(r) and not dev._names.keys().any(func(k): return k != e["id"] and k != e["id"] + "_pin" and (dev._names[k] as Rect2).intersects(r)), "%s has its name on the globe, on no other" % e["name"])
			dev._globe_tap(r.get_center())
			ok(w.waypoint_name == e["name"], "a tap on the name sets the way there: " + w.waypoint_line())
			dev._set_waypoint(null, "")
		ok(on.size() >= (4 if f == 60 else 1), "%d of them on this side" % on.size())
		g.at = Vector2(5, -155)
	if f == 71:
		# over a pole and the date line the marks stay where they are on the globe
		var e: Dictionary = w.city("city_highdam")
		for q in [Vector2(60000, 0), Vector2(-200000, 90000), Vector2(150000, -150000), Vector2(300000, 300000), Vector2(-140000, 160000)]:
			var at: Vector2 = pl.here_of(e["ll"], q)
			ok(pl.lat_lon(at.x, at.y).distance_to(e["ll"]) < 0.01, "from %s the way to Highdam ends at Highdam (%d km)" % [q, at.distance_to(q) / 1000.0])
		# a town is found by going there; an old save forgets those he has never been near
		main.captain.position = Vector3(3500 + 120, 0, -620)
		w._mark_seen(Vector2(3500, -620), 200.0)
	if f == 100:
		ok(w.known.has("w_mill") and not w.known.has("w_steps"), "walking up to Tarrow Mill puts it on the map")
		var s: Dictionary = w.save_state()
		s["known"]["w_mill"] = 0.0
		s["known"]["w_steps"] = 0.0
		s = JSON.parse_string(JSON.stringify(s))
		w.load_state(s)
		ok(w.known.has("w_mill") and not w.known.has("w_steps") and w.known.has("halden"), "an older save keeps the towns he has been to, the others are to be found")
		return done()
	return false


func _fly() -> bool:
	var w = main.play.world
	var dev = main.hud.device
	if f == 40:
		main.play.noted.connect(func(t): said.append(t))
		dev.on_globe = true
		dev._guide_to("city_redstair", "Redstair")
		main.pilot_on()
	if main.core.arrived and not has_meta("at"):
		set_meta("at", f)
		ok(main.core.pos.distance_to(w.cities[0]["at"]) < 900.0, "Ines took her to Redstair in %d s" % ((f - 40) / 30))
		dev.open("map")
		dev._to_flat()
		dev.span = 20000.0
		dev.centre = main.core.pos
	if has_meta("at") and f > int(get_meta("at")) + 30:
		RenderingServer.render_loop_enabled = true
	if has_meta("at") and f == int(get_meta("at")) + 60:
		ok(said.filter(func(t): return t.contains("Redstair will stand")).size() == 1, "he is told once that nothing is built there yet")
		var tags: Array = dev._city_tags()
		ok(tags.size() == 3 and tags[0][0]["id"] == "halden", "the map out there shows the way home and the next cities")
		for i in tags.size():
			ok(dev._map_rect().encloses(tags[i][1]) and not range(i).any(func(k): return (tags[k][1] as Rect2).intersects(tags[i][1])), "%s's tag has its own room" % tags[i][0]["name"])
		root.get_texture().get_image().save_png("/tmp/redstair.png")
		return done()
	return done() if f > 9000 else false
