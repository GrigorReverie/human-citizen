extends SceneTree
## Halden close up and far off (ZoomDetail): the fine pictures come and go with the zoom, bit by bit, video memory never goes above
## what the wide view needed by more than a little, and out of the place nothing is held.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 590x1278 --fixed-fps 60 --path . -s res://tests/zoom_detail_test.gd -- fine=1
var main
var f := 0
var bad := 0
var peak := 0.0
var wide := 0.0
var jump := 0.0
var last := -1.0
var seen := {}
var forest_seen := false


func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"at": "138,-28", "welcome": "0", "hud": "0", "save": "0", "wx": "0", "time_run": "0", "t": "15", "zoom": "70"})
	root.add_child(main)


func ok(b: bool, s: String) -> void:
	print("PASS " if b else "FAIL ", s)
	bad += 0 if b else 1


func vm() -> float:
	return Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0


func _process(_d) -> bool:
	f += 1
	var z: ZoomDetail = main.zoom_detail
	RenderingServer.render_loop_enabled = f < 8 or f % 50 == 0        # (needs --fixed-fps)
	if f > 60:
		peak = maxf(peak, vm())
		if last >= 0.0:
			jump = maxf(jump, absf(z.k - last))
		last = z.k
		seen[main.pixel._step] = true
	if f == 300:
		wide = vm()
		ok(z.on == "" and z._page == null and main.pieces.close_r == 0.0, "far off: nothing fine is held")
		for a in ["camp", "camp_cut", "cave"]:
			if main.pieces.mats.has(a):
				ok(main.pieces.mats[a].get_shader_parameter("fine") == null, "nor by %s" % a)
		print("MEMORY far off %.0f MB" % wide)
	if f > 300 and f <= 500:
		main.rig._goal = lerpf(70.0, 14.0, (f - 300) / 200.0)
	if f == 800:
		ok(z.on == "halden" and z.k > 0.99, "close up: the fine pictures are in (%.2f)" % z.k)
		ok(not main.pieces._atlas_on.get("brask_wreck", false), "the far wreck let its pictures go")
		print("MEMORY close up %.0f MB, held %s" % [vm(), main.pieces._atlas_on.keys().filter(func(a): return main.pieces._atlas_on[a])])
		ok(vm() < wide + 6.0, "close up is no heavier than far off by more than 6 MB (%.0f, %.0f)" % [vm(), wide])
	if f > 800 and f <= 1000:
		main.rig._goal = lerpf(14.0, 70.0, (f - 800) / 200.0)
	if f == 1350:
		ok(z.on == "" and z._page == null, "out again: let go")
		ok(main.pieces._atlas_on.get("forest", false), "the far things are back (held back: %s)" % str(main.pieces._held_back.keys()))
		for k in main.pieces.chunks:
			for c in main.pieces.chunks[k].get_children():
				# (what stands over 600 m off may stay away: the crash site's scar and the like)
				if c.has_meta("far_off") and main.pieces._any_near(c.get_meta("spots"), Vector2(main.rig.target.global_position.x, main.rig.target.global_position.z), 400.0):
					bad += 1
					print("FAIL still hidden: %s %s" % [k, c.get_meta("atlas")])
		for e in main.pieces._cells:
			if e[0] != null and is_instance_valid(e[0]) and e[0].visible and not main.pieces._atlas_on.get(e[2], false):
				bad += 1
				print("FAIL drawn without its pictures: ", e[2])
		ok(seen.size() == 4, "all four pixel sizes on the way %s" % str(seen.keys()))
		main.rig._goal = 14.0
	if f == 1600:
		ok(z.k > 0.99, "and in again (%.2f)" % z.k)
		main.captain.position = Vector3(480, main.ground.height_at(480, 300), 300)
	if f == 1900:
		ok(z.on == "" and not z.held.has("halden") and z.held.has("desert"), "out in the desert nothing of Halden is held, the desert's own page is in (%s)" % str(z.held.keys()))
		ok(jump < 0.06, "never a jump (%.3f a frame at most)" % jump)
		ok(peak < 240.0, "video memory %.0f MB at most" % peak)
		print("DONE %d failed" % bad)
		quit(bad)
	return false
