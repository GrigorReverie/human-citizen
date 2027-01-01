extends SceneTree
## Scanning as a mechanic (Grigor 2027-01-01): he chooses what to scan for on every SCAN there is, far echoes come back
## rough and sharpen from a second spot, a sharp one is read by its wave or by Kaia, the weather scan sees ahead, and the
## raiders hear the rest. xvfb-run ... --fixed-fps 30 [-- shot] saves stills to /tmp/scan_*.png
var main
var f := 0
var fails := 0
var shot := false
var base := Vector2(-60, 60)
var sc: V3Scan
var ui
var hud
var far: Dictionary


func ok(c: bool, s: String) -> void:
	print(("PASS " if c else "FAIL ") + s)
	if not c:
		fails += 1


func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "move": "tap", "at": "-60,60", "rover_at": "-72,64", "rover_h": "2.6", "squad": "pick", "dpr": "1"})
	root.add_child(main)
	shot = OS.get_cmdline_user_args().has("shot")


func snap(n: String) -> void:
	if shot:
		root.get_texture().get_image().save_png("/tmp/scan_%s.png" % n)


func btn(id: String) -> Vector2:
	for b in hud.holds.btns:
		if b["id"] == id:
			return b["c"]
	return hud._find(id).get("c", Vector2.ZERO)


## a finger that rests s seconds
func rest(p: Vector2, s := 0.35) -> void:
	hud._down(0, p)
	hud._touch[0]["ms"] -= int(s * 1000.0)
	hud._holds(0.0)


func tap(p: Vector2) -> void:
	hud._down(0, p)
	hud._up(0, p)


func stand(p: Vector2) -> void:
	main.captain.position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)


