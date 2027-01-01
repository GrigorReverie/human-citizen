extends SceneTree
## The testing menu (12-31): the switch on YOU, the wrench, every row by a real tap, and his real game kept and given back.
## Needs its own user folder. Three parts that can run side by side: part=a (you, world, rep), b (events, ships), c (jumps, back). shots=<folder> keeps stills.
## XDG_DATA_HOME=/tmp/tst xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . \
##   -s res://tests/v3_testing_test.gd [-- shots=/tmp/s dpr=3]     (852x393 = sideways)
var main
var hud
var play
var bad := 0
var no := 0
var o := {"save": "1", "wx": "0", "welcome": "0", "fleet": "1", "squad": "all", "time_run": "0"}

func ok(c: bool, t: String) -> void:
	print("  ok   " if c else "  FAIL ", t)
	bad += 0 if c else 1

func wait(n: int) -> void:
	for i in n:
		await process_frame

func shot(t: String) -> void:
	no += 1
	if not o.has("shots"):
		return
	RenderingServer.render_loop_enabled = true
	await wait(20)
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [o["shots"], no, t])
	RenderingServer.render_loop_enabled = false

func finger(p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 3
	e.position = root.get_final_transform() * p
	e.pressed = down
	Input.parse_input_event(e)

func tap(p: Vector2) -> void:
	finger(p, true)
	await wait(1)
	finger(p, false)
	await wait(3)

func menu() -> void:
	if not hud.tester.open:
		for b in hud._buttons:
			if b["id"] == "test":
				await tap(b["c"])
				break
	ok(hud.tester.open, "the wrench opens the menu") if not hud.tester.open else null

## tap one thing in the menu
func pick(tab: String, id: String) -> void:
	await menu()
	if hud.tester.tab != tab:
		await tap(hud.tester.spot("tab:" + tab))
	var p: Vector2 = hud.tester.spot(id)
	if p.x < 0.0:
		ok(false, "%s is in the menu" % id)
		return
	await tap(p)

func him() -> Vector2:
	return Vector2(main.captain.position.x, main.captain.position.z)

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			o[kv[0]] = kv[1]
	for p in [PlaySave.PATH, PlaySave.TMP, PlaySave.BEFORE, PlaySave.COPY, V3Testing.FLAGS]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	run()

func start() -> void:
	if current_scene == null:
		main = load("res://pixel/pixel_valley.tscn").instantiate()
		main.set_meta("opts", o)
		root.add_child(main)
		current_scene = main
	await wait(60)
	main = current_scene
	hud = main.hud
	play = main.play

func run() -> void:
	RenderingServer.render_loop_enabled = false
	await start()
	var tt: V3Testing = play.testing
	var credits: int = play.jobs.credits
	var home := him()
	ok(not tt.on and not hud._buttons.any(func(b): return b["id"] == "test"), "off at first: no wrench")
	# the switch
	hud.device.open("you")
	await wait(20)
	hud.device._scroll["you"] = 9999.0
	await shot("you_off")
	main.ui_device_press("w_test")
	await wait(3)
	ok(tt.on and play.save.has_copy(), "on, and his game is put aside (%s)" % tt.kept_line())
	await shot("you_on")
	hud.device.close()
	await wait(20)
	ok(hud._buttons.any(func(b): return b["id"] == "test"), "the wrench is there")
	await shot("wrench")
	var part: String = o.get("part", "abc")
	if part.contains("a"):
		await part_a(tt, credits)
	if part.contains("b"):
		await part_b(tt, home)
	if part.contains("c"):
		await part_c(credits, home)
	print("v3_testing_test: %d failed" % bad)
	quit(1 if bad else 0)

func part_a(tt: V3Testing, credits: int) -> void:
	# nothing on top of the wrench
	var wr := Rect2()
	for f in hud.footprints():
		if f[0] == "test":
			wr = f[1]
	for f in hud.footprints():
		if f[0] != "test" and (f[1] as Rect2).intersects(wr):
			ok(false, "%s lies on the wrench" % f[0])
	for t in V3Testing.TABS:
		await menu()
		await tap(hud.tester.spot("tab:" + t[0]))
		ok(hud.tester.tab == t[0] and hud.tester._rows.size() > 2, "%s: %d rows" % [t[2], hud.tester._rows.size()])
		await shot("menu_" + t[0])
	# You
	await pick("you", "cr:1000")
	ok(play.jobs.credits == credits + 1000, "+1,000 credits")
	play.body.hp = 0.3
	play.body.water = 0.1
	await pick("you", "well")
	ok(play.body.hp == 1.0 and play.body.water > 0.99, "fit and fed")
	await pick("you", "safe")
	play.body.damage(0.9, "a test")
	ok(tt.safe and play.body.hp == 1.0, "nothing hurts him")
	await pick("you", "safe")
	play.body.damage(0.3, "a test")
	ok(not tt.safe and play.body.hp < 1.0, "and hurts again when off")
	var k: String = V3Story.START.keys()[0]
	var l0: int = play.story.lvl[k]
	await pick("you", "skill:%s:%d" % [k, 1 if l0 < 4 else -1])
	ok(play.story.lvl[k] != l0, "a skill moves (%s %d to %d)" % [k, l0, play.story.lvl[k]])
	var it := "medkit" if Items.TABLE.has("medkit") else String(Items.TABLE.keys()[0])
	var n0: int = play.kit.pack.count(it)
	await pick("you", "item:" + it)
	ok(play.kit.pack.count(it) == n0 + 1, "%s in the pack" % it)
	# World
	await pick("world", "hour:22.0")
	ok(absf(main.hour - 22.0) < 0.1, "night")
	await pick("world", "sky:rain")
	await wait(10)
	ok(tt._sky() == "rain", "rain (%s)" % tt._sky())
	await shot("rain_night")
	await pick("world", "sky:off")
	await pick("world", "hour:12.5")
	main.time_run = true
	await pick("world", "clock:0.0")
	var h0: float = main.hour
	await wait(30)
	ok(main.hour == h0, "time stands still")
	await pick("world", "clock:20.0")
	await wait(30)
	ok(main.hour > h0 + 0.1, "time runs (%.2f)" % (main.hour - h0))
	await pick("world", "clock:1.0")
	main.time_run = false
	await pick("world", "hour:12.5")
	await pick("world", "reveal")
	ok(play.world.known.size() == play.world.PLACES.size(), "the whole map is known")
	await pick("world", "readout")
	await pick("world", "readout")
	await pick("world", "speed")
	ok(main.has_node("SpeedCheck") and not hud.tester.open, "the speed check runs, the menu is out of its way")
	var sc = main.get_node_or_null("SpeedCheck")
	var said := [""]
	if sc != null:
		sc.done = func(t): said[0] = t
		var got: Dictionary = sc.got
		for i in 20000:
			if said[0] != "":
				break
			await process_frame
		ok(got.size() >= SpeedCheck.PARTS.size(), "every part was timed: %s" % str(got))
		await wait(2)
		ok(main.ground.near.layers == 1 and main.grass.layers == 1 and not main.has_node("SpeedCheck"), "and the picture is whole again: " + said[0])
		RenderingServer.render_loop_enabled = false
	# Rep
	var s0: float = play.jobs.standing
	await pick("rep", "town:halden:1")
	ok(play.jobs.standing > s0, "Halden thinks better of him")
	var fc: String = V3Factions.table().keys()[0]
	var r0: float = play.factions.rep(fc)
	await pick("rep", "rep:%s:-1" % fc)
	ok(play.factions.rep(fc) < r0, "%s think less of him" % fc)

func part_b(tt: V3Testing, home: Vector2) -> void:
	# out in the land
	var spots: Array = main.jump_spots()
	var road := -1
	for i in spots.size():
		if spots[i]["id"] == "tarrow_mill":
			road = i
	if road < 0:
		for i in spots.size():
			if spots[i]["group"] == "Round the valley":
				road = i
				break
	await pick("make", "meet:ride")
	ok(not play.encounters.cur.is_empty(), "somebody broke down (%s)" % hud._toast)
	await shot("breakdown")
	await pick("go", "jump:%d" % road)
	ok(not hud.tester.open, "the menu makes way for the jump")
	await gone()
	ok(him().distance_to(home) > 500.0, "at %s, %.0f m away" % [spots[road]["name"], him().distance_to(home)])
	await shot("jumped")
	await pick("make", "raiders")
	await wait(20)
	var d := V3Combat.CAMP.distance_to(him())
	ok(d > 80.0 and d < 200.0 and play.combat.alive().size() > 0, "a Scour camp %.0f m off, %d up (%s)" % [d, play.combat.alive().size(), hud._toast])
	await shot("raiders")
	await pick("make", "raiders_home")
	ok(V3Combat.CAMP == V3Combat.HOME, "and back at the wreck")
	await pick("make", "meet:open")
	ok(not play.encounters.cur.is_empty(), "a stranger (%s)" % hud._toast)
	await wait(20)
	await pick("make", "job")
	ok(not play.jobs.active.is_empty(), "a job: %s" % play.jobs.active.get("title", hud._toast))
	await pick("make", "drop")
	ok(play.jobs.active.is_empty(), "dropped")
	await pick("make", "board")
	# ships
	for i in 2:
		var kd: ShipKind = tt._kinds()[1] if i == 0 and tt._kinds().size() > 1 else tt._kinds()[0]
		await pick("ships", "ship:" + kd.id)
		await wait(10)
		# (she who stands nearest is the one in use)
		var i2: int = main.fleet.index(kd.id)
		var sp: Vector3 = main._ship_at if i2 < 0 else main.fleet.others[i2]["at"]
		var away := Vector2(sp.x, sp.z).distance_to(him())
		ok(away < 170.0, "%s is here, %.0f m (%s)" % [kd.title, away, hud._toast])
		ok(main.in_ship(main.captain.position) == "" and not main._trapped(main.captain.position), "and not on top of him")
	await shot("ship_here")
	main.rover.position += Vector3(600, 0, 0)
	await pick("ships", "rover")
	ok(Vector2(main.rover.position.x, main.rover.position.z).distance_to(him()) < 60.0, "the rover too (%s)" % hud._toast)
	await pick("ships", "low")
	ok(play.kit.brask.fuel < 0.1, "nearly empty")
	await pick("ships", "fuel")
	ok(play.kit.brask.fuel == 1.0, "full")
	await pick("ships", "worn")
	await pick("ships", "fix")
	await pick("ships", "squad")
	await wait(20)
	var far := 0
	for n in play.crew.members():
		var q: Vector3 = play.crew.node_of(n).global_position
		far += 1 if Vector2(q.x, q.z).distance_to(him()) > 12.0 else 0
	ok(play.crew.members().size() >= 4 and far == 0, "the away team is beside him (%d, %d far)" % [play.crew.members().size(), far])
	await pick("ships", "squad_up")
	await shot("squad")

func part_c(credits: int, home: Vector2) -> void:
	play.jobs.credits += 500
	var dune := -1
	var spots: Array = main.jump_spots()
	for i in spots.size():
		if spots[i]["group"] == "Lands" and dune < 0:
			dune = i
	# out to another land by the map's Jump here
	play.world.waypoint = home + Vector2(4000, 2500)      # (dry land; from where part b leaves him it can be open water)
	hud.device._set_waypoint(play.world.waypoint, "Waypoint")
	hud.tester.hide_it()                 # (the last pick left it up, over the map)
	hud.device.open("map")
	await wait(30)
	await shot("map_jump")
	var was := him()
	for b in hud.device._map_buttons():
		if b[0] == "jump":
			await tap(b[1].get_center())
	await gone()
	ok(him().distance_to(was) > 2000.0 and not hud.device.is_open(), "Jump here on the map (%.0f m)" % him().distance_to(was))
	await pick("go", "jump:%d" % dune)
	await gone()
	await shot("land")
	# closing: outside, the X, a drag that doesn't press
	await menu()
	await tap(Vector2(30, hud.vsize().y * 0.3) if not hud.tester.wide() else Vector2(60, 200))
	ok(not hud.tester.open, "a tap beside it closes it")
	await pick("you", "well")
	hud.tester.scroll = 0.0
	var lr: Rect2 = hud.tester.list_rect()
	finger(lr.get_center(), true)
	for i in 8:
		var e := InputEventScreenDrag.new()
		e.index = 3
		e.position = root.get_final_transform() * (lr.get_center() - Vector2(0, 12.0 * i))
		Input.parse_input_event(e)
		await wait(1)
	finger(lr.get_center() - Vector2(0, 90), false)
	await wait(2)
	ok(hud.tester.scroll > 40.0, "a drag scrolls it (%.0f)" % hud.tester.scroll)
	await tap(hud.tester._close_rect().get_center())
	ok(not hud.tester.open, "the X closes it")
	# his real game
	play.save_now()
	ok(play.jobs.credits != credits, "the test game has other credits")
	await pick("world", "back")
	ok(play.save.has_copy() and hud.tester.open, "Back asks first (%s)" % hud._toast)
	await shot("back_asks")
	await pick("world", "back")
	await wait(20)
	await start()
	ok(play.jobs.credits == credits and him().distance_to(home) < 6.0, "his game is back: %d credits, %.1f m from where he stood" % [play.jobs.credits, him().distance_to(home)])
	ok(not play.testing.on and not play.save.has_copy(), "testing is off, no copy left")

func gone() -> void:
	for i in 400:
		await process_frame
		if main.jumper != null and not main.jumper.busy:
			break
	await wait(10)
