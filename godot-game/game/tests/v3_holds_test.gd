extends SceneTree
## ITEMS / MODE hold buttons and the main button's hold (Grigor 12-23 16:11Z "Proceed with all"): tap = the quick
## thing, hold or flick = up to five choices round the button, only what he carries, with counts.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_holds_test.gd [-- shot]
var main
var hud
var f := 0
var fails := 0
var h
var mark := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p

func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = win(p)
	e.pressed = down
	Input.parse_input_event(e)

func drag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = win(p)
	Input.parse_input_event(e)

func snap(n: String) -> void:
	if OS.get_cmdline_user_args().has("shot"):
		root.get_texture().get_image().save_png("/tmp/holds_%s.png" % n)

func btn(id: String) -> Vector2:
	for b in h.btns:
		if b["id"] == id:
			return b["c"]
	return Vector2(-999, -999)

func fan_ids() -> Array:
	return h.fan.map(func(e): return String(e[0]))

func spot(id: String) -> Vector2:
	for e in h.fan:
		if e[0] == id:
			return h._spot(e)
	return Vector2(-999, -999)

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	# by Halden's fuel pump: a fix to do there (its ring: the tool job, a crew hand-off, look)
	main.set_meta("opts", {"save": "0", "t": "10", "time_run": "0", "at": "58,-6", "move": "tap"})
	root.add_child(main)

func _process(_d):
	f += 1
	if main.get("hud") == null or main.hud.get("holds") == null or main.get("play") == null:
		return false
	hud = main.hud
	h = hud.holds
	match f:
		40:
			ok(h.btns.size() == 3, "SCAN, ITEMS and MODE on the right edge")
			ok(btn("items").y < btn("mode").y and btn("mode").y < hud.vsize().y * 0.7, "ITEMS over MODE, within the right thumb's reach")
			mark["torch"] = main.torch_off
			touch(1, btn("items"), true)          # hold ITEMS
		56:
			ok(h.fan_id == "items", "hold ITEMS: the choices fan out")
			ok(fan_ids().has("torch"), "... the torch is always there (%s)" % str(fan_ids()))
			ok(fan_ids().has("drink") == (h._pack_counts().has("water") or h._pack_counts().has("canteen")), "... drink only when he carries water")
			snap("items")
			drag(1, spot("torch"))
		58:
			ok(h.pick == "torch", "slide onto TORCH")
			touch(1, spot("torch"), false)
		60:
			ok(main.torch_off != mark["torch"], "let go: the torch switches")
			touch(2, btn("items"), true)
			touch(2, btn("items"), false)
		62:
			ok(hud.device.is_open() and hud.device.tab == "kit" and hud.device.kit_focus == "me", "tap ITEMS: his own inventory opens")
			hud.device.close()
		63:
			touch(3, btn("mode"), true)
			touch(3, btn("mode"), false)
		65:
			ok(String(main.play.combat.status) == "sneak", "tap MODE: sneak")
			ok(h._btn("mode")["label"] == "SNEAK", "... the button says so")
			touch(3, btn("mode"), true)
			touch(3, btn("mode"), false)
		66:
			ok(String(main.play.combat.status) == "relaxed", "tap again: relaxed")
			# a flick on MODE: straight up-ish (235 deg) = COMBAT, no waiting for the fan
			touch(4, btn("mode"), true)
			drag(4, btn("mode") + Vector2.from_angle(deg_to_rad(235)) * V3Style.pt(34))
		68:
			ok(h.fan_id == "mode" and h.pick == "combat", "a flick on MODE finds COMBAT (%s)" % h.pick)
			touch(4, btn("mode") + Vector2.from_angle(deg_to_rad(235)) * V3Style.pt(34), false)
		70:
			ok(String(main.play.combat.status) == "combat", "let go: combat")
			main.play.press("status:relaxed")
			main.rover.position = main.captain.position + Vector3(3, 0, 2)
		80:
			# hold the main button (DRIVE by the rover): the rest he can do here
			var mb := {}
			for b in hud._buttons:
				if b["kind"] == "main":
					mb = b
			mark["main"] = mb
			if not mb.is_empty():
				touch(5, mb["c"], true)
		100:
			var acts: Array = h._acts_here()
			print("  here: %s" % str(acts.map(func(a): return a["id"])))
			ok(mark["main"].is_empty() or h.fan_id == "act", "hold the main button: the rest fans out round it")
			ok(not mark["main"].is_empty() and String(mark["main"]["id"]) in ["r_drive", "r_ramp"], "the main button is the rover's (%s)" % mark["main"].get("label", ""))
			ok(fan_ids().has("r_drive") or String(mark["main"]["id"]) == "r_drive", "DRIVE is there, on the button or in its fan")
			var shown: Array = hud._buttons.map(func(b): return String(b["id"]))
			ok(fan_ids().size() >= 2 and not fan_ids().any(func(q): return shown.has(q)), "... the other things here, none that already has a button (%s)" % str(fan_ids()))
			snap("act")
			if not mark["main"].is_empty():
				touch(5, mark["main"]["c"], false)
		104:
			ok(h.fan_id == "", "let go on the button itself: nothing picked, the fan closes")
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