func _process(_d) -> bool:
	f += 1
	if f < 40:
		return false
	hud = main.hud
	sc = main.play.scan
	ui = hud.scans
	var w = main.play.world
	var pt := V3Style.pt(1)
	match f:
		45:
			ok(btn("scan") == Vector2.ZERO, "no SCAN on the main screen on foot")
			hud.device.open("crew")
		50:
			tap(hud.device.scan_rect().get_center())
			ok(ui.list_open and sc.charge == 4.0, "his very first tap asks what to scan for")
		56:
			snap("choice")
			var r: Rect2 = ui.row_rect(4)
			hud._down(0, r.get_center())
			hud._up(0, r.get_center())
			ok(hud.device.tab == "map", "the watch turns to its map for the answer")
			ok(not ui.list_open and sc.kind == "tech" and sc.charge < 3.2, "a tap on Machines scans for machines and takes a charge")
			ok(sc.echoes.values().all(func(e): return e["kind"] == "tech") and sc.echoes.has("tech:rover") and sc.echoes["tech:rover"]["sharp"], "one kind per scan: %s" % str(sc.echoes.keys()))
			var p: Vector2 = hud.device.scan_rect().get_center()
			rest(p)
			ok(ui.list_open, "holding it opens the choice")
			hud._move(0, p - Vector2(60 * pt, 0))
			hud._move(0, Vector2(p.x - 90 * pt, ui.row_rect(0).get_center().y))
			ok(ui.hot == "ore", "sliding picks a row (%s)" % ui.hot)
			hud._up(0, Vector2(p.x - 90 * pt, ui.row_rect(0).get_center().y))
			ok(sc.kind == "ore" and not ui.list_open, "letting go there scans for it")
			rest(p)
			hud._up(0, p)
			ok(ui.list_open, "letting go on the button leaves the choice open")
			hud._down(0, Vector2(20, 300))
			hud._up(0, Vector2(20, 300))
			ok(not ui.list_open and sc.kind == "ore", "a tap outside closes it")
			ok(hud.device.is_open(), "... and the watch stays open")
		70:
			snap("ore_me")
			main.play.press("crew_join:Kaia")
			hud.device.open("crew")
			hud.device.crew_open = "Kaia"
		74:
			snap("crew")
			var at := Vector2.ZERO
			for r in hud.device._rows:
				if r[1] == "crew_scan":
					at = (r[0] as Rect2).get_center()
			ok(at != Vector2.ZERO, "Kaia's orders on the watch have her beacon scan")
			rest(at)
			ok(ui.list_open and ui._list_way == "beacon", "holding it opens the same choice")
			var q: Vector2 = ui.row_rect(5).get_center()
			hud._up(0, at)
			tap(q)
			ok(sc.kind == "under" and String(main.play.crew._then.get("Kaia", "")) == "scan", "picking sends her to scan for it")
			main.play.press("crew_all:follow")
			hud.device.close()
		100:
			# a far place: rough, the same from the same spot, sharp from another one
			w.PLACES["t_far"] = {"name": "Test ruin", "kind": "view", "at": base + Vector2(150, 0), "see": 0.0}
			w.known.erase("t_far")
			sc.charge = 4.0
			var d: Dictionary = sc.ping("rover", base, 250.0, "place")
			far = sc.echoes["place:t_far"]
			ok(not far["sharp"] and far["r"] > 20.0 and not w.known.has("t_far") and w.rough.has("t_far"), "150 m off: a rough circle of %d m" % int(far["r"]))
			ok((far["pos"] as Vector2).distance_to(far["at"]) <= far["r"], "the thing is inside its circle")
			d = sc.ping("rover", base + Vector2(3, 0), 250.0, "place")
			ok(not far["sharp"] and String(d["text"]).contains("Same") or d["n"] > 1 and not far["sharp"], "same spot, same echo (%s)" % d["text"])
			sc.ping("beacon", base + Vector2(40, 40), 250.0, "place")
			ok(far["sharp"] and w.known.has("t_far") and not w.rough.has("t_far"), "from another spot it is sharp, and on his map")
			# what is close is sharp at once
			sc.echoes.clear()
			main.play.ore.touched.clear()
			sc.ping("foot", Vector2(-52, 36), 20.0, "ore")
			var o := sc.echoes.values().filter(func(e): return e.has("ore"))
			ok(o.size() > 0 and o[0]["sharp"], "a rock within 9 m is sharp at once")
			# reading it himself
			ui.tap_echo(o[0]["key"])
			ok(ui.key == o[0]["key"] and not ui.panel().is_empty(), "a tap opens the echo")
		101:
			ui.v = clampf(ui.target() + 0.15, 0.0, 1.0)
		110:
			snap("read")
			ui.v = ui.target()
		150:
			var e: Dictionary = ui.echo()
			ok(int(e["read"]) == 2 and (e["full"]["lines"] as Array).size() == 2 and String(e["full"]["lines"][1]).contains("grade"), "his wave on its wave: all of it (%s)" % str(e["full"]))
			snap("read_done")
			var g: Rect2 = ui.panel()["guide"]
			hud._down(0, g.get_center())
			hud._up(0, g.get_center())
			ok(ui.key == "" and w.waypoint != null, "GUIDE ME sets the way there")
			w.waypoint = null
			# Kaia tells less
			e["read"] = 0
			sc.read(e["key"], 1)
			ok((e["full"]["lines"] as Array).size() == 1, "Kaia tells less: %s" % str(e["full"]["lines"]))
		160:
			# underground: caves and buried things
			sc.echoes.clear()
			var b := sc._buried(base, 600.0)
			ok(b.size() > 3, "%d things lie buried within 600 m" % b.size())
			var c: Dictionary = b[0]
			stand(c["at"])
			sc.ping("foot", c["at"] + Vector2(3, 0), 20.0, "under")
			var k := "cache:" + String(c["id"])
			ok(sc.echoes[k]["sharp"] and sc.echoes[k]["name"] == "Something buried", "under his feet: something buried")
			sc.read(k, 2)
			ok(sc.echoes[k]["name"] == c["name"], "read: " + String(c["name"]))
			ok(sc.markers().size() == 1, "and a spot to dig")
			var t := String(main.play.press("scan_dig:" + String(c["id"])))
			ok(t.begins_with("Dug up"), t)
			ok(sc.markers().is_empty() or not sc.caches[c["id"]]["dug"], "what is dug up is gone")
			var was: String = sc.kind
			var s: Dictionary = sc.save_state()
			sc.caches = {}
			sc.kind = "place" if was != "place" else "ore"
			sc.load_state(JSON.parse_string(JSON.stringify(s)))
			ok(sc.caches.has(c["id"]) and sc.kind == was, "the save remembers")
			stand(base)
		170:
			sc.kind = "under"
			sc.charge = 4.0
			main._play_press("scan")
			sc.echoes["cache:x"] = {"key": "cache:x", "kind": "under", "cache": "x", "at": base + Vector2(8, 4), "pos": base + Vector2(8, 4), "r": 5.0, "sharp": false, "read": 0, "name": "x", "icon": "box", "spots": [], "born": sc.clock, "show": sc.clock}
		205:
			snap("under")
			sc.echoes.clear()
		210:
			# weather: how far ahead, silent
			main.storm.auto = true
			main.storm.next_in = 30.0
			main.storm.due = "sand"
			w.last_scan = {}
			sc.kind = "weather"
			sc.charge = 4.0
			main._play_press("scan")
			ok(sc.sky_words().begins_with("Calm for the next 1.5"), "on foot it sees 90 s: " + sc.sky_words())
			ok(w.last_scan.is_empty(), "nobody hears it, no job takes it for a scan")
			sc.ping("rover", base, 250.0, "weather")
			ok(sc.sky_words().begins_with("Sandstorm in 1:3"), "the rover sees further: " + sc.sky_words())
			ok(main.storm.next_kind() == "sand", "and what it says is what comes")
		225:
			snap("weather")
			hud.device.open("map")
			ok(ui.sky_rect().size.x > 0.0, "the forecast shows with the watch open")
			ok(not ui.sky_rect().intersects(hud.device.sheet()), "... beside it, not over it")
			hud.device.close()
			main.storm.auto = false
		230:
			# a storm halves the reach
			main.storm.start(1, 0.0)
			main.storm.skip(30.0)
			ok(sc.storm_here(), "in the storm")
			ok(sc.ping("rover", base, 250.0, "place")["r"] == 125.0, "scans reach half as far")
			main.storm._over()
			# people move on
			sc.echoes.clear()
			main.captain.position.x += 0.0
			var cr = main.critters
			cr.animals[0]["pos"] = Vector3(base.x + 5, 0, base.y)
			sc.ping("foot", base, 20.0, "life")
			ok(sc.echoes.values().any(func(e): return e["moves"] and e["sharp"]), "an animal beside him is sharp")
			sc.clock += 30.0
			sc._process(0.0)
			ok(sc.echoes.values().all(func(e): return not e["sharp"]), "half a minute later nobody knows where it went")
			sc.clock += 120.0
			sc._process(0.0)
			ok(sc.echoes.is_empty(), "and then it is gone")
			# raiders hear
			var cb = main.play.combat
			stand(V3Combat.CAMP + Vector2(60, 20))
			main.captain.visible = true
			ok(not sc.ping("foot", V3Combat.CAMP + Vector2(90, 0), 20.0, "place")["heard"], "his own small scan, 90 m off: nobody hears")
			stand(base)
			for r in cb.raiders:
				(r["node"] as Node3D).visible = true      # (he is too far for them to be out)
			ok(sc.ping("rover", V3Combat.CAMP + Vector2(70, 20), 250.0, "place")["heard"], "the rover's is heard")
			ok(cb.raiders.filter(func(r): return r.has("look")).size() == 2, "two of them go and look")
			ok(not hud._toasts.is_empty(), "he is told")
		231:
			for i in 90 * 30:
				for r in main.play.combat.raiders:
					if r.has("look"):
						main.play.combat._raider(r, 1.0 / 30.0)
				if not main.play.combat.raiders.any(func(r): return r.has("look")):
					break
				if i % 300 == 0:
					print("  look ", main.play.combat.raiders.filter(func(r): return r.has("look")).map(func(r): return [r["node"].position.distance_to(Vector3(V3Combat.CAMP.x + 70, r["node"].position.y, V3Combat.CAMP.y + 20)), r["look"]["t"]]))
			ok(not main.play.combat.raiders.any(func(r): return r.has("look") and float(r["look"]["left"]) <= 0.0), "they look round and go back")
			# the charges
			sc.charge = 1.2
			sc.kind = "place"
			main.play.press("scan")
			ok(String(main.play.press("scan")).contains("charging"), "an empty scanner has to charge")
			ok(sc.cost("mast") == 2, "the mast takes two")
			sc.charge = 4.0
			sc.echoes.clear()
			w.PLACES["t_mid"] = {"name": "Old pump", "kind": "view", "at": base + Vector2(12, 9), "see": 0.0, "r": 0.0}
			sc.ping("foot", base, 20.0, "place")
			sc.ping("foot", base + Vector2(1, 1), 20.0, "ore")
			cr_near()
			sc.ping("foot", base, 20.0, "life")
			sc.ping("foot", base + Vector2(0, 2), 20.0, "tech")
		275:
			snap("marks")
			hud.device.open("map")
			hud.device.span = 160.0
			hud.device.centre = base
		310:
			snap("map")
			var tr: Rect2 = hud.device._tabs()[-1][3]
			rest(tr.get_center())
			ok(ui.list_open, "holding the device's SCAN opens the same choice")
		318:
			snap("device_choice")
			hud._up(0, hud._touch[0]["pos"])
			ui.close_list()
			hud.device.close()
		330:
			main.rover.aboard = true
			main.rover.driving = true
			main.rover.tool = "scan"
			main.rig.target = main.rover
			main.captain.visible = false
		345:
			var p := btn("r_fire")
			ok(p != Vector2.ZERO, "the rover's scan button")
			rest(p)
			ok(ui.list_open and ui._list_way in ["rover", "mast"], "holding it opens the same choice")
		352:
			snap("rover_choice")
			hud._move(0, Vector2(btn("r_fire").x - 90 * pt, ui.row_rect(2).get_center().y))
			hud._up(0, Vector2(btn("r_fire").x - 90 * pt, ui.row_rect(2).get_center().y))
			ok(sc.kind == "life" and main.rover._ping_t >= 0.0 and main.rover._ping_kind == "life", "sliding to Life sends the rover's scan for life")
		353:
			hud.open_ring("rover")
			var hit := false
			for k in hud.ring_items.size():
				if hud.ring_items[k]["id"] == "r_scan":
					hit = true
			ok(ui.holds("ship_scan")["way"] == "ship" and ui.holds("r_scan")["way"] == "rover", "the rings' Scan has it too (on the ring now: %s)" % str(hit))
			hud.close_ring()
		480:
			snap("rover_life")
			print("DONE fails=%d" % fails)
			quit(1 if fails > 0 else 0)
	return false


func cr_near() -> void:
	main.critters.animals[0]["pos"] = Vector3(base.x - 6, 0, base.y - 3)
