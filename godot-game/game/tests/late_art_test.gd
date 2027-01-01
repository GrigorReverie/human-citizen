extends SceneTree
## Pictures that come late, as on a phone (01-01, Grigor: "a lot of white squares on each of the new biomes"): he jumps to a
## land whose packs are still on their way, or never come. Nothing may be drawn without its picture, and once they are in
## everything stands there as if they had been there from the start. godot ... -s res://tests/late_art_test.gd
var main
var bad := 0
var blank := {}
func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "10", "wx": "0", "welcome": "0", "squad": "pick"})
	root.add_child(main)
	run()
func ok(c: bool, t: String) -> void:
	print("  ok   " if c else "  FAIL ", t)
	bad += 0 if c else 1
## atlases that are being drawn without a picture
func look() -> void:
	for k in main.pieces.chunks:
		for c in main.pieces.chunks[k].get_children():
			if c is MultiMeshInstance3D and c.visible and c.has_meta("real_atlas") and c.material_override.get_shader_parameter("col") == null:
				blank[c.get_meta("real_atlas")] = true
func until(f: Callable, ms: int) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await process_frame
		look()
		if f.call():
			return true
	return false
## square -> how many things of the lands stand in it
func things() -> Dictionary:
	var out := {}
	for k in main.pieces.obs:
		if k is Vector2i:
			out[k] = main.pieces.obs[k].filter(func(e): return String(main.pieces.piece(e[0])["atlas"]).begins_with("land_")).size()
	return out
func sum(d: Dictionary) -> int:
	return d.values().reduce(func(a, b): return a + b, 0)
func run() -> void:
	RenderingServer.render_loop_enabled = false
	await until(func(): return main.pieces != null and main.land != null and main.land.growth != null and Engine.get_process_frames() > 60, 60000)
	var at := {}
	for s in main.jump_spots():
		at[s["id"]] = s["ll"]
	var calm := func(): return not main.jumper.busy and main.dressed() and main.land.growth.late.is_empty()
	for id in ["forest", "jungle", "grass"]:
		main.jump_to(at[id])
		await until(calm, 30000)
		await until(func(): return false, 800)
		var want := things()
		main.jump_to(at["halden"])
		await until(calm, 30000)
		await until(func(): return main.pieces._atlas_on.keys().all(func(a): return not String(a).begins_with("land_") or not main.pieces._atlas_on[a]), 15000)
		blank.clear()
		# the packs come in one after the other, the last after he has been let see
		var n := 0
		for a in LandKits.atlases(id, main.pieces.lib) + ["land_coast"]:
			n += 1
			OutfitPack.slow[a] = Time.get_ticks_msec() + 7000 + 2000 * n
		main.jump_to(at[id])
		await until(func(): return not main.jumper.busy, 20000)
		ok(sum(things()) < sum(want), "%s: he sees it before every picture is in (%d of %d things)" % [id, sum(things()), sum(want)])
		ok(await until(calm, 30000), "%s: all pictures came" % id)
		await until(func(): return false, 1500)
		ok(blank.is_empty(), "%s: nothing was drawn without its picture %s" % [id, blank.keys()])
		var now := things()
		var both := want.keys().filter(func(k): return now.has(k))
		var off := both.filter(func(k): return now[k] != want[k])
		ok(sum(want) > 20 and both.size() * 2 > want.size() and off.is_empty(), "%s: everything stands there (%d of %d, %d squares, not the same: %s)" % [id, sum(now), sum(want), both.size(), off.map(func(k): return [k, now[k], want[k]])])
		for a in main.pieces._atlas_on:
			if main.pieces._atlas_on[a] and main.pieces.mats[a].get_shader_parameter("col") == null:
				ok(false, "%s: %s counts as loaded without a picture" % [id, a])
		OutfitPack.slow.clear()
		main.jump_to(at["halden"])
		await until(calm, 30000)
	# a pack that never comes: bare ground, no white squares, and he is not kept in the dark
	blank.clear()
	for a in LandKits.atlases("lava", main.pieces.lib):
		OutfitPack.slow[a] = 1 << 40
	var t0 := Time.get_ticks_msec()
	main.jump_to(at["lava"])
	await until(func(): return not main.jumper.busy, 30000)
	var t := Time.get_ticks_msec() - t0
	await until(func(): return false, 2000)
	ok(blank.is_empty(), "no pictures at all: nothing blank is drawn %s" % [blank.keys()])
	ok(t < 12000, "no pictures at all: he sees the land after %.1f s" % (t / 1000.0))
	print("late_art_test: %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	quit(bad)
