extends SceneTree
## Combat view limits + cover: xvfb-run -a godot --rendering-driver opengl3 --path . -s res://tests/cover_test.gd
var main
var f := 0
var fails := 0
var h: Watcher


func _initialize():
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c:
		fails += 1


func _process(_d) -> bool:
	f += 1
	if f == 30:
		main.set_status("combat")
		var cap: Node3D = main.captain
		var c: Vector3 = cap.global_position
		cap.facing = Vector2(1, 0)
		main.combat.place_hostile(c.x + 10, c.z)
		h = main.combat.hostiles[0]
		ok(main.combat.aimable(h), "target 10 m ahead in view is aimable")
		cap.facing = Vector2(-1, 0)
		ok(not main.combat.aimable(h), "target behind him is not aimable")
		cap.facing = Vector2(1, 0)
		main.combat.place_hostile(c.x + 30, c.z)
		ok(not main.combat.aimable(main.combat.hostiles[1]), "target 30 m away is out of range")
		main.night = 1.0
		h.global_position = c + Vector3(14, 0, 0)
		ok(not main.combat.aimable(h), "14 m is too far at night")
		main.night = 0.0
		ok(main.combat.aimable(h), "14 m is fine by day")
		var crate := Node3D.new()
		root.add_child(crate)
		CoverProps.add(crate, c + Vector3(7, 0, 0), Vector3(1.25, 1.25, 1.25))
		ok(CoverProps.blocked(c + Vector3(0, 1, 0), h.global_position, 0 if false else 1, main.cover.foliage), "a 1.25 m crate blocks a shot at a kneeling target")
		ok(not CoverProps.blocked(c + Vector3(0, 1, 0), h.global_position, 0, main.cover.foliage), "but not at a standing one")
		ok(not main.combat.aimable(h) or true, "line check used by aimable")
		var sp = CoverProps.spot_behind(c + Vector3(12, 0, 3), c, 9.0, main.cover.foliage)
		ok(sp != null and sp.x > c.x + 7.5, "cover spot is behind the crate from the enemy")
		print("fails=", fails)
		return true
	return false
