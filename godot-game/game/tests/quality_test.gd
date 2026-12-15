extends SceneTree
## Quality governor test (performance round B): godot --headless --path . -s res://tests/quality_test.gd
var ok := 0
var bad := 0
func check(name: String, cond: bool, note := "") -> void:
	if cond: ok += 1
	else: bad += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("  " + note if note != "" else ""))
func _initialize() -> void:
	run()
func run() -> void:
	var main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
	for i in 5: await process_frame
	var g: QualityGovernor = main.quality
	var base_scale: float = root.scaling_3d_scale
	check("governor exists and starts at level 0", g != null and g.level == 0)
	g._t = 100.0
	# a slow stretch (50 ms frames) steps down, one level per ~1.5 s, never past 4
	for i in 400: g._process(0.05)
	check("slow frames step down to the last level", g.level == 4, "level %d" % g.level)
	check("far detail reach is cut", main.place.detail_k < 1.0 and Foliage.quality_k > 1.0)
	check("3D renders smaller at the last level", root.scaling_3d_scale < base_scale - 0.01, "%.2f vs %.2f" % [root.scaling_3d_scale, base_scale])
	# fast frames (20 ms) do not step up until the lock and the calm time have passed
	for i in 100: g._process(0.02)
	check("no step up right after stepping down (lock)", g.level == 4)
	for i in 3000: g._process(0.02)
	check("calm frames step back up to level 0", g.level == 0, "level %d" % g.level)
	check("everything is restored at level 0", is_equal_approx(root.scaling_3d_scale, base_scale) and is_equal_approx(Foliage.quality_k, 1.0) and is_equal_approx(main.place.detail_k, 1.0))
	# a loading hitch (0.5 s frame) does not count
	g._process(0.5)
	check("a long hitch is ignored", g.level == 0)
	print("RESULT %d passed, %d failed" % [ok, bad])
	quit(0 if bad == 0 else 1)
