extends SceneTree
## Crowded marks (Grigor 12-29, Mule round): marks in reach that crowd together fold into one mark with a count; a tap
## opens the shared list in the middle of the screen, which scrolls when it holds more than fits
var main
var f := 0
var fails := 0
var shots := OS.get_environment("STACK_SHOTS")
func ok(c: bool, s: String) -> void:
	print(("PASS " if c else "FAIL ") + s)
	if not c:
		fails += 1
func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "move": "tap", "lean": "0", "steps": "0", "hint": "0", "dpr": "2" if OS.get_environment("STACK_SHOTS") != "" else "1"})
	root.add_child(main)
func _fake(cp: Vector3) -> Array:
	var out := []
	var names := [["Power", "worn", "worn, 58%"], ["Batteries", "fine", "fine, 91%"], ["Cooler", "bad", "bad, 12%"]]
	for i in 3:
		out.append({"key": "t_sys%d" % i, "pos": cp + Vector3(2.0 + i * 0.25, 1.2, 0.2 * i), "r": 6.0, "icon": "fuel",
			"label": names[i][0], "tone": names[i][1], "value": names[i][2], "items": [["Look", "look", true]]})
	out.append({"key": "t_far", "pos": cp + Vector3(-4.0, 1.2, -3.0), "r": 8.0, "icon": "scan", "items": [["Look", "look", true]]})
	return out
func snap(n: String) -> void:
	if shots != "":
		root.get_texture().get_image().save_png(shots + "/" + n + ".png")
func _process(_d) -> bool:
	f += 1
	var hud = main.hud
	if f < 40:
		return false
	var cp: Vector3 = main.captain.global_position
	main._marks = _fake(cp)
	main._marks_t = 1e9
	if f == 50:
		snap("stack-mark")
		var st := []
		for m in hud._marks_drawn:
			if String(m[0]).begins_with("stack:"):
				st.append(m)
		ok(st.size() == 1, "three marks close together fold into one stack mark (%d)" % st.size())
		ok(hud._stack_groups.get("stack:0", []).size() == 3, "it holds all three")
		var keys: Array = hud._marks_drawn.map(func(m): return String(m[0]))
		ok(keys.has("t_far") and not keys.has("t_sys0"), "the one apart keeps its own mark, the folded ones draw none")
		if not st.is_empty():
			hud._down(4, st[0][1])
			hud._up(4, st[0][1])
	if f == 54:
		snap("stack-3")
		ok(hud.stack_open and hud.stack_rows.size() == 3, "a tap on it opens the list with three rows")
		var rc: Dictionary = hud.stack_rects()
		var vs: Vector2 = hud.vsize()
		ok(absf((rc["sheet"] as Rect2).get_center().x - vs.x * 0.5) < 2.0, "the list sits in the middle")
		ok(hud.stack_rows[2]["tone"] == "bad" and hud.stack_rows[0]["value"] == "worn, 58%", "rows carry tone and state")
		ok(V3Style.pt(hud.STACK_ROW) - V3Style.pt(8) >= V3Style.pt(44), "every row is a 44 pt tap target")
		var fp: Array = hud.footprints().map(func(x): return String(x[0]))
		ok(fp.has("stack"), "the list is in the HUD footprints")
		var r1: Rect2 = rc["rows"]
		var p := Vector2(r1.get_center().x, r1.position.y + V3Style.pt(hud.STACK_ROW) * 1.5)
		hud._down(4, p)
		hud._up(4, p)
	if f == 58:
		ok(not hud.stack_open and hud.ring_open and hud.ring_target == "m:t_sys1", "a row opens that thing's ring (%s)" % hud.ring_target)
		hud.close_ring()
		var many := []
		for i in 14:
			many.append({"key": "t_sys%d" % (i % 3), "label": "System number %d with a long name" % i, "icon": "fuel", "tone": ["fine", "worn", "bad"][i % 3], "value": "state %d%%" % (i * 7)})
		hud.open_stack("Systems", many)
	if f == 62:
		snap("stack-14")
		ok(hud._stack_max_scroll() > 0.0, "fourteen rows don't fit: it scrolls (%.0f px)" % hud._stack_max_scroll())
		var rr: Rect2 = hud.stack_rects()["rows"]
		var a := rr.get_center() + Vector2(0, V3Style.pt(60))
		hud._down(5, a)
		for k in 6:
			hud._move(5, a - Vector2(0, V3Style.pt(20) * (k + 1)))
		hud._up(5, a - Vector2(0, V3Style.pt(120)))
		ok(hud.stack_open and hud.stack_scroll > V3Style.pt(80), "a drag scrolls it and doesn't close it (%.0f)" % hud.stack_scroll)
	if f == 64:
		snap("stack-14-scrolled")
		hud._down(5, Vector2(4, 4) + Vector2(0, hud.vsize().y - 10))
		hud._up(5, Vector2(4, 4) + Vector2(0, hud.vsize().y - 10))
		ok(not hud.stack_open, "a tap outside closes it")
		print("DONE fails=%d" % fails)
		quit()
	return false
