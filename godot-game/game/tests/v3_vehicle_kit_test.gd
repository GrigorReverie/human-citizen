extends SceneTree
## The vehicle kit (Grigor 2027-01-02: "modular in a way that can be used for generating a lot more vehicles"): every recipe is whole and
## two with one number are alike; and by hand in Halden: she gets going, knocks leave dents, she stands in the way when he gets out.
##   godot --headless --fixed-fps 30 --path . -s res://tests/v3_vehicle_kit_test.gd -- save=0
var fails := 0
var n := 0
var d: DriveVehicle
var car: Truck
var before := 0
var hit := 0.0
var t := 0.0
var top := 0.0


func ok(good: bool, what: String) -> void:
	print("PASS " if good else "FAIL ", what)
	fails += 0 if good else 1


func _initialize() -> void:
	recipes()
	change_scene_to_file("res://pixel/pixel_valley.tscn")


func recipes() -> void:
	var has := {}                          # part -> sheet, as drawn
	var lo_hi := true
	for s in VehicleKit.all_sheets():
		var a: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(VehicleKit.DIR + s + ".json"))["parts"]
		var b: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(VehicleKit.DIR + s + "_hd.json"))["parts"]
		lo_hi = lo_hi and a.size() == b.size() and a.keys().all(func(q): return b.has(q))
		for p in a:
			has[p] = s
	ok(has.size() >= 40 and lo_hi, "%d parts, all of them drawn near and far" % has.size())
	var bad := []
	var many := {}
	for kind in VehicleKind.KINDS:
		for seed in 200:
			var r := VehicleKit.another(kind, seed)
			for p in r["parts"] + [r["wheel"]]:
				if has.get(p, "") != VehicleKit.sheet(p):
					bad.append("%s %d %s" % [kind, seed, p])
			if not r["wheel"] in VehicleKit.WHEELS[r["frame"]]:
				bad.append("%s %d wheel %s" % [kind, seed, r["wheel"]])
			if str(r) != str(VehicleKit.another(kind, seed)):
				bad.append("%s %d is another every time" % [kind, seed])
			many[str([r["parts"], r["wheel"], r["paint"]])] = true
	ok(bad.is_empty(), "2200 vehicles out of the kit are whole, and the same again from the same number %s" % str(bad.slice(0, 3)))
	ok(many.size() > 1000, "%d of them look different, rust and dust left aside" % many.size())
	var same := []
	for kind in VehicleKind.KINDS:
		var k := VehicleKind.drive(kind)
		same.append([kind, k["mass"], k["power"]])
		if (k["axles"] as Array) != (VehicleKind.frame(kind)["axles"] as Array):
			bad.append(kind)
	ok(bad.is_empty(), "what she drives on is what is drawn: axles %s" % str(bad))


func _process(dt: float) -> bool:
	n += 1
	if n < 40:
		return false
	var m = current_scene
	if n == 40:
		before = m.scatter.solids.size()
		car = Truck.new()
		car.setup(m, "rally", Vector2(300, -40), 0.0, 3)
		m.add_child(car)
		m.scatter.solids.append_array(Truck.solids(Vector2(300, -40), 0.0, "rally"))
		m.captain.position = Vector3(296, 0, -40)
	elif n == 70:
		d = DriveVehicle.new()
		m.add_child(d)
		d.start(m, car)
		ok(m.scatter.solids.size() == before, "she is not in her own way")
		ok(car.care != null and car.care.wheels == 4 and car.care.sound(), "she has what can wear and break")
		d.crashed.connect(func(dv, _at): hit = maxf(hit, dv))
	elif n > 70 and n < 310:
		t += dt
		d.step(dt, Vector2(0.95, 0.1 * sin(t)))
		m.captain.position = d.position
		top = maxf(top, d.speed)
	elif n == 310:
		ok(top > 9.0, "she gets going: %.0f km/h" % (top * 3.6))
		# a wall square across her way, hit at 40 km/h
		d.body.place(Vector2(300, -40), 0.0)
		d.heading = 0.0
		car.sprite.dents.clear()
		d.body.vel = Vector2(cos(d.heading), -sin(d.heading)) * 11.0
		for w in d.body.wheels:
			w.om = 11.0 / 0.33
		var p := d.body.spot(4.5, 0.0)
		m.scatter.solids.append(Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)))
		hit = 0.0
	elif n > 310 and n < 345:
		d.step(dt, Vector2(cos(d.heading), -sin(d.heading)))
		m.captain.position = d.position
	elif n == 345:
		ok(hit > 5.0, "a wall at 40 km/h is a crash (%.1f m/s)" % hit)
		ok(not car.sprite.dents.is_empty(), "and leaves its dent")
		m.scatter.solids.pop_back()
		d.stop()
		ok(m.scatter.solids.size() > before and DriveVehicle.now == null, "he got out: she stands in the way")
		print("VEHICLE KIT ", "ALL PASS" if fails == 0 else "%d FAILED" % fails)
		quit(fails)
	return false
