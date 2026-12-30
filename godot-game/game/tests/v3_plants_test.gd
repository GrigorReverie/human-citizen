extends SceneTree
## Plants give way and swing back; long grass grows where it should (12-30).
## godot --headless --fixed-fps 60 --path . -s res://tests/v3_plants_test.gd
var bad := 0


func ok(c: bool, what: String) -> void:
	print("PASS " if c else "FAIL ", what)
	bad += 0 if c else 1


func _initialize() -> void:
	var f := PlantField.new()
	root.add_child(f)
	await process_frame
	f.set_process(false)
	var p := Vector2(3.0, 3.0)
	for i in 30:                          # somebody walks along x past a plant 0.4 m to his side
		f.walker("a", p + Vector2(-0.6 + i * 0.03, 0.0), 0.85, 1.0)
		f._process(1.0 / 30.0)
	var side := f.lean_at(p + Vector2(0.0, 0.4))
	ok(side.y > 0.25, "a plant leans away from him (%.2f)" % side.y)
	ok(side.length() < PlantField.MAX, "and never past flat")
	ok(f.lean_at(p + Vector2(0.0, 3.0)).length() < 0.01, "one 3 m off stands still")
	var swings := 0
	var was := f.lean_at(p + Vector2(0.0, 0.4)).y
	for i in 90:
		f._process(1.0 / 30.0)
		var y := f.lean_at(p + Vector2(0.0, 0.4)).y
		if y * was < 0.0:
			swings += 1
		was = y
	ok(swings >= 2, "it swings back and forth (%d)" % swings)
	ok(f.active.is_empty(), "and is at rest after 3 s, costing nothing")
	f.walker("b", Vector2(200.0, 0.0))
	ok(f.active.is_empty(), "people far from the view don't count")
	for i in 60:                          # a crowd
		f.walker("c%d" % i, Vector2(i % 10, i / 10) * 1.5, 0.85, 1.0)
	var t := Time.get_ticks_usec()
	f._process(1.0 / 30.0)
	print("crowd of 60: %d cells, %.2f ms" % [f.active.size(), (Time.get_ticks_usec() - t) / 1000.0])
	ok(f.active.size() <= PlantField.MAX_ACTIVE, "a crowd stays inside the limit")
	f.queue_free()

	seed(5)
	var main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "new": "1", "time_run": "0", "wx": "0", "at": "66,-190", "t": "11"})
	root.add_child(main)
	for i in 20:
		await process_frame
	ok(main.plants != null and main.grass != null, "the game has both")
	ok(main.grass.mat.get_shader_parameter("hmap") != null, "the grass knows how high the land is")
	ok(main.grass.tall_at(Vector2(66, -190)) > 0.4, "long grass in the dry field")
	ok(main.grass.tall_at(Vector2(1890, 182)) > 0.4, "and in the meadow")
	for q in [Vector2.ZERO, Vector2(15, 15), Vector2(80, -20), Vector2(-20, 10)]:
		ok(main.grass.tall_at(q) < 0.02, "none on the pad or in town %s" % q)
	main.captain.global_position = Vector3(80, main.ground.height_at(80.0, -20.0), -20)
	for i in 240:
		await process_frame
		if main.plants._last.size() > 3:
			break
	print(main.plants._last.keys())
	ok(main.plants._last.size() >= 2, "captain and others push plants (%d)" % main.plants._last.size())
	ok(main.play.props.brush_hide(Vector2(66, -190), 1) > 0.3, "crouched in it he is harder to see")
	for i in 200:
		main.grass.judge(0.033, 20.0, true)
	ok(main.grass.ease_off == 0, "20 a second at rest is no reason to thin it")
	for i in 200:
		main.grass.judge(0.033, 18.0, false)
	ok(main.grass.ease_off == 1, "a slow phone drops the grass in wide views")
	print("DONE, failed: ", bad)
	quit(bad)
