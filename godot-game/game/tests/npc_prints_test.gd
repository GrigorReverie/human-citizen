extends SceneTree
## NPCs leave footprints and effects like the captain: a crew member walking on dust leaves boot prints, the Surveyor
## (a Watcher) too, and far-off people sleep (no work, no prints).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/npc_prints_test.gd
var main
var f := 0
var fails := 0
var rook: Person
var base := 0
var prints_far := 0


func check(n: String, ok: bool) -> void:
	if not ok:
		fails += 1
	print(("ok   " if ok else "FAIL ") + n)


func _initialize():
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func _all() -> int:
	return main.fx.marks.alive_count()


func _process(_d) -> bool:
	f += 1
	if f == 30:
		rook = main.people.by_id["rook"]
		var cc: Vector3 = main.captain.global_position
		rook.place("world", Vector2(cc.x + 6, cc.z + 4))
		rook.order = "hold"
		check("feet are made for a person in the world", rook.feet != null)
		check("and they are awake near the view", rook.feet != null and rook.feet.is_physics_processing())
		base = _all()
		rook.go_to("world", Vector2(cc.x + 6, cc.z + 14), false)
	if f == 140:
		check("walking left prints (%d new)" % (_all() - base), _all() - base >= 6)
		check("his feet count steps by themselves", rook.feet.speed > 0.0 or _all() > base)
		# far away: asleep
		var cc: Vector3 = main.captain.global_position
		rook.place("world", Vector2(cc.x + 400, cc.z))
		check("far from the view the feet sleep", not rook.feet.is_physics_processing())
		prints_far = _all()
		rook.go_to("world", Vector2(cc.x + 400, cc.z + 10), false)
	if f == 220:
		check("no prints made far away (%d)" % (_all() - prints_far), _all() - prints_far == 0)
		# the Surveyor
		var w = main.nearest_watcher()
		check("a watcher exists", w != null)
		if w != null:
			check("the watcher has feet", w.feet != null)
		print("NPC PRINTS TEST: %d failed" % fails)
		quit()
	return false
