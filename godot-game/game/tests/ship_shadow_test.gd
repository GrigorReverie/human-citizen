extends SceneTree
## Ship shadow LOD checks (round 17):  godot --headless --fixed-fps 60 --path . -s res://tests/ship_shadow_test.gd
var main
var f := 0
var fails := 0
var alts := [0.0, 1.0, 2.9, 3.5, 10.0, 40.0, 120.0, 400.0, 2.0, 0.0]
var seen := {}
var ext0 := 0.0
func ok(c: bool, m: String) -> void:
	print(("PASS  " if c else "FAIL  ") + m)
	if not c:
		fails += 1
func _initialize():
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	f += 1
	if f < 10:
		return false
	var i := (f - 10) / 20
	if i >= alts.size():
		var ss: ShipShadow = main.ship_shadow
		ok(seen[0.0][0] == 0.0 and seen[0.0][2], "parked: no map shadow, ship in the ground buffer")
		ok(seen[1.0][0] > 0.0 and seen[1.0][0] < 1.0 and seen[1.0][2], "1 m: map shadow fading in while the buffer still holds the ship (%.2f)" % seen[1.0][0])
		ok(seen[2.9][2] and not seen[3.5][2], "the ship leaves the buffer at 3 m")
		ok(seen[3.5][0] >= 0.99, "full map shadow once out of the buffer")
		ok(seen[10.0][1] < seen[40.0][1] and seen[40.0][1] < seen[120.0][1], "softer the higher she flies (levels %.2f, %.2f, %.2f)" % [seen[10.0][1], seen[40.0][1], seen[120.0][1]])
		ok(seen[400.0][0] > 0.5 and seen[400.0][0] < seen[40.0][0], "high up: lighter but still there (%.2f)" % seen[400.0][0])
		ok(seen[400.0][3] == ext0 and seen[400.0][4] == seen[0.0][4], "the ground buffer keeps its size and height range in flight (%.0f m, parked %.0f m, top %.1f m)" % [seen[400.0][3], ext0, seen[400.0][4]])
		ok(seen[2.0][2] and seen[2.0][0] > 0.0, "coming down: back in the buffer below 3 m")
		ok(ss.vps.size() == 6 and ss.vps[5].size.x == ss.n0 >> 5, "six levels, each half the size")
		print("RESULT %d failed" % fails)
		return true
	var a: float = alts[i]
	var fl: Flight = main.flight
	if a > 0.0:
		fl.phase = "air"
		fl.kneel = 0.0
		fl.ramp = 0.0
		fl.alt = a
		fl.vz_v = 0.0
		fl._climb = 0.0
		fl._core_from_ship()            # the flight core owns the height in the air (round 18)
	else:
		fl.phase = "parked"
		fl.alt = 0.0
	if (f - 10) % 20 == 19:
		var ss: ShipShadow = main.ship_shadow
		if a == 0.0 and ext0 == 0.0:
			ext0 = main.hf.extent
		seen[a] = [ss.strength, ss.level, ss.in_buffer(main.ship), main.hf.extent, main.hf.z1]
	return false
