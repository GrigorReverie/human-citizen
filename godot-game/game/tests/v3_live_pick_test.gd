extends SceneTree
## One mate's orders in the live view (Grigor 12-24 05:33Z): tap them, then tap the land / tap him / hold a spot.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_live_pick_test.gd [-- shot]
var main
var hud
var f := 0
var t0 := 39
var stage := "start"
var fails := 0
var goal := Vector3.ZERO
var cap0 := Vector3.ZERO

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "steps": "1", "move": "tap", "at": "-60,40"})
	root.add_child(main)

func _go(s: String) -> void:
	stage = s
	t0 = f

func cr():
	return main.play.crew

func scr(p: Vector3) -> Vector2:
	return main.rig.camera.unproject_position(p)

func rook_px() -> Vector2:
	return scr(cr().node_of("Rook").global_position + Vector3(0, 0.9, 0))

func _process(_d) -> bool:
	f += 1
	if f < 40:
		return false
	if hud == null:
		hud = main.hud
	var el := f - t0
	match stage:
		"start":
			main.play.press("crew_all:follow")
			_go("pick")
		"pick":
			if el == 90:
				main.ui_tap(rook_px())
				ok(hud.squad.live_pick == "Rook", "tap Rook: he's picked (%s)" % hud.squad.live_pick)
				if OS.get_cmdline_user_args().has("shot"):
					await process_frame
					root.get_texture().get_image().save_png("/tmp/live_pick.png")
				cap0 = main.captain.global_position
				goal = cap0 + Vector3(9, 0, -6)
				main.ui_tap(scr(goal))
				ok(hud.squad.live_pick == "" and cr().orders.get("Rook", "") != "follow", "tap the land: Rook sent, pick let go (%s)" % cr().orders.get("Rook", ""))
				var others := 0
				for n in cr().orders:
					if n != "Rook" and cr().orders[n] == "follow":
						others += 1
				ok(others >= 3, "only Rook goes, the rest still follow (%d)" % others)
				_go("walk")
		"walk":
			if el == 30 * 7:
				var rp: Vector3 = cr().node_of("Rook").global_position
				ok(Vector2(rp.x - goal.x, rp.z - goal.z).length() < 3.0, "Rook got there (%.1f m)" % Vector2(rp.x - goal.x, rp.z - goal.z).length())
				ok(main.captain.global_position.distance_to(cap0) < 1.0, "he stayed put")
				main.ui_tap(rook_px())
				main.ui_tap(scr(main.captain.global_position + Vector3(0, 0.9, 0)))
				ok(cr().orders.get("Rook", "") == "come", "tap Rook, then tap him: Rook comes")
				main.ui_tap(rook_px())
				var items: Array = main._spot_items("spot:%.2f:%.2f" % [cap0.x + 5, cap0.z])
				var ids: Array = items.map(func(it): return String(it["id"]))
				ok(ids[0].begins_with("spot:sq_hold") and ids.any(func(i): return i.begins_with("p:")), "hold a spot: Move here ... and his own skills (%s)" % str(ids))
				main.ui_tap(rook_px())
				ok(hud.squad.live_pick == "", "tap Rook again: a word with him, let go")
				main.ui_tap(rook_px())
				_go("lapse")
		"lapse":
			if el == 30 * 20:
				ok(hud.squad.live_pick == "", "the pick lets go by itself")
				_go("end")
		"end":
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
