extends SceneTree
## Version 3 gameplay round G6: places found by sight (each by its size), the device scan, the hand scanner's life and
## focused scans, the rover's ping, the seen-land fog, the field guide, the radar, Guide me, and the save.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/play_world_test.gd
var main
var w
var f := 0
var fails := 0
var stage := 0
var t0 := 0
var mark := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _start(opts: Dictionary) -> void:
	if main != null:
		main.queue_free()
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", opts)
	root.add_child(main)
	t0 = f

func _initialize():
	_start({"save": "1", "new": "1", "time_run": "0", "t": "11"})

func _put(p: Vector2) -> void:
	main.captain.position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)

func _process(_d) -> bool:
	f += 1
	var k := f - t0
	match stage:
		0:
			if k == 10:
				w = main.play.world
				ok(w.known.has("pad") and w.known.has("halden") and not w.known.has("pool"), "the pad and Halden are known from the start")
			if k == 40:
				ok(w.seen_at(Vector2(main.captain.position.x, main.captain.position.z)) and w.seen_share() < 0.05, "the land round him is seen, the rest is not (%.3f)" % w.seen_share())
				ok(w.radar(300.0).any(func(c): return c["kind"] == "ship") and w.radar(300.0).any(func(c): return c["kind"] == "animal"), "radar: the Brask and the herd below the pad")
				ok(w.guide.has("shalebuck"), "field guide: shalebuck met by the pad")
				_put(PixelPlay.cave_mouth() + Vector2(0, 45))
			if k == 60:
				ok(not w.known.has("cave"), "a cave mouth is not seen from 45 m")
				_put(PixelPlay.cave_mouth() + Vector2(0, 20))
			if k == 80:
				ok(w.known.has("cave"), "Lowhollow found once he sees the mouth")
				ok(main.play.notes.has("Found: Lowhollow"), "he notes it")
				_put(ValleyMap.MESA + Vector2(0, 390))
			if k == 100:
				ok(w.known.has("mesa"), "the Anvil is seen from 390 m off")
				# the device scan
				_put(ValleyMap.WRECK + Vector2(-17, 0))
				w.known.erase("wreck")
			if k == 102:
				var r: String = main.play.press("scan")
				ok(w.known.has("wreck") and r.contains("Crashed hauler"), "his own scan finds the wreck 17 m off (%s)" % r)
				ok(main.play.scan.echoes.has("place:wreck"), "the echo is kept for the map")
				ok(main.play.press("scan_life").contains("hand scanner"), "life scan needs the hand scanner")
				main.play.kit.pack.add("scanner", 1)
				_put(Vector2(-29, 60))
			if k == 104:
				var r: String = main.play.press("scan_life")
				ok(int(w.last_scan.get("animals", 0)) > 0, "life scan counts the herd (%s)" % r)
				_put(ValleyMap.CLEARING + Vector2(-150, 0))
				w.known.erase("clearing")
				main.captain.facing = Vector2(1, 0)
			if k == 106:
				var r: String = main.play.press("scan_focus")
				ok(w.known.has("clearing"), "focused scan finds the clearing 150 m off (%s)" % r)
				var fp := ValleyMap.CLEARING + Vector2(60, 50)
				for i in 60:
					var a := TAU * float(i) / 60.0
					var p := ValleyMap.CLEARING + Vector2(cos(a), sin(a)) * 70.0
					if main.ground.kinds_at(p.x, p.y).r > 0.6:
						fp = p
						break
				_put(fp)
			if k == 126:
				ok(w.guide.has("pine"), "field guide: Tessaly pine in the forest")
				var had: Dictionary = w.guide.duplicate()
				w.guide.clear()
				for far in [Vector2(75326, -19679), Vector2(74864, -19720), Vector2(65500, 0), Vector2(34893, 6121)]:
					w._meet_life(far)
				ok(w.guide.is_empty(), "the valley's plants are not met out in the far lands (%s)" % [w.guide.keys()])
				w.guide = had
				ok(main.play.journal()["field_guide"].size() >= 2, "the journal lists the field guide")
				# Guide me
				ok(main.play.press("guide:arch").contains("do not know"), "no Guide me to a place he has not found")
				var r: String = main.play.press("guide:pool")
				ok(r.contains("do not know"), "the pool is not found yet")
				main.play.press("guide:cave")
				ok(w.waypoint != null and w.waypoint_line().begins_with("Lowhollow"), "waypoint to Lowhollow (%s)" % w.waypoint_line())
				_put(PixelPlay.cave_mouth() + Vector2(-6, 12))
			if k == 146:
				ok(w.waypoint == null, "arrived: the waypoint clears")
				# the rover's ping reveals what is round it
				var r = main.rover
				r.global_position = Vector3(ValleyMap.POOL.x + 230, main.ground.height_at(ValleyMap.POOL.x + 230, ValleyMap.POOL.y), ValleyMap.POOL.y)
				r._ping_t = 3.95
			if k == 150:
				ok(w.rough.has("pool") or main.play.scan.echoes.has("place:pool"), "from 230 m the pool is a rough echo")
				var r2 = main.rover
				r2.global_position = Vector3(ValleyMap.POOL.x + 150, main.ground.height_at(ValleyMap.POOL.x + 150, ValleyMap.POOL.y + 120), ValleyMap.POOL.y + 120)
				r2._ping_t = 3.95
			if k == 156:
				ok(w.known.has("pool"), "the rover's ping finds the seep pool")
				main.play.press("guide:pool")
				mark["share"] = w.seen_share()
				mark["known"] = w.known.size()
				main.play.save_now()
				_start({"save": "1", "time_run": "0"})
				stage = 1
		1:
			if k == 30:
				w = main.play.world
				ok(w.known.size() == int(mark["known"]), "places kept in the save")
				ok(absf(w.seen_share() - float(mark["share"])) < 0.01, "seen land kept (%.3f)" % w.seen_share())
				ok(w.guide.has("pine") and w.waypoint != null, "field guide and waypoint kept")
				main.play.save.wipe()
				print("play_world_test: %d failed" % fails)
				quit(1 if fails > 0 else 0)
	if f > 6000:
		ok(false, "timed out at stage %d" % stage)
		quit(1)
	return false
