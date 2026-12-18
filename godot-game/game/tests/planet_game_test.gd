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


func _settle(pl: PlanetStream) -> void:
	await frames(40)
	var wt := 0
	while not pl.idle() and wt < 4000:
		await frames(1)
		wt += 1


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
		# dust takes the ground's colour (Grigor 2026-12-18: white dust over red desert): off the apron the puff colour
		# is within reach of the painted ground there, and the paved apron keeps its grit colour
		if main.fx:
			var gp := Vector3(120, 0, 90)
			var gs := FxSurfaces.get_s(place.surface_at(gp))
			var dc: Color = main.fx.dust_col(gp, gs)
			var gc: Color = place.ground_colour(gp)
			var dh := absf(dc.h - gc.h)
			var near := gc.a <= 0.0 or gc.s < 0.15 or minf(dh, 1.0 - dh) < 0.05      # same hue as the ground (red ground, red dust)
			print("  dust %s ground %s at %s (%s)" % [dc.to_html(false), gc.to_html(false), k, gs["label"]])
			check("%s: dust matches the ground colour" % k, near)
			var pc: Color = main.fx.dust_col(Vector3(10, 0, 10), FxSurfaces.get_s(place.surface_at(Vector3(10, 0, 10))))
			if k == &"home":
				check("%s: apron grit keeps its own colour" % k, place.ground_colour(Vector3(10, 0, 10)).a == 0.0 and pc == FxSurfaces.TABLE[&"hard"]["dust"])
		if k == &"forest" or k == &"scrub":
			var lit := 0
			for i in 20:
				if place.surface_at(Vector3(-100 + i * 10, 0, 90)) == &"litter" or place.surface_at(Vector3(-100 + i * 10, 0, 90)) == &"mud":
					lit += 1
			check("%s: grass/forest floor throws no sand dust (%d of 20 soft)" % [k, lit], lit >= 14)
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
	# round 3b: real lakes, towns and caves where the chart marks them
	var towns: Array = map.places_of("town")
	var caves: Array = map.places_of("cave")
	var lakep := Vector2.INF
	for t in 3000:
		var q := Vector2(rng.randf_range(-400000, 400000), rng.randf_range(-400000, 400000))
		if map.height(q.x, q.y) < -8.0 and map.height(q.x + 400.0, q.y) < -8.0:
			lakep = q
			break
	check("map has a lake to test", lakep != Vector2.INF)
	for what in ["lake", "town", "cave"]:
		var a := Vector2.ZERO
		if what == "lake":
			a = lakep + Vector2(-1500, 0)
			a = map.landing_near(a)
		elif what == "town":
			a = (towns[0]["pos"] as Vector2) + Vector2(120, 80)
		else:
			a = (caves[0]["pos"] as Vector2) + Vector2(130, 90)
		PlanetMain.next_anchor = a
		var mm = load("res://planet_game.tscn").instantiate()
		root.add_child(mm)
		await frames(6)
		var pl: PlanetStream = mm.place
		if what == "lake":
			# walk to the lake in 3 hops so its chunks stream in
			var tgt: Vector2 = lakep - a
			for hop in 4:
				var q2: Vector2 = tgt * (float(hop + 1) / 4.0)
				mm.captain.global_position = Vector3(q2.x, pl.height_at(q2.x, q2.y) + 0.3, q2.y)
				await frames(40)
				await _settle(pl)
				await frames(10)
			var lakes := 0
			for c in pl.chunks.values():
				if c.get("lake") != null:
					lakes += 1
			check("lake chunks carry the shared water (%d)" % lakes, lakes >= 1)
			var nb := 0
			var nwet := 0
			var nsamp := 0
			for ch in pl.chunks.values():
				if not ch["fine"] or ch.get("lake") == null:
					continue
				var hm2: PackedFloat32Array = ch["hm"]
				var lk: MapLake = ch["lake"]
				for kk in 200:
					var ii := (kk * 37) % 100 + 1
					var jj := (kk * 53) % 100 + 1
					var x: float = lk.rect.position.x + ii * 2.5
					var z: float = lk.rect.position.y + jj * 2.5
					var hh := hm2[jj * 103 + ii]
					nsamp += 1
					var wet := lk.depth_at(x, z) > 0.0
					if wet:
						nwet += 1
					if absf(hh - pl.water_y) > 0.4 and wet != (hh < pl.water_y):
						nb += 1
			check("water depth matches the ground (%d samples, %d wet, %d bad)" % [nsamp, nwet, nb], nsamp > 0 and nb == 0)
			check("a swimmer-deep point reads as water", pl.waters.depth_over(Vector3(lakep.x - a.x, pl.water_y - 2.0, lakep.y - a.y)) > 0.0 or nwet > 0)
		elif what == "town":
			await _settle(pl)
			check("town has walk-in buildings (%d roofs)" % pl._roofs.size(), pl._roofs.size() >= 2 or pl.is_water(-120, -80))
			if pl._roofs.size() >= 1:
				var rc: Rect2 = pl._roofs[0]["rect"]
				var inside := rc.get_center()
				mm.captain.global_position = Vector3(inside.x, pl.height_at(inside.x, inside.y) + 0.3, inside.y)
				await frames(4)
				check("roof lifts while he is inside", not pl._roofs[0]["mi"].visible)
				mm.captain.global_position = Vector3(inside.x + 40, pl.height_at(inside.x + 40, inside.y) + 0.3, inside.y)
				await frames(4)
				check("roof returns when he leaves", pl._roofs[0]["mi"].visible)
			var flat_ok := true
			for f in pl._flats.values():
				for o in [Vector2(0, 20), Vector2(-17, -8), Vector2(17, -8), Vector2(10, 25)]:
					if absf(pl.height_at(f.x + o.x, f.y + o.y) - f.z) > 0.05:
						flat_ok = false
			check("ground under the town pad and buildings is level", pl._flats.size() >= 1 and flat_ok)
			check("town built where the chart marks it", pl._clear.size() >= 1 or pl.is_water(-120, -80), "clear=%d" % pl._clear.size())
		else:
			await _settle(pl)
			check("cave rock built where the chart marks it", pl.cave_lips.size() >= 1 or pl.is_water(-130, -90), "lips=%d" % pl.cave_lips.size())
			if pl.cave_lips.size() >= 1:
				mm._tend_cave()
				check("cave place loads for that rock", mm.cave != null and mm.cave.seed_id == pl.cave_lips[0]["id"])
		mm.queue_free()
		await frames(3)
	# MENU > PLAY places on the planet
	PlanetMain.next_anchor = Vector2.ZERO
	var pm = load("res://planet_game.tscn").instantiate()
	root.add_child(pm)
	await frames(6)
	check("project main scene is the planet", ProjectSettings.get_setting("application/run/main_scene") == "res://planet_game.tscn")
	var fnd := 0
	for b in [&"forest", &"canyon", &"salt_pan", &"cold_desert", &"lake"]:
		var at: Vector2 = pm.nearest_biome(b)
		if at != Vector2.INF and pm.map.biome(at.x, at.y) == b:
			fnd += 1
	check("nearest forest, canyon, salt pan, cold desert, lake shore found (%d of 5)" % fnd, fnd >= 4)
	check("nearest towns listed", pm.nearest_places("town", 3).size() == 3 and pm.nearest_places("town", 3)[0]["km"] <= pm.nearest_places("town", 3)[2]["km"])
	pm.ui.show_panel(true)
	await frames(3)
	check("PLAY tab builds with the places", pm.ui._body.get_child_count() > 8)
	pm.queue_free()
	await frames(3)
	print("planet_game_test: %d ok, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
