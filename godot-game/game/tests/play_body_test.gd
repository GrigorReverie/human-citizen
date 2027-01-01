extends SceneTree
## Version 3 gameplay round G4: water, food, rest, the canteen, injuries + med kit, death and the bunk, camp + sleep,
## gathering (creek, roots, scrap, rock samples), trading in Halden, ship wear + repair, and the save.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/play_body_test.gd
var main
var body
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
	_start({"save": "1", "new": "1", "t": "12"})

func _put(p: Vector2) -> void:
	if not p.is_finite():
		return                            # nothing found: its own check has failed already, don't throw him off the world
	main.captain.position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)

func _has(items: Array, press_id: String) -> bool:
	for it in items:
		if String(it[1]) == press_id:
			return true
	return false

## first point in a ring search around c whose ground kind channel passes
func _find(c: Vector2, ch: String, over: float) -> Vector2:
	for r in range(0, 260, 6):
		for i in 24:
			var a := TAU * float(i) / 24.0
			var p := c + Vector2(cos(a), sin(a)) * float(r)
			var k: Color = main.ground.kinds_at(p.x, p.y)
			var v: float = {"r": k.r, "g": k.g, "b": k.b}[ch]
			if v > over:
				return p
	return Vector2.INF

func _process(_d) -> bool:
	f += 1
	var k := f - t0
	match stage:
		0:
			if k == 10:
				body = main.play.body
				mark["water"] = body.water
			if k == 70:
				ok(body.water < float(mark["water"]), "water drains in the heat (%.4f -> %.4f)" % [mark["water"], body.water])
				body.water = 0.1
				var it: Array = main.play.self_items()
				ok(_has(it, "drink"), "DRINK on his own ring when thirsty")
				main.play.press("drink")
				ok(body.water > 0.4 and body.canteen == 2, "drank from the canteen")
				body.food = 0.1
				main.play.press("eat")
				ok(body.food > 0.45, "ate a ration")
				# the creek fills the canteen
				body.canteen = 0
				var cp := _find(Vector2(200, ValleyMap.creek_z(200)), "g", 0.12)
				_put(cp)
			if k == 72:
				ok(_has(main.play.self_items(), "fill"), "FILL CANTEEN standing in the creek")
				main.play.press("fill")
				ok(body.canteen == 3, "canteen full from the creek")
				# roots in the forest
				var fp := _find(ValleyMap.CLEARING, "r", 0.6)
				ok(fp != Vector2.INF, "found forest ground")
				_put(fp)
			if k == 74:
				ok(_has(main.play.self_items(), "forage"), "FORAGE in the forest")
				main.play.press("forage")
				ok(main.play.kit.pack.count("forage") >= 1, "wild roots in the pack")
				ok(not _has(main.play.self_items(), "forage"), "that patch is picked clean")
				# scrap on the debris trail, sold to Kofi
				_put(Vector2(260, -60).lerp(ValleyMap.WRECK - Vector2(48, 14), 0.7))
			if k == 76:
				ok(_has(main.play.self_items(), "scrap"), "GATHER SCRAP on the debris trail")
				main.play.press("scrap")
				ok(main.play.kit.pack.count("scrap") == 1, "a piece of scrap")
				mark["cr"] = main.play.jobs.credits
				var pr: Dictionary = main.play.people.by_id["kofi"]
				ok(_has(main.play.body.trade_items(pr), "sell:scrap:kofi"), "Kofi offers to buy it")
				main.play.press("sell:scrap:kofi")
				ok(main.play.jobs.credits == int(mark["cr"]) + 8, "sold for 8 cr")
				main.play.press("buy:medkit:teodor")
				ok(main.play.jobs.credits == int(mark["cr"]) + 8 - 30 and main.play.kit.pack.count("medkit") == 1, "bought a med kit from Teodor")
				# a rock sample with the multitool's cutter head
				var rp := _find(Vector2(0, 330), "b", 0.6)      # the south ridge (the butte by the cave is gone)
				ok(rp != Vector2.INF, "found bare rock")
				_put(rp)
			if k == 78:
				ok(_has(main.play.self_items(), "sample"), "CHIP A SAMPLE on rock")
				var r: String = main.play.press("sample")
				ok(main.play.kit.working == "sample", "cutting (%s)" % r)
			if k == 240:
				ok(main.play.kit.pack.count("sample") == 1, "sample case filled")
				# an injury and the med kit
				body.damage(0.2, "test", &"leg")
			if k == 242:
				ok(main.cs.health == &"leg" and not main.play.can_run() and main.play.speed_factor() < 0.6, "sprained ankle: limping, no running")
				ok(_has(main.play.self_items(), "heal"), "USE MED KIT offered")
				main.play.press("heal")
				ok(body.injury == &"" and main.play.kit.pack.count("medkit") == 0, "bound up, med kit used")
				# camp out in the open desert
				_put(Vector2(-300, 140))
			if k == 244:
				ok(body.can_camp() and _has(main.play.self_items(), "camp"), "PITCH CAMP out in the open")
				main.play.press("camp")
				main.play.camp.finish_now()              # pitching takes a quarter of a minute now (v3_camp_test)
				ok(main.pieces.chunks.has("camp") and main.play.camp.lamps().size() == 2, "fire ring placed and lit, lantern on its pole")
				var tr = body._tent_rect
				var cp: Vector3 = main.captain.global_position
				ok(tr != null and main.scatter.solids.has(tr) and not (tr as Rect2).grow(0.4).has_point(Vector2(cp.x, cp.z)), "tent is solid and clear of where he stands")
				var cm: Dictionary = {}
				for m in main.play.markers():
					if m["key"] == "camp":
						cm = m
				ok(not cm.is_empty() and cm["items"][0][1] == "sleep", "SLEEP at the camp")
				main.hour = 22.0
				mark["day"] = main.play.day
				body.rest = 0.3
				main.play.press("sleep")
				ok(absf(main.hour - 6.5) < 0.01 and body.rest == 1.0 and main.play.day == int(mark["day"]) + 1, "slept till 06:30 the next day")
				# ship wear: a worn hull, repaired at her ramp
				main.play.kit.brask.parts["hull"] = 0.5
				var rp: Vector3 = main.play.kit.ramp()
				_put(Vector2(rp.x + 2.0, rp.z))
			if k == 246:
				var bm: Dictionary = {}
				for m in main.play.markers():
					if m["key"] == "kit_brask":
						bm = m
				ok(not bm.is_empty() and _has(bm["items"], "repair:hull" if main.sk.systems.is_empty() else "sys:list"), "her repairs at the ramp (the Mule: her SYSTEMS list)")
				ok(_has(bm["items"], "sleep"), "SLEEP ABOARD at the ramp")
				mark["patch"] = main.play.kit.brask.supplies.count("patch")
				var r: String = main.play.press("repair:hull")
				ok(main.play.kit.working == "repair_hull", "repairing (%s)" % r)
			if k == 430:
				ok(float(main.play.kit.brask.parts["hull"]) >= 0.95, "hull plating replaced")
				ok(main.play.kit.brask.supplies.count("patch") == int(mark["patch"]) - 1, "used a hull patch from her shelf")
				# death: thirst, then the bunk
				body.water = 0.0
				body.hp = 0.0005
				mark["hour"] = main.hour
			if k == 446:
				ok(body.dead and body.deaths == 1, "died of thirst")
			if k == 520:
				ok(not body.dead and body.hp > 0.5 and body.water >= 0.58, "woke in the bunk")
				var rp: Vector3 = main.play.kit.ramp()
				ok(main.captain.global_position.distance_to(rp) < 4.0, "stepping out of the Brask's ramp")
				ok(fmod(float(mark["hour"]) + 6.0, 24.0) - main.hour < 0.2, "six hours later")
				# worn engine pods: slower Brask on the next take-off
				main.play.kit.brask.parts["engines"] = 0.4
				main._take_off(true)
			if k == 540:
				var c = main.core
				ok(c != null and c.P.flight_top < main.FLY_TOP * 0.7, "worn engine pods cap her top speed (%.0f)" % (c.P.flight_top if c else -1.0))
				body.water = 0.77
				main.play.save_now()
				mark["parts"] = main.play.kit.brask.parts.duplicate()
				_start({"save": "1"})
				stage = 1
		1:
			if k == 30:
				body = main.play.body
				ok(absf(body.water - 0.77) < 0.02, "water kept in the save")
				ok(not body.camp.is_empty() and main.pieces.chunks.has("camp") and body._tent_rect != null, "camp kept and drawn, tent solid again")
				ok(absf(float(main.play.kit.brask.parts["hull"]) - float(mark["parts"]["hull"])) < 0.01, "ship wear kept")
				main.play.save.wipe()
				print("play_body_test: %d failed" % fails)
				quit(1 if fails > 0 else 0)
	if f > 6000:
		ok(false, "timed out at stage %d" % stage)
		quit(1)
	return false
