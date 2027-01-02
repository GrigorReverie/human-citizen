extends SceneTree
## The driving sums on their own, without the game: the same pushes give the same way as on the drift test page (drive.js),
## a slide is caught again, mud holds the car a while and then lets go, water's push and a crash move her.
##   godot --headless --path . -s res://tests/drive_body_test.gd

## kind, ground, [x, z, heading, speed, deepest wheel] after 4, 8, 12 and 16 s (the drift page's drive.js)
const PAGE := [
	["rally", "pack", [[47.031, 0, 0, 23.636, 0], [78.475, -31.46, 2.7, 10.252, 0], [33.941, -12.162, -2.418, 16.66, 0], [13.659, -11.42, 1.02, 8.044, 0]]],
	["rally", "sand", [[45.238, 0, 0, 22.534, 0.069], [83.412, -20.856, 2.509, 8.024, 0.099], [50.142, -15.486, -1.769, 9.696, 0.091], [70.521, -3.854, 0.361, 13.211, 0.075]]],
	["rally", "mud", [[2.811, 0, 0, 0.52, 1.182], [4.028, -0.526, 0.19, 0.406, 1.179], [2.773, -0.609, 0.347, 0, 1.157], [4.046, -1.346, 0.415, 0.446, 1.109]]],
	["saloon", "grass", [[20.504, 0, 0, 10.526, 0.038], [37.647, -16.784, -2.875, 0.901, 0.081], [25.92, -5.514, -2.206, 4.749, 0.047], [29.225, 2.882, 1.144, 2.79, 0.071]]],
	["pickup", "sand", [[23.871, 0, 0, 12.151, 0.076], [38.747, -21.178, 2.277, 5.845, 0.113], [16.603, -9.555, -2.321, 6.872, 0.083], [20.914, 4.143, 0.138, 7.269, 0.104]]],
	["pickup", "mud", [[1.38, 0, 0, 0.297, 1.202], [2.18, -0.212, 0.08, 0.209, 1.203], [1.346, -0.301, 0.156, 0, 1.168], [2.24, -0.61, 0.208, 0.311, 1.112]]],
	["hauler", "pack", [[19.893, 0, 0, 9.123, 0], [32.522, -20.907, 1.972, 5.876, 0], [9.471, -20.109, -2.577, 5.32, 0], [-5.412, -21.771, 2.453, 3.95, 0]]],
	["hauler", "mud", [[2.1, 0, 0, 0.419, 1.221], [3.171, -0.39, 0.084, 0.344, 1.291], [2.099, -0.502, 0.159, 0, 1.24], [3.298, -1.025, 0.221, 0.413, 1.212]]],
	["outrider", "dune", [[19.81, 0, 0, 8.639, 0.097], [43.631, -11.281, 1.079, 3.587, 0.121], [43.492, -26.815, 1.827, 1.999, 0.136], [43.878, -40.92, 1.338, 6.578, 0.107]]],
]
var fails := 0


func ok(good: bool, what: String) -> void:
	print("PASS " if good else "FAIL ", what)
	if not good:
		fails += 1


func stick(t: float) -> Vector2:
	if t < 4.0:
		return Vector2(1, 0)
	if t < 7.0:
		return Vector2(0, -1)
	if t < 7.6:
		return Vector2(-1, -0.2)
	if t < 11.0:
		return Vector2(-0.7, 0.7)
	if t < 12.5:
		return Vector2.ZERO
	if t < 15.0:
		return Vector2(0.7, -0.7)
	return Vector2(1, 0)


