extends SceneTree
## Pixel valley animals: grazer herds graze and wander near home, bolt when the captain walks close (the whole
## herd), settle again; crows circle high over the wreck.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/critters_test.gd
var main
var f := 0
var fails := 0
var home := []

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "15", "time_run": "0", "at": "-6,30"})
	root.add_child(main)

func _herd(i: int) -> Array:
	var out := []
	for a in main.critters.animals:
		if a["herd"] == i:
			out.append(a)
	return out

func _process(_d) -> bool:
	f += 1
	var cr = main.critters
	if f == 5:
		ok(cr.animals.size() == 10, "10 grazers in 2 herds (%d)" % cr.animals.size())
		ok(cr.birds.size() == 6, "6 crows")
		for a in cr.animals:
			home.append(a["pos"])
	if f == 300:
		var far := 0.0
		var on_ground := true
		for i in cr.animals.size():
			var a = cr.animals[i]
			far = maxf(far, Vector2(a["pos"].x, a["pos"].z).distance_to(cr.herds[a["herd"]]["centre"]))
			if absf(a["pos"].y - main.ground.height_at(a["pos"].x, a["pos"].z)) > 0.05:
				on_ground = false
		ok(far < 24.0, "herds stay together while calm (furthest %.1f m from the centre)" % far)
		ok(on_ground, "hooves on the land")
		var states := {}
		for a in cr.animals:
			states[a["state"]] = true
		print("states ", states.keys())
		ok(not states.has("flee"), "nobody bolts with no one near")
		# walk the captain into the pad herd
		var h0 = _herd(0)
		var c: Vector3 = h0[0]["pos"]
		main.captain.global_position = Vector3(c.x + 6.0, main.ground.height_at(c.x + 6.0, c.z), c.z)
	if f == 310:
		var n := 0
		for a in _herd(0):
			if a["state"] == "flee":
				n += 1
		ok(n == _herd(0).size(), "the whole herd bolts (%d of %d)" % [n, _herd(0).size()])
		var other := 0
		for a in _herd(1):
			if a["state"] == "flee":
				other += 1
		ok(other == 0, "the far herd keeps grazing")
	if f == 420:
		var d := 99.0
		for a in _herd(0):
			d = minf(d, Vector2(a["pos"].x, a["pos"].z).distance_to(Vector2(main.captain.global_position.x, main.captain.global_position.z)))
		ok(d > 20.0, "they ran off (nearest %.1f m)" % d)
	if f == 760:
		var n2 := 0
		for a in _herd(0):
			if a["state"] != "flee":
				n2 += 1
		ok(n2 == _herd(0).size(), "they settle again")
		var b = cr.birds[0]
		var w: Vector2 = b["centre"]
		ok(b["h"] > 30.0, "crows fly high over the wreck")
		print("RESULT fails=%d" % fails)
		quit(fails)
	return false
