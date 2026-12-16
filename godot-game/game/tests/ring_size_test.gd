extends SceneTree
## The flight ring never shrinks below a readable size on screen when the view zooms out (Grigor 2026-12-16).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/ring_size_test.gd
var main
var f := 0
var fails := 0


func check(n: String, ok: bool) -> void:
	if not ok:
		fails += 1
	print(("ok   " if ok else "FAIL ") + n)


func _initialize():
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)


func _process(_d) -> bool:
	f += 1
	if f == 30:
		var ring: FlightRing = main.hud.ring
		var vs: Vector2 = root.get_visible_rect().size
		var cam: Camera3D = main.rig.camera
		var fl := {"r": 34.0}
		var last_px := 1e9
		for sz in [40.0, 80.0, 200.0, 600.0, 3000.0, 20000.0]:
			cam.size = sz
			var px: float = ring.ring_r(fl) * vs.y / sz
			print("camera ", sz, " ring radius ", snappedf(px, 0.1), " px")
			check("zoom %d keeps the ring at least %d px" % [sz, int(FlightRing.MIN_RING_PX)], px >= FlightRing.MIN_RING_PX - 0.5)
			if sz >= 600.0:
				check("it holds that size (no more shrinking) at zoom %d" % sz, absf(px - last_px) < 0.5 or last_px > 1e8 or sz == 600.0)
			last_px = px
		# the ship herself: far out she is drawn bigger so her shape reads; close in she is her real size
		var fl2 := {"r": 34.0, "node": main.ship}
		cam.size = 3000.0
		for i in 60:
			ring._stand_in(fl2, 0.1)
		var want: float = FlightRing.MIN_SHIP_PX / (68.0 * vs.y / 3000.0)
		print("stand-in scale ", main.flight.fake_scale, " (wanted ", want, ")")
		check("far out the ship is drawn bigger", main.flight.fake_scale > 2.0 and absf(main.flight.fake_scale - want) < 0.2)
		cam.size = 40.0
		for i in 60:
			ring._stand_in(fl2, 0.1)
		check("close in she is her real size again", absf(main.flight.fake_scale - 1.0) < 0.01)
		for i in 5:
			ring._stand_in({}, 0.1)
		check("not flying: real size", main.flight.fake_scale == 1.0)
		check("close in, the ring is as before (34 m or the width limit)", ring.ring_r(fl) <= 34.0 + 0.01)
		print("RING SIZE TEST: ", fails, " failed")
		quit()
	return false
