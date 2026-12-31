extends SceneTree
## A building on the city street gives way only while it covers him (Grigor 12-31: "It's just when they're obstructing the
## captain"). He is set down all over the block; each time what gives way must be just what stands between him and the camera.
## godot --headless --path . --fixed-fps 30 -s res://tests/city_past_test.gd
var main
var bad := 0
var f := 0
const SPOTS := {"mid street": [0, 0, []], "south kerb": [10, -5.5, []], "west end": [-30, 0, []], "north kerb by the arcade": [16.6, 3.6, []],
	"mouth of the alley, still on the street": [24.5, 3.2, []], "in the alley beside the arcade": [24.5, 9.0, ["city_arcade"]], "in the alley beside the Kettle": [-0.6, 9.0, ["city_house"]],
	"behind the arcade and the tall one beside it": [17.0, 17.5, ["city_slim", "city_arcade"]], "behind a low south house": [-5, -9.9, ["city_south2"]], "in front of it": [-7, -18.8, []], "across the street from it": [-5.0, 2.0, []]}


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		bad += 1


func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"go": "street", "welcome": "0", "save": "0", "time_run": "0"})
	root.add_child(main)


func _process(_d: float) -> bool:
	f += 1
	if f < 60 or not main.city._stood:
		return f > 1200
	var c: CityStreet = main.city
	var cam: Vector3 = main.rig.camera.global_transform.basis.z
	print("camera %s" % cam)
	var name := func(b): return CityStreet.PLAN.filter(func(e): return c.spot(e[1], e[2]).distance_to(Vector3(b[6], c.at.y, b[7])) < 0.1 and (c.SOLID.has(e[0]) or e[0] == "city_house"))[0][0]
	for s in SPOTS:
		c.see.tick(1.0, c.spot(0, 0) + Vector3(0, 500, 0), cam)           # everything back
		c.see.tick(1.0, c.spot(SPOTS[s][0], SPOTS[s][1]), cam)
		var gone: Array = c.see.boxes.filter(func(b): return b[8] > 0.0).map(name)
		ok(gone == SPOTS[s][2], "%s: %s" % [s, gone])
	# all over the block: what hides nothing of him is never touched, what covers him to the waist always is
	var wrong := 0
	var n := 0
	var open := 0
	for i in range(-38, 40, 2):
		for j in range(-34, 42, 2):
			var p := c.spot(i + 0.3, j + 0.4)
			if main._solid(p):
				continue
			n += 1
			c.see.tick(1.0, p + Vector3(0, 500, 0), cam)
			c.see.tick(1.0, p, cam)
			for k in c.see.boxes.size():
				if (c.see.boxes[k][8] > 0.0) != c.see.covers(k, p + Vector3(0, SeePast.WAIST, 0), cam):
					wrong += 1
			open += int(c.see.boxes.any(func(b): return b[8] > 0.0))
	ok(wrong == 0 and n > 200, "%d spots, %d with a building gone" % [n, open])
	var t := Time.get_ticks_usec()
	for i in 100:
		c.see._t = 0.0
		c.see.tick(0.01, c.spot(24.5, 9.0), cam)
	print("one look %.2f ms" % ((Time.get_ticks_usec() - t) / 100000.0))
	print("DONE %d failed" % bad)
	quit(bad)
	return true
