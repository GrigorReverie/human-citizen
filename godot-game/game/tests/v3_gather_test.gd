extends SceneTree
## Water at the creek + forage, as buttons on the spot; a flask carries more (Grigor 12-24 05:27Z).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_gather_test.gd
var main
var f := 0
var fails := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "move": "tap", "at": "-60,40"})
	root.add_child(main)

func acts() -> Dictionary:
	var out := {}
	for a in main.ui_actions():
		out[String(a["id"])] = String(a["label"])
	return out

func _process(_d) -> bool:
	f += 1
	if f == 40:
		# find a creek spot the ground calls water
		var at := Vector2.INF
		for x in range(-400, 1200, 20):
			var z: float = ValleyMap.creek_z(float(x))
			var k: Color = main.ground.kinds_at(float(x), z)
			if k.g > 0.06:
				at = Vector2(x, z)
				break
		ok(at != Vector2.INF, "found the creek (%s)" % str(at))
		main.captain.position = Vector3(at.x, main.ground.height_at(at.x, at.y), at.y)
		main.play.body.canteen = 0
	if f == 50:
		var a := acts()
		ok(a.get("p:fill", "") == "Fill water 0/3", "at the creek: a FILL WATER button (%s)" % str(a))
		main.play.kit.pack.add("flask", 1)
		ok(acts().get("p:fill", "") == "Fill water 0/5", "a flask: two more drinks (%s)" % acts().get("p:fill", ""))
		main.ui_press("p:fill")
		ok(main.play.body.canteen == 5, "filled: canteen and flask (%d)" % main.play.body.canteen)
		ok(acts().get("p:fill", "") == "Drink here", "full: the button lets him drink from the creek (Grigor NOTE 12-24 15:08Z)")
	if f == 60:
		print("DONE fails=%d" % fails)
		quit(1 if fails > 0 else 0)
	return false