func _init() -> void:
	var t0 := Time.get_ticks_usec()
	var n := 0
	for r in PAGE:
		var b := DriveBody.new(VehicleKind.drive(r[0]))
		b.place(Vector2.ZERO, 0.0)
		var th := DriveThumb.new()
		var g := GoingKind.row(r[1])
		var far := 0.0
		for i in 480:
			var t := i / 30.0
			var hand := t > 7.0 and t < 7.6
			var a := th.ask(b, stick(t), 1.0 / 30.0, hand)
			b.step(1.0 / 30.0, a[0], a[1], 1.0 if hand else 0.0, a[2], func(_x, _z): return g)
			n += 1
			if (i + 1) % 120 == 0:
				var want: Array = r[2][(i + 1) / 120 - 1]
				far = maxf(far, b.at.distance_to(Vector2(want[0], want[1])))
		ok(far < 1.0, "%s on %s goes the way of the test page (%.2f m apart at most)" % [r[0], r[1], far])
	print("one step: %.3f ms" % ((Time.get_ticks_usec() - t0) / 1000.0 / n))

	# mud: she sinks in, crawls, and gets out by herself where it ends
	var c := DriveBody.new(VehicleKind.drive("rally"))
	c.place(Vector2.ZERO, 0.0)
	var mud := func(x, _z): return GoingKind.row("mud" if x < 6.0 else "pack")
	var out := 0.0
	var deep := 0.0
	while c.at.x < 9.0 and out < 60.0:
		c.step(1.0 / 30.0, 0.6, 0.0, 0.0, 0.0, mud)
		out += 1.0 / 30.0
		for w in c.wheels:
			deep = maxf(deep, w.dig)
	ok(out > 4.0 and out < 40.0 and deep > 0.5, "mud holds her: %.0f s for six metres, %.2f deep, and then she is out" % [out, deep])

	# worn tyres hold less, a pulled wheel pulls
	var ways := []
	for care in [{}, {"grip": [0.5, 0.5, 0.5, 0.5]}, {"steer_pull": 0.08}]:
		var d := DriveBody.new(VehicleKind.drive("saloon"))
		d.care.merge(care, true)
		d.place(Vector2.ZERO, 0.0)
		for i in 180:
			d.step(1.0 / 30.0, 1.0 if i < 90 else 0.0, 0.0 if i < 90 else 1.0, 0.0, 0.0, func(_x, _z): return GoingKind.row("grass"))
		ways.append(d.at)
	ok(ways[2].y > 2.0, "a bent wheel pulls her to her right (%.1f m)" % ways[2].y)
	# what VehicleCare says of her goes straight in: sound she drives as ever, with a flat front right tyre she drags to it and is slow
	var sound := _with_care([])
	var flat := _with_care(["tyre_1"])
	ok(sound.distance_to(ways[0]) < 0.05, "a sound vehicle drives as one without care (%.2f m apart)" % sound.distance_to(ways[0]))
	ok(flat.x < sound.x * 0.8 and flat.y > 1.0, "a flat front right tyre: %.0f m instead of %.0f, %.1f m to the right" % [flat.x, sound.x, flat.y])

	# a push from outside (water, wind) moves her while her wheels carry nothing
	var f := DriveBody.new(VehicleKind.drive("outrider"))
	f.place(Vector2.ZERO, 0.0)
	f.on_ground = 0.0
	f.push = Vector2(0.0, 6200.0)
	for i in 30:
		f.step(1.0 / 30.0, 0.0, 0.0, 0.0, 0.0, func(_x, _z): return GoingKind.row("hard"))
	ok(f.at.y > 0.3 and f.at.y < 0.6, "afloat, a push carries her (%.2f m in a second)" % f.at.y)

	# into a wall: it says how hard, throws her back a little and turns her
	var w := DriveBody.new(VehicleKind.drive("rally"))
	w.place(Vector2.ZERO, 0.0)
	w.vel = Vector2(12, 0)
	var dv := w.knock(Vector2(2.1, 0.6), Vector2(-1, 0))
	ok(absf(dv - 12.0) < 0.1 and w.vel.x < 4.0 and absf(w.spin) > 0.3, "a wall at 12 m/s: hit %.1f, left with %.1f, turning %.1f" % [dv, w.vel.x, w.spin])
	ok(w.knock(Vector2(2.1, 0.6), Vector2(-1, 0)) == 0.0, "and nothing twice")

	for k in VehicleKind.KINDS:
		var d := VehicleKind.drive(k)
		for key in VehicleKind.DRIVE["saloon"]:
			if not d.has(key):
				ok(false, "%s has no %s" % [k, key])
		if d["axles"] != VehicleKind.frame(k)["axles"] or d["wr"] != VehicleKind.frame(k)["wr"]:
			print("note: ", k, " drives on ", d["axles"], " and is drawn on ", VehicleKind.frame(k)["axles"])
	print("DRIVE BODY ", "ALL PASS" if fails == 0 else "%d FAILED" % fails)
	quit(fails)


## six seconds of a saloon as VehicleCare has her, with these parts gone
func _with_care(gone: Array) -> Vector2:
	var c := VehicleCare.new(VehicleCare.kit(4))
	for id in gone:
		c.faults[id] = 0.0
	var d := DriveBody.new(VehicleKind.drive("saloon"))
	d.place(Vector2.ZERO, 0.0)
	for i in 180:
		d.care = c.drive()
		d.step(1.0 / 30.0, 1.0 if i < 90 else 0.0, 0.0 if i < 90 else 1.0, 0.0, 0.0, func(_x, _z): return GoingKind.row("grass"))
	return d.at
