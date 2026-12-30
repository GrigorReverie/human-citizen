extends SceneTree
## V3 squad camp (12-30): ordered from the captain's seat while driving, the squad does all of it, the big tent is a
## room he walks into, they sleep in its cots, find things to do, do what they are asked, and climb back in after.
## godot --headless --fixed-fps 30 --path . -s res://tests/v3_camp_big_test.gd
var main
var rv
var cp
var f := 0
var fails := 0
var stage := 0
var t0 := 0
var near := 99.0
var seen := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "16.5", "at": "-300,140"})
	root.add_child(main)

func _next(s: int) -> void:
	stage = s
	t0 = f

func _closest() -> float:
	var worst := 99.0
	var ps := []
	for n in rv.crew:
		if rv.crew[n]["state"] != "in" and rv.crew[n]["node"].visible and not (cp._seat.has(n) and cp._seat[n].get("abed", false)):
			ps.append(cp._pos(n))
	if main.captain.visible:
		ps.append(cp._cap2())
	for i in ps.size():
		for j in i:
			worst = minf(worst, (ps[i] as Vector2).distance_to(ps[j]))
	return worst

func _process(_d) -> bool:
	f += 1
	var k := f - t0
	if f == 5:
		rv = main.rover
		cp = main.play.camp
	if f < 6:
		return false
	if (stage == 4 or stage == 3 and k > 120) and _closest() < 0.7 and not seen.has("c%d" % (f / 200)):
		seen["c%d" % (f / 200)] = 1
		print("   close at ", stage, " ", k, " he ", cp._cap2() - cp.things["tent"]["at"])
		for n in cp._seat:
			print("      ", n, " ", cp._pos(n) - cp.things["tent"]["at"], " ", cp._seat[n]["do"], " there ", cp._seat[n]["there"], " sq ", cp._seat[n].get("sq"))
	match stage:
		0:
			if f == 6:
				rv.position = Vector3(-300, main.ground.height_at(-300, 132), 132)
				for n in rv.crew:
					rv.crew[n]["node"].global_position = rv.position + Vector3(randf_range(-4, 4), 0, 4)
					rv.crew[n]["state"] = "out"
				main.captain.position = rv._door(0)
				rv.mount_up()
			if rv.crew_aboard() >= 5 and k > 60 or k > 900:
				rv.get_in(true)
				ok(rv.aboard and rv.driving and rv.crew_aboard() == 5, "he drives, all five aboard")
				rv.speed = 6.0
				ok(main._rover_extras(true).any(func(b): return b["id"] == "r_camp"), "Set up camp is offered while she rolls")
				main.ui_press("r_camp")
				ok(rv._camp_wait and not rv.camp, "she pulls up first")
				_next(1)
		1:
			if rv.camp or k > 200:
				ok(rv.camp and absf(rv.speed) < 0.5 and rv.aboard, "stopped, the order stands, he is still in his seat (%.1f s)" % (k / 30.0))
				_next(2)
		2:
			if k == 60:
				ok(cp.phase == "up" and cp._w.size() == 5 and not cp._w.has(""), "all five at it, without him")
				ok(cp.big(), "the big tent has a place (rise under it %.2f m)" % (cp._thi - cp._tlo))
				main._stick = Vector2(0.9, 0.2)
			if k == 150:
				ok(absf(rv.speed) < 0.3 and rv.camp, "his thumb on the stick doesn't drag her out of the camp")
				main._stick = Vector2.ZERO
			if k > 90:
				var cl := _closest()
				if cl < near and cl < 0.6:
					print("   %.2f m at %d: " % [cl, k], rv.crew.keys().map(func(n): return [n, rv.to_local(rv.crew[n]["node"].global_position).snapped(Vector3.ONE * 0.1), rv.crew[n].has("exit"), cp._w.get(n, {}).get("step", "")]))
				near = minf(near, cl)
			if cp.phase == "set" or k > 2700:
				ok(cp.phase == "set", "the big camp stands after %.0f s" % (k / 30.0))
				if cp.phase != "set":
					print(cp.fire, rv.position, cp.things["tent"]["at"])
					for t in cp._tasks:
						if not t["done"]:
							print("   open ", t)
					print(cp._w)
				ok(k / 30.0 < 60.0, "under a minute")
				ok(near > 0.6, "nobody on top of each other (closest %.2f m)" % near)
				ok(cp.things.size() >= 20 and cp.has("beds"), "%d pieces, the tent furnished" % cp.things.size())
				var fr := 0
				for i in cp.SEATS.size():
					fr += 1 if cp.has("seat%d" % i) else 0
				ok(fr == 6, "six stools round the fire")
				ok(main.scatter.inside.any(func(b): return b["id"] == "camp_tent"), "the tent is a room")
				rv.get_out()
				main.captain.position = cp._g(cp._tl(0.7, -4.0))
				near = 99.0
				_next(3)
		3:
			if k == 5:
				var a: Vector3 = main.captain.position
				var b: Vector3 = cp._g(cp._tl(0.7, -1.2))
				ok(main.walker().clear(a, b), "the way in is open")
				ok(not main.walker().clear(a, cp._g(cp._tl(-3.0, -0.6))), "its side is not")
				main.captain.position = cp._g_in(cp._tl(0.7, -1.2))
			if k == 60:
				ok(main.walk_in.is_inside("camp_tent"), "inside: the tent opens up")
				ok(absf(main.captain.position.y - cp._thi) < 0.1, "he stands on its floor")
				ok(cp.heat_at(main.captain.position) > 0.2 and main.play.rain.roofed(main.captain.position) if main.play.get("rain") != null else true, "warm and dry in there")
				main.captain.position = cp._g_in(cp._my_cot() + Vector2(0.4, -0.9))
			if k == 66:
				ok(main.play.markers().any(func(m): return m["key"] == "camp_cot"), "his own cot: SLEEP")
				main.captain.position = cp._g_in(cp._tl(0.7, -6.6))
				ok(cp.ask_items("").map(func(i): return i[0]) == ["camp_meal", "camp_sleep", "camp_pack"], "what the whole squad can be asked")
				ok(cp.ask_items("Odile").size() == 3, "and one of them: %s" % str(cp.ask_items("Odile").map(func(i): return i[1])))
				ok(cp.ask("camp_sleep", "") == "", "get some rest")
			if k > 120:
				near = minf(near, _closest())
			if k == 900:
				var abed: int = cp._seat.values().filter(func(s): return s.get("abed", false)).size()
				ok(abed == 4 and cp._seat.values().filter(func(s): return s["do"] == "watch").size() == 1, "four in their cots, one on watch (%d)" % abed)
				ok(main.pieces.chunks.has("camp_sleep") and cp._seat.keys().all(func(n): return cp._seat[n].get("abed", false) != rv.crew[n]["cs"].visible), "drawn tucked in")
				ok(near > 0.6, "through the door without a crush (closest %.2f m)" % near)
				ok(cp.lend("Mira") and rv.crew["Mira"]["state"] == "out" and rv.crew["Mira"]["cs"].visible == false, "Mira can be sent on an errand (still under canvas)")
				main.play.crew.order("Mira", "follow")
			if k == 1300:
				ok(rv.crew["Mira"]["cs"].visible and not cp.in_tent(cp._pos("Mira")), "she came out to him (%s, he at %s)" % [str(cp._pos("Mira") - cp.things["tent"]["at"]), str(cp._cap2() - cp.things["tent"]["at"])])
				cp.back("Mira")
				ok(cp._seat.has("Mira"), "and goes back to the camp after")
				main.play.kit.pack.add("forage", 3)
				main.play.kit.pack.add("meal", 1)
				main.play.body.food = 0.2
				main.captain.position = cp._g(cp.fire + Vector2(3.6, 3.6))
				var said: String = cp.ask("camp_meal", "")
				ok(said == "" and cp._chef == "Mira", "cook something: Mira takes the pot %s" % said)
			if k == 2400:
				ok(main.play.body.food > 0.6 and cp._chef == "", "supper is handed out (food %.2f)" % main.play.body.food)
				_next(4)
		4:
			# a long afternoon: what do they get up to
			if k == 1:
				main.hour = 14.0
				for n in cp._seat:
					cp._seat[n]["t"] = 1.0
			for n in cp._seat:
				if cp._seat[n].get("there", false):
					seen[String(cp._seat[n]["do"]).rstrip("0123456789")] = true
			near = minf(near, _closest())
			if k % 30 == 0:
				main.hour = 14.0
			if k == 4500:
				ok(seen.size() >= 6, "they find things to do: %s" % str(seen.keys()))
				ok(near > 0.6, "still never in a heap (%.2f m)" % near)
				rv.get_in(true)
				main.ui_press("r_camp")
				ok(cp.phase == "down" and not rv.camp, "Break camp from his seat")
				_next(5)
		5:
			if cp.phase == "" or k > 1900:
				ok(cp.phase == "", "packed in %.0f s" % (k / 30.0))
				if cp.phase != "":
					for t in cp._tasks:
						if not t["done"]:
							print("   open ", t)
					print(cp._w)
				ok(not main.scatter.inside.any(func(b): return b["id"] == "camp_tent") and cp._solids.is_empty() and not main.pieces.chunks.has("camp_sleep"), "nothing left behind")
				_next(6)
		6:
			if rv.crew_aboard() == 5 or k > 700:
				ok(rv.crew_aboard() == 5, "and all five are back in their seats")
				print("v3_camp_big_test: %d failed" % fails)
				quit(1 if fails else 0)
	return false
