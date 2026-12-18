extends SceneTree
## Pip (Grigor 12-18: the game still loads after he can see the captain): the start cover holds until the ground round him is
## built, blocks walking meanwhile, then fades.  xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --path . -s res://tests/settle_test.gd -- settle=1
var main
var ok := 0
var bad := 0
func check(name: String, cond: bool, note := "") -> void:
	if cond: ok += 1
	else: bad += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("  " + note if note != "" else ""))
func _initialize() -> void:
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
	run()
func run() -> void:
	await process_frame
	await process_frame
	var s: SettleCover = main.settle
	check("cover is up at the start", s != null and s.active)
	check("walking is blocked under it", main.blocks_walk())
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(s) and s.active and Time.get_ticks_msec() - t0 < 60000:
		await process_frame
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	var c: Vector3 = main.captain.global_position
	check("cover lifts once the ground is built", is_instance_valid(s) and not s.active and main.place.solid_at(c.x, c.z), "%.1f s (real time, software GPU)" % secs)
	for i in 30:
		await process_frame
	check("cover gone, he can walk", not is_instance_valid(main.settle) or not main.blocks_walk())
	print("settle_test: %d ok, %d failed" % [ok, bad])
	quit(1 if bad else 0)
