extends SceneTree
## The ship's ramp (Grigor 12-31 NOTE: "The ramp at the back of the brask isn't visible. I also want to be able to lower or
## raise it"): RAMP UP / RAMP DOWN at the ramp, outside and in the hold, both ships; never with somebody on it; and, with a
## display, every part laid on the Brask's picture is really to be seen (her ramp and near stern pod lay under the ground).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s tests/v3_ship_ramp_test.gd
var main
var f := 0
var fails := 0
var down: Image

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize() -> void:
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "folk": "0", "fleet": "1", "welcome": "0", "t": "11", "at": "-34,4", "zoom": "50", "rover_at": "41,18"})
	root.add_child(main)

func put(x: float, z: float) -> void:
	main.captain.position = Vector3(x, main.ground.height_at(x, z), z)
	main._auto.clear()

func label() -> String:
	for a in main.ui_actions():
		if a["id"] == "ship_ramp":
			return a["label"]
	return ""

func _process(_d: float) -> bool:
	f += 1
	match f:
		60:
			var bad := []
			for id in main.pieces.lib["pieces"]:
				var d: Dictionary = main.pieces.lib["pieces"][id]
				if d["kind"] == "layer" and String(d["atlas"]).ends_with("_landed") and not (d.get("lay", "") in ["hull", "ground"] and main.pieces.has(d.get("lay_on", ""))):
					bad.append(id)
			ok(bad.is_empty(), "every part laid on a ship says what it sorts with %s" % str(bad))
			ok(label() == "Ramp up", "RAMP UP by the Brask's ramp")
		130:
			if DisplayServer.get_name() != "headless":
				down = root.get_texture().get_image()
			main.ui_press("ship_ramp")
			ok(label() == "Ramp moving", "it moves")
		250:
			ok(not main.ramp_open and label() == "Ramp down" and main._pose.contains("ramp8"), "up; RAMP DOWN now")
			if down != null:
				var up := root.get_texture().get_image()
				var n := 0
				for k in [0.15, 0.35, 0.55]:
					var p: Vector3 = main._ship_at + (main.sk.foot as Vector3).lerp(main.sk.ramp_top, k)
					p.y = main._ship_at.y + 2.2 * k
					var cam: Camera3D = main.rig.camera
					var q := Vector2i(cam.unproject_position(p) / cam.get_viewport().get_visible_rect().size * Vector2(down.get_size()))
					print("at ", q, " of ", down.get_size(), " ", down.get_pixelv(q), " / ", up.get_pixelv(q))
					var a := down.get_pixelv(q)
					var b := up.get_pixelv(q)
					n += 1 if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.12 else 0
				ok(n >= 2, "the lowered ramp is to be seen from its foot to under her stern (%d of 3 points)" % n)
			main.ui_press("ship_ramp")
		370:
			ok(main.ramp_open, "down again")
			put(-26, 0)
		375:
			ok(main.in_ship(main.captain.position) == "ramp", "he stands on it")
			main.ui_press("ship_ramp")
			ok(main.ramp_open and main._ramp_move <= 0.0, "it stays down under him")
			put(-19, 0)
		385:
			ok(main.in_ship(main.captain.position) == "hold" and label() == "Ramp up", "RAMP UP from inside the hold")
			main.ui_press("ship_ramp")
		500:
			ok(label() == "Ramp down", "shut in, RAMP DOWN lets him out")
			main.ui_press("ship_ramp")
			put(10, 28)
		505:
			ok(label() == "", "no ramp button away from it")
		620:
			var m: Vector2 = ShipFleet.beside(ShipKind.mule())
			put(m.x - 13.0, m.y)
		640:
			ok(main.sk.id == "mule" and label() == "Ramp up", "and by the Mule's ramp")
			main.ui_press("ship_ramp")
		740:
			ok(not main.ramp_open and label() == "Ramp down", "hers goes up too")
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
