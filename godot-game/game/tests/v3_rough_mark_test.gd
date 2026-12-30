extends SceneTree
## A rover scan that finds something leaves a rough mark on the map (Grigor NOTE 12-24 04:58Z).
var main
var f := 0
var fails := 0
func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1
func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "move": "tap"})
	root.add_child(main)
func _process(_d) -> bool:
	f += 1
	if f == 40:
		var w = main.play.world
		w.known.erase("wreck")
		var p: Vector2 = ValleyMap.WRECK + Vector2(-300, 120)
		main.rover.position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)
		main.rover._ping_r = V3World.MAST_R      # 323 m off: only the tall mast reaches it
		main.rover._report()
		ok(w.rough.has("wreck"), "the scan's find leaves a rough mark (%s)" % str(w.rough.keys()))
		var e: Dictionary = w.rough.get("wreck", {})
		ok(not e.is_empty() and (e["pos"] as Vector2).distance_to(ValleyMap.WRECK) < float(e["r"]) and (e["pos"] as Vector2) != ValleyMap.WRECK, "rough: round about it, not on the spot")
		var sv: Dictionary = w.save_state()
		w.rough = {}
		w.load_state(JSON.parse_string(JSON.stringify(sv)))
		ok(w.rough.has("wreck"), "kept in the save")
		w.find("wreck")
		ok(not w.rough.has("wreck"), "found it: the rough mark goes")
		print("DONE fails=%d" % fails)
		quit(1 if fails > 0 else 0)
	return false
