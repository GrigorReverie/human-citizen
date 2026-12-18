extends SceneTree
## Pip (Grigor 12-18: "nowhere on the map should restart"): fly far from the start (also x=490000 z=-490000, x=900000 z=-700000), land, step out: no loading screen, no restart, the same
## ship under you, solid ground.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/seamless_land_test.gd -- q=0 start=air alt=14 speed=0 mode=hover x=150000 z=-120000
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
func secs(s: float) -> void:
	for i in int(s * 30.0):
		await process_frame
func run() -> void:
	await secs(1.0)
	var start_id: int = main.get_instance_id()
	var far := Vector2(main.captain.global_position.x, main.captain.global_position.z).length()
	check("starts far from the start point", far > 100000.0, "%.0f m" % far)
	await secs(10.0)                  # the ground round the ship builds
	main.flight.land()
	var t := 0.0
	while main.flight.phase != "parked" and t < 90.0:
		await secs(1.0)
		t += 1.0
	check("landed", main.flight.phase == "parked", "after %.0f s, phase %s" % [t, main.flight.phase])
	await secs(2.0)
	check("same game, no restart", is_instance_valid(main) and main.get_instance_id() == start_id and main.is_inside_tree() and main.next_anchor == Vector2.INF)
	check("her ship is still the one you flew", main.ship.visible and not main.brask_parked)
	check("no loading screen", not (main.get_node_or_null("SettleCover") != null and main.settle != null and is_instance_valid(main.settle) and main.settle.visible))
	var sp: Vector3 = main.ship.global_position
	var gy: float = main.place.height_at(sp.x + 9.0, sp.z)
	main.captain.place_world(Vector3(sp.x + 9.0, gy + 0.3, sp.z))
	await secs(4.0)
	var cp: Vector3 = main.captain.global_position
	var gy2: float = main.place.height_at(cp.x, cp.z)
	check("steps out onto solid ground", absf(cp.y - gy2) < 1.2, "captain y %.2f, ground %.2f" % [cp.y, gy2])
	check("still no restart after stepping out", is_instance_valid(main) and main.next_anchor == Vector2.INF)
	print("seamless_land_test: %d ok, %d failed" % [ok, bad])
	quit(1 if bad else 0)
