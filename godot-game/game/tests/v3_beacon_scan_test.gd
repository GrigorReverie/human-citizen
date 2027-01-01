extends SceneTree
## Kaia's beacon scan (Grigor NOTE 12-25 15:53Z): beacon down, ping, a report of what's worth checking, finds on the
## chart ~5 min, beacon packed up again. xvfb-run ... -s res://tests/v3_beacon_scan_test.gd [-- shot]
var main
var f := 0
var fails := 0
var t2 := Vector2.ZERO
var b = null
var said := []
var seen_ping := false
var gone_f := 0
var shot_f := -1
func ok(c: bool, s: String) -> void:
	print(("PASS " if c else "FAIL ") + s)
	if not c:
		fails += 1
func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "move": "tap", "at": "-60,40"})
	root.add_child(main)
func _process(_d) -> bool:
	f += 1
	if f < 40:
		return false
	var cr = main.play.crew
	if f == 40:
		main.play.people.said.connect(func(_nd, n, t): said.append([n, t]))
		cr.press("crew_all:follow")
		main.play.scan.choose("ore")                # what he sends her to look for
	if f == 120:
		var cp: Vector3 = main.captain.global_position
		t2 = Vector2(cp.x, cp.z) + Vector2(18, 0)
		cr.press("crew_pick:all")
		cr.press("crew_send:%f:%f:0:0:scan:1.2" % [t2.x, t2.y])
		ok(String(cr._then.get("Kaia", "")) == "scan", "Kaia takes the scan")
	if f > 120 and f % 90 == 0:
		print("  t ", f, " kaia ", cr.node_of("Kaia").global_position, " ord ", cr.orders.get("Kaia"), " act ", cr.act.get("Kaia"), " job ", cr._scan_job.get("Kaia", {}).get("stage", "-"))
	if f == shot_f and OS.get_cmdline_user_args().has("shot"):
		root.get_texture().get_image().save_png("/tmp/beacon_live.png")
	if f > 120 and f < 1500:
		var j: Dictionary = cr._scan_job.get("Kaia", {})
		if not j.is_empty() and j["stage"] == "ping" and not seen_ping:
			seen_ping = true
			b = j.get("beacon")
			shot_f = f + 75
			ok(String(cr.act.get("Kaia", "")) == "scanning from the beacon", "beacon down, scanning (%s)" % cr.act.get("Kaia", ""))
			ok(not main.has_method("scan_beacon") or (b != null and is_instance_valid(b)), "the beacon stands there (or the world's prop isn't in yet: %s)" % main.has_method("scan_beacon"))
		if cr.last_scan_report != "" and not cr._scan_job.has("Kaia") and gone_f == 0:
			gone_f = f
		if gone_f > 0 and f == gone_f + 40:
			var rep: bool = said.any(func(e): return e[0] == "Kaia" and String(e[1]).begins_with("Ping's back"))
			ok(rep, "Kaia reports: " + cr.last_scan_report)
			var w = main.play.world
			ok(w.live_finds().size() > 0 or cr.last_scan_report.contains("Nothing"), "finds on the chart (%d)" % w.live_finds().size())
			var r2: Dictionary = w.scan_from(Vector3(807, 0, 141))
			ok(r2["lines"].size() > 0, "by the creek the first scan is only rough (%s)" % str(r2["lines"]))
			var wet: Array = main.play.scan.echoes.values().filter(func(e): return String(e["key"]).contains("water") and (e["pos"] as Vector2).distance_to(Vector2(807, 141)) < 90.0)
			if not wet.is_empty():
				var q: Vector2 = wet[0]["pos"]
				r2 = w.scan_from(Vector3(q.x - 25.0, 0, q.y))      # a second spot, and a third
				r2 = w.scan_from(Vector3(q.x, 0, q.y + 25.0))
			ok(str(main.play.scan.echoes.keys()).contains("water") and main.play.scan.echoes.values().any(func(e): return e["sharp"] and String(e["key"]).contains("water")), "by the creek the scan finds water (%s)" % str(r2["lines"]))
			ok(w.live_finds().all(func(e): return int(e["until"]) - Time.get_ticks_msec() > 280000), "they stay about 5 minutes")
			ok(b == null or not is_instance_valid(b) or b.is_queued_for_deletion(), "beacon packed up, nothing left in the world")
			ok(said.any(func(e): return e[0] == "Kaia" and e[1] == "Beacon's packed."), "she says it's packed")
			if OS.get_cmdline_user_args().has("shot"):
				main.hud.device.open("map")
				main.hud.device.span = 300.0
				main.hud.device.centre = Vector2(main.captain.global_position.x, main.captain.global_position.z) if main.hud.device.get("centre") != null else null
				f = 1500
				return false
			print("DONE fails=%d" % fails)
			quit()
	if f == 1500 and not OS.get_cmdline_user_args().has("shot"):
		ok(false, "scan finished in time (job %s, report '%s')" % [str(cr._scan_job.get("Kaia", {})), cr.last_scan_report])
		print("DONE fails=%d" % fails)
		quit()
	if f == 1530:
		root.get_texture().get_image().save_png("/tmp/beacon_map.png")
		print("DONE fails=%d" % fails)
		quit()
	return false
