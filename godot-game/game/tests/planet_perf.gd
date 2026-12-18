extends SceneTree
## usage: -s planet_perf.gd -- label=x [start=air alt=.. x= z= hdg= speed= mode=flight] [zoom=72]
var main
var f := 0
var o := {}
var ms := []
var t_last := 0
var dc := 0.0
var pr := 0.0
var ob := 0.0
var proc := 0.0
var phys := 0.0
var WARM := 120
const N := 40
func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2: o[kv[0]] = kv[1]
	if o.has("warm"): WARM = int(o["warm"])
	if o.has("mx"):
		PlanetMain.next_anchor = Vector2(float(o["mx"]), float(o["mz"]))
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	f += 1
	if f == 3 and o.has("zoom"):
		main.rig._goal = float(o["zoom"]); main.rig.snap()
	if f == 3 and o.has("mid") and main.get("place") != null:
		main.place.mid_k = float(o["mid"])
	if f == 6 and o.has("off"):
		for nm in o["off"].split(","):
			var n = main.get_node_or_null(nm)
			if n != null:
				n.process_mode = Node.PROCESS_MODE_DISABLED
				if n is Node3D or n is CanvasLayer:
					n.visible = false
	if f == 3 and o.has("hide"):
		for h in o["hide"].split(","):
			var n = main.get(h)
			if n != null and n is Node3D: n.visible = false
	if f == 3 and o.get("tiles", "1") == "0" and main.get("far_land") != null:
		main.far_land.use_tiles = false
	if f == 3 and o.has("nohcopy"):
		for n in main.ship.find_children("*", "MeshInstance3D", true, false):
			if n.layers == 2: n.visible = false
	if f == 10 and o.get("where", "") == "t20in":
		main.captain.global_position = main.t20.to_global(Vector3(0.0, 1.6, 0.0))
	if f > 12 and o.has("hidecut"):
		main.t20.cut_model.visible = false
	if f > 12 and o.has("hidet20"):
		main.t20.visible = false
	if f > 12 and o.has("hideprops"):
		for n in main.get_children():
			if String(n.name).begins_with("@MeshInstance3D@") or String(n.name).begins_with("@Node3D@"):
				n.visible = false
	if o.has("trace") and f % 30 == 0 and main.get("place") != null:
		var pl = main.place
		var fp := Vector2(pl.focus.global_position.x, pl.focus.global_position.z)
		var c0: Vector2i = pl.cell_of(fp.x - pl.fine_r, fp.y - pl.fine_r)
		var c1: Vector2i = pl.cell_of(fp.x + pl.fine_r, fp.y + pl.fine_r)
		var want := 0
		var built := 0
		for j in range(c0.y, c1.y + 1):
			for i in range(c0.x, c1.x + 1):
				var cell := Vector2i(i, j)
				if pl.cell_dist(cell, fp) < pl.fine_r:
					want += 1
					var ch: Dictionary = pl.chunks.get(cell, {})
					if not ch.is_empty() and ch["fine"]:
						built += 1
		var under: Dictionary = pl.chunks.get(pl.cell_of(fp.x, fp.y), {})
		print("TRACE t=%d pos=(%.0f,%.0f) fine_r=%.0f fine %d/%d under=%s queue=%d busy=%s" % [f / 30, fp.x, fp.y, pl.fine_r, built, want, ("fine" if (not under.is_empty() and under["fine"]) else ("coarse" if not under.is_empty() else "NONE")), pl._queue.size(), pl._busy])
	var now := Time.get_ticks_usec()
	if f > WARM and f <= WARM + N:
		ms.append((now - t_last) / 1000.0)
		dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		pr += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		ob += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	t_last = now
	if f == WARM + N:
		ms.sort()
		var avg := 0.0
		for m in ms: avg += m
		avg /= ms.size()
		var cnt := {}
		for n in main.get_tree().root.find_children("*", "MeshInstance3D", true, false):
			var top = n
			var path := String(main.get_path_to(n)).split("/")[0]
			cnt[path] = cnt.get(path, 0) + 1
		var vis := {}
		for n in main.get_children():
			if n is Node3D:
				var c := 0
				for mi in n.find_children("*", "MeshInstance3D", true, false):
					if mi.is_visible_in_tree() and mi.layers == 1: c += 1
				vis[n.name] = c
		print("VISMESH ", vis)
		if o.has("kids"):
			var names := []
			for n in main.get_children():
				names.append(String(n.name) + ":" + n.get_class())
			print("LISTKIDS ", names)
		if o.has("midinfo"):
			for cell in main.place.chunks:
				var ch: Dictionary = main.place.chunks[cell]
				if int(ch["lvl"]) == 1:
					var fo: Foliage = ch["foliage"]
					var kinds := {}
					var tri := 0
					for g in fo.groups:
						if g["mi"].visible:
							var key: String = String(g["mi"].multimesh.mesh.resource_name)
							var tcount := 0
							for sidx in g["mi"].multimesh.mesh.get_surface_count():
								tcount += g["mi"].multimesh.mesh.surface_get_array_len(sidx)
							tri += tcount * g["mi"].multimesh.instance_count / 3
							var nm := String(g["mi"].multimesh.mesh.resource_name) + "/rep" + str(snappedf(g["rep"], 0.1)) + "/n" + str(g["mi"].multimesh.instance_count) + "/t" + str(tcount / 3)
							kinds[nm] = kinds.get(nm, 0) + 1
					print("MID ", cell, " groups ", fo.groups.size(), " visible tris ", tri, " cards ", fo.card_mis.size(), " card_mat ", fo.card_mat != null, " lod_on ", fo.lod_on)
					print("  GROUPS ", kinds)
					break
		print("INSIDE t20=", main.t20.inside, " cave_mode=", main.captain.mode)
		var pl = main.place
		if main.get("far_land") != null and main.far_land.enabled:
			print("TILES ", main.far_land.tiles.map(func(t): return t["centre"]), " busy ", main.far_land.tiles.map(func(t): return not t["job"].is_empty()), " ms ", main.far_land.tile_ms)
		if main.get("far_land") != null:
			var fl = main.far_land
			print("FAR enabled=", fl.enabled, " hole=", fl._hole, " coarse_r=", pl.coarse_r, " visible=", fl.is_visible_in_tree(), " cam_far=", main.rig.camera.far, " proj=", main.rig.camera.projection)
		print("CPU script process %.1f ms physics %.1f ms per frame" % [proc / N, phys / N])
		print("RESULT %s avg %.0f ms p90 %.0f draws %.0f tris %.0fk objs %.0f fine %d mid %d coarse %d builds %d zoom %.0f fine_r %.0f mid_r %.0f" % [o.get("label","?"), avg, ms[int(ms.size()*0.9)], dc/N, pr/N/1000.0, ob/N, pl.loaded_fine, pl.loaded_mid, pl.loaded_coarse, pl.chunk_builds, main.rig.camera.size, pl.fine_r, pl.mid_r])
		if o.has("shot"):
			root.get_texture().get_image().save_png(o["shot"])
		return true
	return false
