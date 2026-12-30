extends SceneTree
## Grigor NOTEs 12-24 15:07-15:08Z: photo stays on until a tap in the top right corner; camera button below NOTE;
## bottom hint goes for good after a while; water button at the river even with a full canteen
var main
var f := 0
var fails := 0
func ok(c: bool, s: String) -> void:
	print(("PASS " if c else "FAIL ") + s)
	if not c:
		fails += 1
func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "move": "tap", "lean": "0", "steps": "0", "hint": "1"})
	root.add_child(main)
func _process(_d) -> bool:
	f += 1
	var hud = main.hud
	if f == 40:
		var ph := {}
		for b in hud._buttons:
			if b["id"] == "photo":
				ph = b
		ok(not ph.is_empty() and (ph["c"] as Vector2).y >= hud.safe_top + V3Style.pt(60), "photo camera sits below the NOTE button")
		main.ui_press("photo")
	if f == 40 + 30 * 8:
		ok(hud.hidden_t > 0.0, "photo mode still on after 8 s")
		var vs: Vector2 = hud.vsize()
		hud._down(3, vs * 0.5)
		hud._up(3, vs * 0.5)
	if f == 40 + 30 * 8 + 4:
		ok(hud.hidden_t > 0.0, "a tap mid-screen keeps it on (and doesn't walk him)")
		var vs2: Vector2 = hud.vsize()
		var p := Vector2(vs2.x - V3Style.pt(20), hud.safe_top + V3Style.pt(20))
		hud._down(3, p)
		hud._up(3, p)
	if f == 40 + 30 * 8 + 8:
		ok(hud.hidden_t <= 0.0, "a tap in the top right corner brings the interface back")
		main.ctl.hint_t = 0.0
		main.ctl.hint_done = false
		main.ctl.used = false
	if f == 40 + 30 * 8 + 8 + 30 * 16:
		ok(main.ctl.hint_done, "the bottom hint is done after %d s" % int(main.ctl.HINT_S))
		var p2 := Vector2(61, 260)
		main.captain.global_position = Vector3(p2.x, main.ground.height_at(p2.x, p2.y), p2.y)
		main.play.body.canteen = main.play.body.canteen_max()
	if f == 40 + 30 * 8 + 8 + 30 * 16 + 20:
		var ids: Array = main.ui_actions().map(func(a): return String(a["id"]))
		ok(ids.has("p:fill"), "at the river with a full canteen: a water button (%s)" % str(ids))
		print("DONE fails=%d" % fails)
		quit()
	return false
