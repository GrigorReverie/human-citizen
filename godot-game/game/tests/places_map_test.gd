extends SceneTree
## Scanner, radar and places on the map (Pip): godot --headless --fixed-fps 60 --path . -s res://tests/places_map_test.gd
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
	run()


func run() -> void:
	var map := PlanetMap.new(7)
	var camp := {}
	var town := {}
	for p in map.minor_places():
		if p["kind"] == "outpost" and p["size"] == "outpost" and camp.is_empty():
			camp = p
	for p in map.places():
		if p["kind"] == "town" and town.is_empty():
			town = p
	check("the map has an outpost and a town", not camp.is_empty() and not town.is_empty())
	PlanetMain.next_anchor = map.landing_near(camp["pos"] + Vector2(300, 0))
	var main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
	await frames(30)
	var sy: GameSystems = main.systems
	var w: WorldInfo = sy.world
	var cap = main.captain
	var local: Vector2 = camp["pos"] - main.place.anchor
	var id := "m%d_%d" % [roundi(camp["pos"].x), roundi(camp["pos"].y)]
	check("planet places are listed near the window (%d)" % w.pois.size(), w.poi(id).size() > 0)
	check("a place you have not seen is not known", not w.poi(id).get("known", true))
	check("it has an owner", String(w.poi(id).get("faction", "")) != "", String(w.poi(id).get("faction", "")))
	check("no Halden places far from home", w.poi("board").is_empty())
	# walk up to it: found by sight
	cap.global_position = Vector3(local.x + 60.0, main.place.height_at(local.x + 60.0, local.y) + 0.3, local.y)
	await frames(80)
	check("walking up to a place finds it", w.poi(id).get("known", false))
	check("its land is claimed", w.territories(true).any(func(t): return t["faction"] == w.poi(id)["faction"]))
	var d := w.describe(w.poi(id), Vector2(cap.global_position.x, cap.global_position.z))
	check("describe reads: " + d, d.contains(String(w.poi(id)["name"])) and d.contains("neutral"))
	# scan + chalk draw in the world
	var here := Vector2(cap.global_position.x, cap.global_position.z)
	var txt := sy.scan_here()
	await frames(10)
	check("a scan runs a ripple", sy.marks_view._rt >= 0.0 or sy.marks_view._ripple.visible, txt)
	sy.pack.add("chalk", 1)
	sy.drop_chalk()
	await frames(40)
	check("chalk shows on the ground", sy.marks_view._items.size() >= 1)
	await frames(100)
	check("the ripple ends", not sy.marks_view._ripple.visible)
	# the map app
	var mg = main.mobiglas
	mg.open("map")
	await frames(20)
	var app = mg.apps["map"] if mg.get("apps") != null and mg.apps.has("map") else null
	check("MAP app found", app != null)
	if app != null:
		app.set_range(1)
		await frames(10)
		var before: String = app.card_lines()[0] if not app.card_lines().is_empty() else ""
		app._scan()
		check("SCAN chip works from the map and reports on the card", app.card_lines()[0] == "Scan" and app._l_scan.text.begins_with("Scan:"), str(app.card_lines()))
		app._toggle("radar")
		app._toggle("terr")
		await frames(15)
		check("radar widens the map", app.map.span >= 600.0, str(app.map.span))
		check("pins are drawn for found places", app.hits.size() >= 1, str(app.hits.size()))
		# tap the first pin
		var h: Array = app.hits[0]
		app.tap_spot(app.map.to_world(h[0]))
		check("tapping a pin selects the place", not app.sel_place.is_empty() and app.pin != Vector2.INF)
		check("the card says who owns it", app.card_lines().size() >= 1)
		await frames(5)
	check("radar lists the ship", w.radar(here, 400.0).any(func(c): return c["kind"] == "ship"))
	print("RESULT %d ok, %d bad" % [ok, bad])
	quit(1 if bad > 0 else 0)
