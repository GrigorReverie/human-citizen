extends SceneTree
## Halden's own pictures (the town, the desert's rocks, the cave's mouth) are put away while he is on the far side of the
## planet, and are all back when he comes home. godot --headless ... -s res://tests/far_pictures_test.gd
var main
var bad := 0
func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "10", "wx": "0", "welcome": "0"})
	root.add_child(main)
	run()
func ok(c: bool, t: String) -> void:
	print("  ok   " if c else "  FAIL ", t)
	bad += 0 if c else 1
func wait(n: int) -> void:
	for i in n:
		await process_frame
## what is laid out within r metres of him (the picture ends about 50 m off), and which of it can't be seen
func near(r: float) -> Dictionary:
	var at := Vector2(main.where().x, main.where().z)
	var d := {"n": 0, "blank": []}
	for k in main.pieces.chunks:
		if main.pieces.out_of_sight.has(k):
			continue
		for c in main.pieces.chunks[k].get_children():
			if c is MultiMeshInstance3D and c.has_meta("real_atlas") and c.has_meta("spots") and main.pieces._any_near(c.get_meta("spots"), at, r):
				var a: String = c.get_meta("real_atlas")
				d["n"] += 1
				if not c.visible or main.pieces.mats[a].get_shader_parameter("col") == null:
					d["blank"].append("%s/%s (%s)" % [k, a, c.get_meta("atlas")])
	return d
func jump(ll: Vector2) -> void:
	main.jump_to(ll)
	for i in 900:
		await process_frame
		if i > 20 and not main.jumper.busy:
			break
func run() -> void:
	RenderingServer.render_loop_enabled = false
	await wait(150)
	var was := near(60.0)
	ok(was["n"] > 3 and was["blank"].is_empty(), "at the start %d sets stand near him, none blank %s" % [was["n"], was["blank"]])
	var h := Vector2(main.where().x, main.where().z)
	var home: Vector2 = main.ground.planet.lat_lon(h.x, h.y)
	for q in main.jump_spots():
		if q["id"] == "grass":
			await jump(q["ll"])
	await wait(600)
	ok(not main.pieces._atlas_on.get("town", false), "in the Grassland the town's pictures are put away")
	var there := near(60.0)
	ok(there["blank"].is_empty(), "nothing near him there is blank %s" % [there["blank"]])
	await jump(home)
	var back := near(60.0)
	ok(back["n"] >= was["n"] - 1 and back["blank"].is_empty(), "home again: %d sets near him, none blank 20 frames on %s" % [back["n"], back["blank"]])
	# and out along the ground, then back at 150 m/s: the cave's mouth is there before it can be seen
	main.captain.position = Vector3(1900, main.ground.height_at(1900, 0), 0)
	await wait(300)
	for x in range(1900, 560, -5):
		main.captain.position = Vector3(x, main.ground.height_at(x, -60), -60)
		await process_frame
	var cave := near(60.0)
	ok(cave["blank"].is_empty(), "by the cave: %d sets, none blank %s" % [cave["n"], cave["blank"]])
	print("far pictures: ", "all good" if bad == 0 else "%d bad" % bad)
	quit(bad)
