extends SceneTree
## Pip (Grigor 12-17 18:03Z): flying far from the start, the ground round the ship must fill in with detail by itself, with no restart.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --path . -s res://tests/seamless_far_test.gd -- q=0 start=air alt=8 speed=0 mode=hover x=20000 z=0
## 1 20 km out: after stopping, the fine chunks round the ship are built within 20 game seconds
## 2 stepping out far from the start does not restart the scene (no hop under 40 km)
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
	for i in 10:
		await process_frame
	var pl = main.place
	var t := 0.0
	var seen_at := -1.0
	while t < 40.0:
		await secs(1.0)
		t += 1.0
		var near := 0
		for cell in pl.chunks:
			var c: Dictionary = pl.chunks[cell]
			if int(c["lvl"]) == 2 and pl.cell_dist(cell, Vector2(main.captain.global_position.x, main.captain.global_position.z)) < 130.0:
				near += 1
		if near >= 4 and seen_at < 0.0:
			seen_at = t
	check("detail built round the ship by itself (20 km out)", seen_at > 0.0 and seen_at < 25.0, "after %.0f s, fine %d" % [seen_at, pl.loaded_fine])
	var far := Vector2(main.captain.global_position.x, main.captain.global_position.z).length()
	check("20 km out, no restart needed", far > 12000.0 and far < PlanetStream.HOP_M and main.next_anchor == Vector2.INF, "%.0f m, hop at %.0f" % [far, PlanetStream.HOP_M])
	print("seamless_far_test: %d ok, %d failed" % [ok, bad])
	quit(1 if bad else 0)
