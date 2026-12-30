extends SceneTree
## The Outrider's paints (Grigor 12-30: "Default should be factory"; the others "ones I can later earn or purchase").
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/rover_paint_test.gd
var main
var rv
var f := 0
var fails := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "16.5", "time_run": "0", "at": "153,-23", "rover_at": "150,-26", "rover_h": "2.6"})
	root.add_child(main)

func ring() -> bool:
	return main._rover_ring().any(func(i): return i["id"] == "r_paint")

func tap_row(i: int) -> void:
	var rr: Rect2 = main.hud.stack_rects()["rows"]
	main.hud._stack_tap(rr.position + Vector2(rr.size.x * 0.5, V3Style.pt(main.hud.STACK_ROW) * (i + 0.5)))

func _process(_d) -> bool:
	f += 1
	RenderingServer.render_loop_enabled = f < 3      # nothing here looks at the picture (needs --fixed-fps)
	if f < 40:
		return false
	rv = main.rover
	if f == 40:
		ok(rv.paint == "factory" and rv.sprite._pk[0] == 0.0, "a new game: factory paint")
		ok(ring(), "parked, him beside her: Paint in her ring")
		var gp: Vector3 = rv.position
		ok(not rv.garage().is_empty(), "parked by Kofi's garage")
		rv.position = Vector3(-70, gp.y, 58)
		main.ui_press("r_paint")
		ok(not main.hud.stack_open and main.hud._toasts.any(func(e): return String(e[0]).contains("Kofi's garage")), "out on the land: no list, told where the garage is")
		main.ui_press("r_paint:sand")
		ok(rv.paint == "factory", "and nothing goes on out there")
		rv.position = gp
		main.ui_press("r_paint")
		ok(main.hud.stack_open and main.hud.stack_rows.size() == 5, "five paints on the list")
		ok(main.hud.stack_rows.filter(func(r): return r["locked"]).size() == 3, "three of them locked")
		tap_row(2)
		ok(rv.paint == "factory" and main.hud.stack_open, "a locked paint doesn't go on, the list stays")
		tap_row(1)
		ok(rv.paint == "sand" and not main.hud.stack_open, "Sand goes on, the list closes")
	if f == 44:
		ok(rv.sprite._pk[0] > 0.0 and rv.sprite._pk[0] < 0.9, "it comes over her, no snap (%.2f)" % rv.sprite._pk[0])
	if f == 90:
		ok(rv.sprite._pk[0] == 1.0 and rv.sprite._pk[1].is_equal_approx(OutriderSprite.PAINTS["sand"]["main"]), "all sand")
		rv.unlock_paint("moss")
		ok(rv.set_paint("moss") and rv.paint == "moss", "a paint he earns can go on")
		var sv = main.play.save
		sv.on = true
		var d: Dictionary = JSON.parse_string(JSON.stringify(main.play.state()))
		ok(d["rover"]["paint"] == "moss" and d["rover"]["paints"].size() == 3, "saved: the paint and what is his")
		var was: String = FileAccess.get_file_as_string(PlaySave.PATH) if FileAccess.file_exists(PlaySave.PATH) else ""
		sv.write(d)
		var o := {"save": "1"}
		sv.pre_load(o, false)
		if was == "":
			DirAccess.remove_absolute(PlaySave.PATH)
		else:
			FileAccess.open(PlaySave.PATH, FileAccess.WRITE).store_string(was)
		sv.on = false
		rv.paints = ["factory", "sand"]
		rv.set_paint("factory")
		rv.paint_from({"paint": o.get("rover_paint", ""), "paints": str(o.get("rover_paints", "")).split(",", false)})
		ok(rv.paint == "moss" and rv.paints.size() == 3 and rv.sprite._pk[0] == 1.0, "loaded: on her at once")
		rv.paint_from({"paint": "canyon"})
		ok(rv.paint == "factory", "a locked paint in a save: factory")
		rv.get_in(true)
		ok(not ring(), "at the wheel: no Paint")
		print("RESULT fails=%d" % fails)
		quit()
	return false
