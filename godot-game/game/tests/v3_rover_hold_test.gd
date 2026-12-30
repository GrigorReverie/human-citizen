extends SceneTree
## Grigor NOTE 12-24 (driving at the wreck): "I can't seem to tap and hold to get rover options for things to do with it".
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_rover_hold_test.gd [-- shot]
var main
var hud
var rv
var f := 0
var fails := 0
var mark := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = root.get_final_transform() * p
	e.pressed = down
	Input.parse_input_event(e)

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "t": "11", "time_run": "0", "at": "-12,38", "move": "tap", "ship": "brask"})
	root.add_child(main)

func _process(_d):
	f += 1
	if main.get("hud") == null or main.get("play") == null:
		return false
	hud = main.hud
	rv = main.rover
	match f:
		40:
			rv.position.z += 6.0
			rv.get_in(true)
		90:
			ok(rv.aboard and rv.driving, "at the wheel")
			mark["p"] = main.rig.camera.unproject_position(rv.global_position + Vector3(0, 1, 0))
			touch(4, mark["p"], true)
		150:
			ok(hud.ring_open, "hold the rover while driving: her ring opens")
			var ids: Array = main.ring_items("rover").map(func(it): return String(it["id"]))
			var shown: Array = main.ui_actions().map(func(a): return String(a["id"]))
			ok(ids.size() >= 2, "... with things to do (%s)" % str(ids))
			ok(ids.all(func(x): return not shown.has(x)), "... none that already has a button (%s)" % str(shown))
			if OS.get_cmdline_user_args().has("shot"):
				root.get_texture().get_image().save_png("/tmp/rover_hold.png")
			touch(4, mark["p"], false)
		170:
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
