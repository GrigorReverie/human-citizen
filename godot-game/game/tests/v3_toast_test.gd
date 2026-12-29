extends SceneTree
## Grigor NOTE 12-24 04:18Z: messages vanished before he could read them; tap to dismiss.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_toast_test.gd
var main
var hud
var f := 0
var fails := 0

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
	main.set_meta("opts", {"save": "0", "t": "11", "time_run": "0", "at": "-12,38", "move": "tap"})
	root.add_child(main)

func _process(_d):
	f += 1
	if main.get("hud") == null or main.get("play") == null:
		return false
	hud = main.hud
	match f:
		40:
			hud._toasts.clear()
			hud.toast("The air in here moves: there is a way on past the fallen slab, low and to the left.", 2.0)
			hud.toast("Kaia: Draught from the left.", 2.0)
		45:
			var texts: Array = hud._toasts.map(func(e): return String(e[0]))
			ok(texts.size() == 2 and texts[0].begins_with("The air"), "a newer message doesn't wipe the one he's reading: both up (%s)" % str(texts))
		40 + 30 * 7:
			var texts: Array = hud._toasts.map(func(e): return String(e[0]))
			ok(texts.size() == 1 and texts[0].begins_with("The air"), "a long message stays long enough to read (7 s: still up; the short one has gone)")
			touch(3, (hud._toasts[0][2] as Rect2).get_center(), true)
			touch(3, (hud._toasts[0][2] as Rect2).get_center(), false)
		40 + 30 * 7 + 10:
			ok(hud._toasts.is_empty(), "a tap on it lets it go")
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
