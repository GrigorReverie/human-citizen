extends SceneTree
## Ship interior readability (Grigor 2026-12-14): deck pictures carry depth maps (so walls hide the captain and his
## ghost shows), floor lines at wall bases + doorway bars, every walkable doorway has an animated door that opens as
## he comes near and closes behind him. Run from the game folder:
##   godot --headless --fixed-fps 30 -s res://tests/interior_read_test.gd
var main
var f := 0
var fails := 0
var door
func ok(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
		fails += 1
func _initialize():
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	f += 1
	var it: Interior = main.interior
	if f == 3:
		for id in ["main", "up"]:
			ok(it._mats[id][0].get_shader_parameter("has_h") == true, "%s deck picture has its depth map" % id)
		ok(it.door_fx.size() == it.doorways.size() and it.door_fx.size() > 40, "every doorway has a door (%d of %d)" % [it.door_fx.size(), it.doorways.size()])
		# every walking doorway is a way through: both sides standable and a path between them; shut hatches are not
		var bad := []
		for d in it.doorways:
			var across := Vector2(1, 0) if d["axis"] == "x" else Vector2(0, 1)
			var a0 := _stand(it, d["c"], -across)
			var b0 := _stand(it, d["c"], across)
			var through := false
			if a0 != Vector2.INF and b0 != Vector2.INF:
				var pp: PackedVector2Array = it.path(a0, b0)
				through = pp.size() > 0 and pp[-1].distance_to(b0) < 0.5 and _plen(pp) < 4.0
			if through == d["lock"]:
				bad.append(d["id"])
		ok(bad.is_empty(), "open doorways pass, shut hatches do not (wrong: %s)" % [bad])
		# every room you can see on the main and upper deck can be walked into from the hold
		var cut_off := []
		var start: Vector2 = Interior.spot("hold_mid")
		for r in it.rooms:
			if r["name"] in ["trunk", "main trunk"]:
				continue          # ladder trunks: the far landing is across the open well (climbing comes later)
			var rc: Rect2 = r["rect"]
			var goal := Vector2.INF
			var best := 1e9
			for k in 900:          # the walkable spot nearest the room's middle, on a 20 cm scan
				var q := rc.position + Vector2((k % 30 + 0.5) / 30.0, (k / 30 + 0.5) / 30.0) * rc.size
				if it.walkable(q) and q.distance_to(rc.get_center()) < best:
					best = q.distance_to(rc.get_center())
					goal = q
			if goal == Vector2.INF:
				cut_off.append(r["name"] + "(no floor)")
				continue
			var pp: PackedVector2Array = it.path(start, goal)
			if pp.is_empty() or pp[-1].distance_to(goal) > 0.6:
				cut_off.append(r["name"])
		ok(cut_off.is_empty(), "every room can be walked into from the hold (cut off: %s)" % [cut_off])
		ok(it.lines.size() == 2 and it.lines_through.size() > 10, "floor lines built (%d rooms with outlines)" % it.lines_through.size())
		main.captain.place_ship(Interior.spot("corr_mid"))
		door = it.door_fx[0]
		for d in it.door_fx:
			if d["centre"].distance_to(main.captain.lp) < door["centre"].distance_to(main.captain.lp):
				door = d
	if f == 60:
		ok(door["state"] in ["opening", "open"], "the nearest door opens as he stands by it")
		ok(main.interior.lines_through.has("corridor") and main.interior.lines_through["corridor"].visible, "his own room's outline shows through walls")
		main.captain.place_ship(Interior.spot("chair_side"))
	if f == 160:
		ok(door["state"] in ["closing", "shut"], "it closes behind him")
		print("RESULT %s (%d fails)" % ["PASS" if fails == 0 else "FAIL", fails])
		quit(1 if fails else 0)
	return false


## a standable point 0.4 .. 1.4 m from the doorway on one side (a little to either side of its middle is fine)
func _stand(it, c: Vector2, dir: Vector2) -> Vector2:
	for k in range(4, 15):
		for side in [0.0, 0.2, -0.2, 0.4, -0.4]:
			var q: Vector2 = c + dir * (k * 0.1) + dir.orthogonal() * side
			if it.walkable(q):
				return q
	return Vector2.INF


func _plen(pts: PackedVector2Array) -> float:
	var n := 0.0
	for i in range(1, pts.size()):
		n += pts[i].distance_to(pts[i - 1])
	return n
