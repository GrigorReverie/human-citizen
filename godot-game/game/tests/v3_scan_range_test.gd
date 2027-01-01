extends SceneTree
## Every scan has its own reach (Grigor 12-30 18:47Z): on him < Kaia's beacon < the rover < the rover with her mast up.
## (since 2027-01-01 a far one comes back as a rough echo: V3Scan.) Each is tried with a made-up place just inside and just outside its ring. xvfb-run ... --fixed-fps 30 [-- shot]
var main
var f := 0
var k := -1
var fails := 0
var base := Vector2(-300, 60)
var shot := false


func ok(c: bool, s: String) -> void:
	print(("PASS " if c else "FAIL ") + s)
	if not c:
		fails += 1


func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "move": "tap", "at": "-300,60"})
	root.add_child(main)
	shot = OS.get_cmdline_user_args().has("shot")


func _marks(r: float) -> void:
	var w = main.play.world
	main.play.scan.echoes.clear()
	main.play.scan.charge = 4.0
	for e in [["t_in", r - 6.0], ["t_out", r + 6.0]]:
		w.known.erase(e[0])
		w.rough.erase(e[0])
		w.PLACES[e[0]] = {"name": e[0], "kind": "view", "at": base + Vector2(e[1], 0), "see": 0.0}


func _reached(r: float, what: String) -> void:
	var got := {}
	for e in main.play.scan.echoes.values():
		got[e.get("place", "")] = e["r"]
	ok(got.has("t_in") and not got.has("t_out"), "%s reaches %d m and no further" % [what, int(r)])


func _ring_r() -> float:
	for c in main.get_children():
		if c.get("reach") != null and c.has_method("_process") and c.get("secs") != null:
			return c.reach
	return 0.0


func _snap(n: String) -> void:
	if shot:
		root.get_texture().get_image().save_png("/tmp/scan_%s.png" % n)


func _process(_d) -> bool:
	f += 1
	if f < 40:
		return false
	k += 1
	var w = main.play.world
	var rv = main.rover
	match k:
		0:
			ok(V3World.SCAN_R < V3World.BEACON_R and V3World.BEACON_R < V3World.ROVER_R and V3World.ROVER_R < V3World.MAST_R, "small to big: him, beacon, rover, mast")
			ok(maxf(V3World.FOCUS_R, V3World.SURVEY_R) < V3World.ROVER_R and V3World.SHIP_R <= V3World.MAST_R, "nothing carried outreaches the rover, nothing outreaches the mast")
			_marks(V3World.SCAN_R)
			var t: String = main.play.press("scan")
			_reached(V3World.SCAN_R, "his own scan")
			ok(t.contains("t_in"), "it says so (%s)" % t)
			ok(_ring_r() == V3World.SCAN_R, "the ring round him grows to %d m" % int(_ring_r()))
			main.hud.light_up(w._here(), w.scan_reach())
			ok(main.hud.lit_r == V3World.SCAN_R, "only things within it light up")
		22:
			_snap("me")
		60:
			ok(_ring_r() == 0.0, "the ring is gone again")
			_marks(V3World.BEACON_R)
			w.scan_from(Vector3(base.x, 0, base.y))
			_reached(V3World.BEACON_R, "the crew's beacon")
			ok(w.scans[-1]["r"] == V3World.BEACON_R, "its circle on the chart is that size")
			_marks(V3World.SHIP_R)
			main._ship_at = Vector3(base.x, 0, base.y)
			main.play.press("scan_ship")
			_reached(V3World.SHIP_R, "the ship's scan")
			_marks(V3World.ROVER_R)
			rv.global_position = Vector3(base.x, main.ground.height_at(base.x, base.y), base.y)
			rv._mast = 1.0
			rv.scan()
			ok(rv._ping_t >= 0.0 and rv._ping_r == V3World.ROVER_R, "the rover's scan starts at %d m" % int(rv._ping_r))
			rv.camp = true
			ok(rv._ping_r == V3World.ROVER_R, "a scan under way keeps its size")
			rv.camp = false
		150:
			_snap("rover")
		200:
			_reached(V3World.ROVER_R, "the rover")
			_marks(V3World.MAST_R)
			w.known.erase("t_in")
			rv.camp = true
			rv._mast = 1.0
			main.play.camp.things["mast"] = {"st": [0, 0, 0, 0], "stage": 1}
			main.play.scan.charge = 4.0
			ok(rv.ping_range() == V3World.ROVER_R, "half-raised mast: still the rover's own reach")
			main.play.camp.things["mast"]["stage"] = 3
			rv.scan()
			ok(rv._ping_r == V3World.MAST_R, "mast up: %d m" % int(rv._ping_r))
			main.play.camp.things.erase("mast")
			rv.camp = false
		340:
			_reached(V3World.MAST_R, "the rover with her mast up")
			rv.aboard = true
			main.play.scan.charge = 4.0
			ok(w.scan_reach() == V3World.ROVER_R, "sitting in the rover, SCAN is the rover's")
			main.play.press("scan")
			ok(rv._ping_t >= 0.0, "and it is the rover that pings")
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false
