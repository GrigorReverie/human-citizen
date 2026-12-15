extends SceneTree
## Playtest of the generated planet window (Pip): godot --headless --fixed-fps 60 --path . -s res://tests/planet_game_test.gd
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
	# one landing per biome family the window dresses
	var want := [&"desert", &"canyon", &"forest", &"salt_pan", &"cold_desert", &"scrub"]
	var found := {}
	var tries := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	while found.size() < want.size() and tries < 4000:
		tries += 1
		var p := Vector2(rng.randf_range(-480000, 480000), rng.randf_range(-480000, 480000))
		var a := map.landing_near(p)
		var b := map.biome(a.x, a.y)
		if b in want and not found.has(b) and map._landable(a):
			found[b] = a
	found[&"home"] = Vector2.ZERO
	for k in found:
		PlanetMain.next_anchor = found[k]
		var main = load("res://planet_game.tscn").instantiate()
		root.add_child(main)
		await frames(6)
		var place: PlanetWindow = main.place
		var cap = main.captain
		check("%s: window built at the anchor" % k, place != null and place.anchor.distance_to(found[k]) < 1.0)
		check("%s: pad flat at 0" % k, absf(place.height_at(0, 0)) < 0.01 and absf(place.height_at(40, -30)) < 0.01)
		check("%s: captain stands on the ground" % k, absf(cap.global_position.y - place.height_at(cap.global_position.x, cap.global_position.z)) < 0.6, "y=%.2f" % cap.global_position.y)
		check("%s: foliage placed" % k, place.foliage != null and place.foliage.get_child_count() > 0)
		check("%s: ground height sane (%.0f m top)" % [k, place.top], place.top < 1500.0)
		check("%s: surface answers" % k, String(place.surface_at(Vector3(120, 0, 90))) != "")
		if k == &"home":
			main._toggle_chart()
			await frames(3)
			check("chart overlay fills the screen", main.chart_view != null and main.chart_view.size.is_equal_approx(main.get_viewport().get_visible_rect().size))
			main._toggle_chart()
		await frames(20)
		main.queue_free()
		await frames(3)
	print("planet_game_test: %d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
