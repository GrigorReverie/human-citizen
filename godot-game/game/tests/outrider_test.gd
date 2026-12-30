extends SceneTree
## The Outrider (pixel/rover/outrider.gd), step 1 (Grigor 12-30): two sticks, the turret's three tools, the squad and the
## captain by the rear ramp. "Just make sure the ramp lowers after the body has lowered."
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/outrider_test.gd
var main
var rv
var f := 0
var fails := 0
var step := 0
var t := 0
var bad_order := 0          # frames the ramp moved with the body still up
var slid := 0.0             # metres rolled with the ramp down
var hidden_jump := 0        # somebody shown who was not on the ramp or the land
var was := {}
var p_was := Vector3.ZERO
var ramp_was := 0.0
var note := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "16.5", "time_run": "0", "at": "-64,66", "rover_at": "-70,58", "rover_h": "2.6"})
	root.add_child(main)

func next() -> void:
	step += 1
	t = 0

func inside() -> int:
	return rv.crew.values().filter(func(c): return c["state"] == "in").size()

func watch() -> void:
	if rv.ramp > 0.0 and rv.low < 0.999:
		bad_order += 1
	if rv.ramp > 0.02:
		slid += Vector2(rv.position.x - p_was.x, rv.position.z - p_was.z).length()
	for n in rv.crew:
		var nd: Node3D = rv.crew[n]["node"]
		if nd.visible and was.has(n) and was[n][1] and nd.global_position.distance_to(was[n][0]) > 0.6:
			hidden_jump += 1
		if nd.visible and was.has(n) and not was[n][1] and rv.ramp < 0.99:
			hidden_jump += 1
		was[n] = [nd.global_position, nd.visible]
	p_was = rv.position

