extends SceneTree
## Command's chip row: no chip under DONE or another chip, all on screen, PLAN included (Grigor NOTE 12-25 07:19Z)
var main
var f := 0
var fails := 0
func ok(c: bool, s: String) -> void:
	print(("PASS " if c else "FAIL ") + s)
	if not c:
		fails += 1
func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "move": "tap", "lean": "0", "plan": "1"})
	root.add_child(main)
func _check(tag: String) -> void:
	var sq = main.hud.squad
	var vs: Vector2 = main.hud.vsize()
	var rs: Array = sq.chips.map(func(c): return c[2])
	var bad := 0
	for i in rs.size():
		var a: Rect2 = rs[i]
		if not Rect2(Vector2.ZERO, vs).encloses(a):
			bad += 1
		for j in range(i + 1, rs.size()):
			if a.intersects(rs[j]):
				bad += 1
				print("  %s overlaps %s" % [sq.chips[i][0], sq.chips[j][0]])
	print("  ", sq.chips.map(func(c): return [c[0], (c[2] as Rect2).position.round(), (c[2] as Rect2).size.round()]))
	ok(bad == 0, "%s: %d chips, none overlap or leave the screen (%s)" % [tag, rs.size(), str(sq.chips.map(func(c): return c[0]))])
func _process(_d) -> bool:
	f += 1
	var sq = main.hud.squad
	if f == 40:
		main.play.press("crew_all:follow")
		sq.set_cmd(true)
	if f == 50:
		ok(sq.chips.any(func(c): return c[0] == "plan"), "PLAN chip is there")
		_check("all picked")
		main.play.crew.sel.clear()
		main.play.crew.sel["Rook"] = true
	if f == 60:
		_check("one picked")
		print("DONE fails=%d" % fails)
		quit()
	return false
