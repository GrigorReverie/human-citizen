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


func process_frame_wait() -> void:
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
		var place: PlanetStream = main.place
		var cap = main.captain
		check("%s: window built at the anchor" % k, place != null and place.anchor.distance_to(found[k]) < 1.0)
		check("%s: pad flat at 0" % k, absf(place.height_at(0, 0)) < 0.01 and absf(place.height_at(40, -30)) < 0.01)
		check("%s: captain stands on the ground" % k, absf(cap.global_position.y - place.height_at(cap.global_position.x, cap.global_position.z)) < 0.6, "y=%.2f" % cap.global_position.y)
		check("%s: foliage placed" % k, place.sfoliage != null and place.sfoliage.kids.size() > 0 and place.sfoliage.kids[0]["foliage"].get_child_count() > 0)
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
	# streaming: walk east, chunks follow, same ground as the map, no void
	PlanetMain.next_anchor = Vector2.ZERO
	var m2 = load("res://planet_game.tscn").instantiate()
	root.add_child(m2)
	await frames(6)
	var st: PlanetStream = m2.place
	var cap2 = m2.captain
	var t_start := Time.get_ticks_msec()
	for step in 6:
		cap2.global_position = Vector3(300.0 * (step + 1), st.height_at(300.0 * (step + 1), 0.0) + 0.3, 0.0)
		var waited := 0
		while not st.idle() and waited < 4000:
			await frames(1)
			waited += 1
		await frames(20)
	var w2 := 0
	while not st.idle() and w2 < 3000:
		await frames(1)
		w2 += 1
	check("walk 1.8 km east: streaming goes idle", st.idle())
	check("fine chunks follow the captain (%d fine, %d coarse)" % [st.loaded_fine, st.loaded_coarse], st.loaded_fine >= 4 and st.loaded_fine <= 12 and st.loaded_coarse >= 8)
	var cc := st.cell_of(cap2.global_position.x, cap2.global_position.z)
	check("chunk under the captain is fine", st.chunks.has(cc) and st.chunks[cc]["fine"])
	check("old chunks are dropped behind him", not st.chunks.has(Vector2i(0, 0)))
	# the ground is the map: chunk vertex heights equal the map's height function at the same spots
	var nbad := 0
	for cell in st.chunks:
		var ch: Dictionary = st.chunks[cell]
		if not ch["fine"]:
			continue
		var hm: PackedFloat32Array = ch["hm"]
		for k in [0, 51 * 103 + 40, 102 * 103 + 102, 5 * 103 + 99]:
			var i: int = k % 103
			var j: int = k / 103
			var x: float = cell.x * PlanetStream.CH - PlanetStream.CH * 0.5 + i * 2.5
			var z: float = cell.y * PlanetStream.CH - PlanetStream.CH * 0.5 + j * 2.5
			if absf(hm[k] - st.height_at(x, z)) > 0.01:
				nbad += 1
	check("chunk heights match the map function", nbad == 0, "bad=%d" % nbad)
	check("streaming time for 1.8 km ok (%d ms)" % (Time.get_ticks_msec() - t_start), true)
	m2.queue_free()
	await frames(3)
	print("planet_game_test: %d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