func _process(_d) -> bool:
	f += 1
	RenderingServer.render_loop_enabled = f < 3      # nothing here looks at the picture (needs --fixed-fps)
	if f < 40:
		return false
	rv = main.rover
	t += 1
	if t == 1 and step == 0:
		p_was = rv.position
	watch()
	match step:
		0:
			if t == 1:
				ok(rv.low >= 1.0, "nobody aboard at the start: low")
				ok(rv is OutriderRover and rv.title == "Outrider", "the Outrider stands in the valley")
				rv.mount_up()
				main.board_rover(true)
			if inside() == 5 and rv.aboard:
				ok(true, "everyone up the ramp (%.1f s)" % (t / 30.0))
				ok(t < 30 * 20, "and it takes under 20 s")
				next()
			elif t > 900:
				ok(false, "everyone up the ramp: %d in, captain %s" % [inside(), rv.aboard])
				next()
		1:
			if t == 1:
				main._stick_id = 99
				main._stick = Vector2(-1, 0.3)       # he pushes at once: she waits for the ramp and the body
			if rv.ramp <= 0.0 and rv.low < 0.5 and not note.has("up"):
				note["up"] = t
			if t == 240:
				ok(note.has("up") and absf(rv.speed) > 3.0, "ramp shut, body up, then she pulls away (%.1f m/s)" % rv.speed)
				ok(slid < 0.05, "never rolled with the ramp down (%.2f m)" % slid)
				main.hud._start_hstick(77, main.hud.vsize() * Vector2(0.74, 0.75))
				main.hud.hold_hstick(Vector2(1, 0))
				note["h"] = rv.heading
			if t in [245, 260, 275, 290]:
				print("   v %.1f at %s h %.2f" % [rv.speed, rv.position, rv.heading])
			if t == 300:
				var r := Vector2(main.rig.camera.global_basis.x.x, main.rig.camera.global_basis.x.z).normalized()
				ok(Vector2(cos(rv.aim), -sin(rv.aim)).dot(r) > 0.98, "right stick: the turret points right on the screen")
				ok(absf(rv.speed) > 3.0, "and she still drives with the left")
				var n0: int = main.play.combat.shots.size()
				rv.fire()
				note["n0"] = n0
			if t == 306:
				ok(main.play.combat.shots.size() > note["n0"], "FIRE shoots")
				main.hud.hold_hstick(Vector2.ZERO)
				note["rounds"] = main.play.combat.shots.size()
			if t == 345:
				var before: int = main.play.combat.shots.size()
				ok(before == 0, "letting go of the stick fires nothing (%d in the air)" % before)
				rv.next_tool()
				ok(rv.tool == "scan" and rv.fire_label() == "Scan", "next tool: scanner")
				rv.fire()
			if t == 350:
				ok(rv._ping_t >= 0.0, "SCAN pings")
				rv.next_tool()
				ok(rv.light_on, "next tool: the light, on")
				# the ring keeps off every button, wherever on the right his thumb lands
				var hud = main.hud
				var worst := ""
				for gx in 6:
					for gy in 12:
						hud._start_hstick(77, hud.vsize() * Vector2(0.55 + 0.08 * gx, 0.3 + 0.06 * gy))
						var tr := Rect2()
						for e in hud.footprints():
							if e[0] == "turret_stick":
								tr = e[1]
						for e in hud.footprints():
							if e[0] != "turret_stick" and tr.intersects(e[1]):
								worst = "%s at %d,%d" % [e[0], gx, gy]
						if tr.size == Vector2.ZERO or tr.end.x > hud.vsize().x or tr.position.y < 0.0:
							worst = "off the screen at %d,%d" % [gx, gy]
				ok(worst == "" and hud.footprints().size() > 4, "the turret's ring never lies on a button (%s)" % worst)
				hud._end_hstick()
				rv.fire()
				ok(not rv.light_on, "the button turns it off")
				main._stick = Vector2.ZERO
			if t > 360 and absf(rv.speed) < 0.1:
				next()
				step = 10
		10:                                         # his own Lower button (NOTE 12-30): she stays as he sets her
			if t == 1:
				ok(main._rover_ring().any(func(a): return a["id"] == "r_low" and a["label"] == "Lower"), "Lower in her ring aboard")
				note["tall"] = (rv.sprite as OutriderSprite).ride().x
				main.ui_press("r_low")
			if t == 70:
				note["down"] = note["tall"] - (rv.sprite as OutriderSprite).ride().x
				ok(note["down"] > 0.95 and rv.low >= 1.0 and absf((rv.sprite as OutriderSprite).ride().y) < 0.001, "the body comes down %.2f m, level: the boarding height" % note["down"])
				ok(rv.ramp <= 0.0, "and the ramp stays shut")
				ok(main._rover_ring().any(func(a): return a["id"] == "r_low" and a["label"] == "Raise"), "the button now says Raise")
			if t >= 70 and t < 280:                  # the stick kept square to her nose: a full circle's worth of lock
				var c: Camera3D = main.rig.camera
				var w := Vector3(cos(rv.heading + 1.2), 0, -sin(rv.heading + 1.2))
				var rt := Vector3(c.global_basis.x.x, 0, c.global_basis.x.z).normalized()
				var up := Vector3(-c.global_basis.z.x, 0, -c.global_basis.z.z).normalized()
				main._stick = Vector2(w.dot(rt), w.dot(up)).normalized()
				note["v"] = maxf(note.get("v", 0.0), absf(rv.speed))
				if t == 200:
					note["h0"] = rv.heading
					note["d"] = 0.0
				if t > 200:
					note["d"] += absf(rv.speed) / 30.0
			if t == 279:
				var turn: float = note["d"] / maxf(absf(rv.heading - note["h0"]), 0.001)
				ok(note["v"] > 2.0 and note["v"] < 3.7, "low she is slow (%.1f m/s at most)" % note["v"])
				ok(turn > 11.0 and turn < 20.0, "and turns wide (%.1f m, 6.4 standing tall)" % turn)
				main._stick = Vector2.ZERO
			if t > 330 and absf(rv.speed) < 0.1:
				ok(rv.low >= 1.0, "standing still she stays low")
				next()
				step = 2
		2:
			if t == 1:
				note["at"] = rv.position
				rv.dismount()
				main.leave_rover()
			if t == 420:
				var ring := 0
				for n in rv.crew:
					var q: Vector3 = rv.crew[n]["node"].global_position
					var d := Vector2(q.x - rv.position.x, q.z - rv.position.z).length()
					if absf(d - V3Crew.ROVER_RING) < 1.6 and rv.crew[n]["node"].visible:
						ring += 1
				ok(inside() == 0 and not rv.aboard, "everyone out")
				ok(ring >= 4, "in a ring of about 10 m (%d of 5)" % ring)
				ok(rv.ramp > 0.99, "parked and empty she stays open")
				ok(rv.blocks(rv.to_global(Vector3(-4.2, 0, 0))) and rv.blocks(rv.to_global(Vector3(0, 0, 1.0))), "ramp and body are solid")
				next()
		3:
			if t == 1:
				rv.mount_up(["Kaia"])
			if rv.crew["Kaia"]["state"] == "in" and not note.has("k"):
				note["k"] = t
			if t == 480:
				ok(inside() == 1 and rv.crew["Kaia"]["state"] == "in", "one mate only gets in (%d in)" % inside())
				rv.dismount()
			if t == 780:
				ok(inside() == 0 and rv.crew["Kaia"]["node"].visible, "and only Kaia gets out")
				next()
				step = 11
		11:                                         # the ramp's own button (12-30 "get to the back and press a button")
			var act := func(id: String):
				for a in main.ui_actions():
					if a["id"] == id:
						return a
				return {}
			if t == 1:
				var side: Vector3 = rv.to_global(Vector3(1.0, 0, 3.4))
				main.captain.position = Vector3(side.x, main.ground.height_at(side.x, side.z), side.z)
			if t == 3:
				ok(act.call("r_ramp").get("label", "") == "Close ramp" and act.call("r_drive").get("label", "") == "Get in", "ramp down: Get in, and Close ramp")
				main.ui_press("r_ramp")
			if t == 60:
				ok(rv.ramp <= 0.0 and rv.low >= 1.0, "it shuts and stays shut, and she stays low")
				var a: Dictionary = act.call("r_ramp")
				ok(a.get("label", "") == "To the ramp" and a.get("main", false), "by her side the big button is To the ramp")
				main.ui_press("r_ramp")
			if t == 270:
				var a: Dictionary = act.call("r_ramp")
				ok(not main.auto_busy() and rv.at_back(main.captain.position) and rv.ramp <= 0.0, "it walks him round to the back, the ramp still shut")
				ok(a.get("label", "") == "Open ramp" and a.get("main", false), "there the big button is Open ramp")
				var under: Vector3 = rv.to_global(Vector3(-4.2, 0, 0.3))
				main.captain.position = Vector3(under.x, main.ground.height_at(under.x, under.z), under.z)
				main.ui_press("r_ramp")
			if t == 360:
				var l: Vector3 = rv.to_local(main.captain.position)
				ok(rv.ramp >= 1.0 and l.x < -4.85, "it opens it, a step back first so it never lands on him (%.1f)" % l.x)
			if t == 480:
				ok(rv.ramp >= 1.0, "and it stays open")
				next()
				step = 4
		4:
			if t == 1:                              # he walks off; Rook goes and brings her
				main.captain.position = rv.position + Vector3(-34, 0, 4)
				main.captain.position.y = main.ground.height_at(main.captain.position.x, main.captain.position.z)
				note["said"] = main.play.roles.fetch_rover()
			if rv.crew["Rook"]["state"] == "in" and rv.ramp > 0.0:
				note["ramp"] = true
			if t % 150 == 0:
				print("   ", t, " ", main.play.roles.task, " ", rv.crew["Rook"]["state"], " at ", rv.crew["Rook"]["node"].position, " rover ", rv.position, " v %.1f low %.2f ramp %.2f auto " % [rv.speed, rv.low, rv.ramp], rv.auto_to)
			var near := Vector2(rv.position.x - main.captain.position.x, rv.position.z - main.captain.position.z).length() < 14.0
			if near and rv.auto_to == null and absf(rv.speed) < 0.2 or t > 1500:
				ok(near and rv.seats[0] == "Rook" and note.has("ramp"), "Rook gets in by the ramp and brings her (%.0f s) %s" % [t / 30.0, note["said"]])
				next()
		5:
			if t == 1:
				ok(rv.stay_low and rv.low >= 1.0, "in, out and in again: still as low as he set her")
				rv.set_low(false)
			if t == 70:
				ok(rv.low >= 1.0, "nobody driving: low, whatever the button says")
				rv.get_in(true)
			if t < 150:
				return false
			ok(absf((rv.sprite as OutriderSprite).ride().x - note["tall"]) < 0.02, "him at the wheel and Raise: she stands tall again")
			ok(bad_order == 0, "the ramp never moved with the body up (%d frames)" % bad_order)
			ok(slid < 0.05, "never rolled with the ramp down (%.2f m)" % slid)
			ok(hidden_jump == 0, "nobody jumped or popped up (%d)" % hidden_jump)
			print("RESULT fails=%d" % fails)
			quit()
	return false
