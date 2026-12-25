extends SceneTree
## The plan map (pixel/ui/v3_plan.gd, pixel/play/v3_plan_run.gd + v3_plan_preview.gd) at the Scour camp, with real
## touches: open, draw, choose, phases, undo, ready plans, the medic staying back, preview with his signal, EXECUTE, and
## the phases of the live run.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_plan_test.gd [-- shot]
## Sideways: --resolution 852x393. PLAN=push plays Rook's plan at the end instead of Kaia's.
var main
var pm: V3Plan
var f := 0
var fails := 0
var mark := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p

func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = win(p)
	e.pressed = down
	Input.parse_input_event(e)

func move(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = win(p)
	Input.parse_input_event(e)

func tap(p: Vector2) -> void:
	touch(-5, p, true)                       # iPhone fingers can have negative numbers
	touch(-5, p, false)

func draw(pts: Array) -> void:
	touch(-9, pts[0], true)
	for i in range(1, pts.size()):
		for k in 6:
			move(-9, (pts[i - 1] as Vector2).lerp(pts[i], (k + 1) / 6.0))
	touch(-9, pts[-1], false)

func btn(id: String) -> Vector2:
	for b in pm.buttons:
		if b["id"] == id:
			return (b["r"] as Rect2).get_center()
	return Vector2(-999, -999)

func snap(n: String) -> void:
	if OS.get_cmdline_user_args().has("shot"):
		root.get_texture().get_image().save_png("/tmp/plan_%s%s.png" % [n, "" if pm.upright() else "_side"])

## every button whole on the screen, none over another
func tidy_screen(what: String) -> void:
	var bs := pm.buttons.filter(func(b): return not String(b["id"]).begins_with("act:"))
	var bad := []
	for a in bs:
		if not Rect2(Vector2.ZERO, pm.vsize()).encloses(a["r"]):
			bad.append(a["id"] + " off screen")
		for b in bs:
			if a["id"] < b["id"] and (a["r"] as Rect2).grow(-0.5).intersects(b["r"]):
				bad.append(a["id"] + " over " + b["id"])
	ok(bad.is_empty(), "buttons fit: %s %s" % [what, str(bad)])

func _initialize():
	Input.use_accumulated_input = false      # a test sends a whole drag in one frame
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "at": "1165,-130", "move": "stick", "plan": "1"})
	root.add_child(main)

func _process(_d):
	if f > 74 and pm == null:
		print("DONE no map")
		quit(1)
		return true
	f += 1
	if main.get("hud") == null or main.get("play") == null or main.play.get("crew") == null:
		return false
	var cr = main.play.crew
	match f:
		30:
			cr.press("crew_all:come")
			for n in cr.members():
				cr.order(n, "come")
				(cr.node_of(n) as Node3D).global_position = main.captain.global_position + Vector3(cr.SLOT[n], 0, 3)
		70:
			pm = V3Plan.of(main)
			ok(pm == V3Plan.of(main), "one plan map per game")
			ok(pm.open() and pm.is_open, "opens with the squad out")
			ok(not main.hud.visible and root.disable_3d, "the live view rests under it")
		74:
			ok(is_equal_approx(Engine.time_scale, 0.25), "time at a quarter")
			ok(pm.run.people().size() == 5, "five to plan with (%d)" % pm.run.people().size())
			ok(pm.run.foes().size() >= 1, "raiders seen (%s)" % str(pm.run.spotted.keys()))
			tidy_screen("empty sheet")
			snap("open")
			tap(btn("big"))
			_sight()
		76:
			ok(pm.is_open and not pm.run.running, "EXECUTE with nothing drawn does nothing")
			var cv: Array = pm.run.sight.covers()
			ok(cv.size() >= 4, "cover is marked before anything is drawn (%d places)" % cv.size())
			ok(cv.all(func(e): return cr._open(pm.run._v3(pm.run.sight.behind(e["b"])))), "each mark has room to stand behind it")
			ok(pm.run.sight.solids.filter(func(b): return V3PlanSight.usable(b) and b["pos"].distance_to(main.play.combat.CAMP) < 14.0).size() > 0, "the camp's crates count")
			var t0 := Time.get_ticks_usec()
			for i in 100:
				pm.run.sight.covers()
			print("INFO cover marks cost %.3f ms a frame" % ((Time.get_ticks_usec() - t0) / 100000.0))
			snap("covers")
			var a: Vector2 = pm.dots["Kaia"]
			mark["to"] = pm.w2s(main.play.combat.CAMP + ValleyMap.EAST * -16.0)
			draw([a, a.lerp(mark["to"], 0.5) + Vector2(-40, 0), mark["to"]])
		80:
			ok(pm.run.leg_of("Kaia", 0) != null, "a drag from Kaia draws her way")
			ok(not pm.ring.is_empty() and btn("act:watch").x > 0.0, "four choices at its end")
			var bad: Array = pm.run.leg_of("Kaia", 0)["pts"].filter(func(p): return not cr._open(pm.run._v3(p)))
			ok(bad.size() <= 1, "no point of it lies in a rock (%d)" % bad.size())
			snap("ring")
			tap(btn("act:watch"))
		84:
			ok(pm.run.leg_of("Kaia", 0)["act"] == "watch" and pm.ring.is_empty() and pm.sel.is_empty(), "WATCH taken, the pick is cleared")
			tap(btn("face:*"))
		88:
			ok(pm.sel.size() == 4 and not pm.sel.has("Sefu"), "ALL leaves the medic out (%s)" % str(pm.sel.keys()))
			tap(btn("face:*"))
			tap(btn("face:Mira"))
			tap(btn("face:Odile"))
		92:
			ok(pm.sel.size() == 2, "two faces picked")
			var m: Vector2 = pm.w2s(pm.run.you()) + Vector2(-90, 10)
			mark["end"] = pm.w2s(main.play.combat.CAMP + ValleyMap.EAST * 4.0 - ValleyMap.NORTH * 17.0)
			draw([m, m.lerp(mark["end"], 0.6), mark["end"]])
		96:
			ok(pm.run.leg_of("Mira", 0) != null and pm.run.leg_of("Odile", 0) != null, "one line sends both")
			ok(pm.run.from("Mira", 1).distance_to(pm.run.from("Odile", 1)) > 1.5, "side by side, not on top of each other")
			tap(btn("act:cover"))
		100:
			tap(btn("add"))
		130:
			ok(pm.run.phases == 2 and pm.cur == 1, "+ opens phase 2")
			ok((pm.shown["Mira"] as Vector2).distance_to(pm.run.from("Mira", 1)) < 0.5, "everyone stands where phase 1 leaves them")
			tidy_screen("two phases")
			tap(pm.dots["Mira"])
			tap(pm.dots["Mira"])
		134:
			ok(not pm.ring.is_empty(), "a second tap asks for a job right there")
			tap(btn("act:pin"))
		138:
			ok(pm.run.leg_of("Mira", 1)["act"] == "pin" and pm.run.leg_of("Mira", 1)["pts"].size() == 1, "PIN from where Mira stands")
			var o: Vector2 = pm.dots["Odile"]
			draw([o, o.lerp(pm.w2s(main.play.combat.CAMP), 0.4), o.lerp(pm.w2s(main.play.combat.CAMP), 0.6)])
		142:
			tap(btn("act:rush"))
		146:
			snap("drawn")
			ok(pm.run.leg_of("Odile", 1)["act"] == "rush", "Odile goes in in phase 2")
			tap(btn("undo"))
		150:
			ok(pm.run.leg_of("Odile", 1) == null and pm.run.leg_of("Mira", 1) != null, "UNDO takes back the last order only")
			mark["was"] = pm.run.from("Mira", 1)
			tap(btn("phase:0"))
		180:
			ok(pm.cur == 0 and (pm.shown["Mira"] as Vector2).distance_to(pm.run.from("Mira", 0)) < 0.5, "tapping 1 goes back to phase 1")
			var a: Vector2 = pm.dots["Mira"]
			draw([a, a + Vector2(-30, -60), a + Vector2(-50, -120)])
		184:
			tap(btn("act:cover"))
			ok((mark["was"] as Vector2).distance_to(pm.run.leg_of("Mira", 1)["pts"][0]) > 2.0, "changing phase 1 moves where phase 2 starts")
		188:
			mark["raw"] = pm.run.from("Mira", 1)
			tap(pm.mark_at("Mira"))
		190:
			ok(not pm.ring.is_empty() and btn("act:delete").x > 0.0, "tapping the round mark offers other jobs and DELETE")
			snap("change")
			tap(btn("act:watch"))
		192:
			ok(pm.run.leg_of("Mira", 0)["act"] == "watch", "another job")
			tap(pm.mark_at("Mira"))
		194:
			tap(btn("act:delete"))
		196:
			ok(pm.run.leg_of("Mira", 0) == null and pm.run.leg_of("Mira", 1) != null, "DELETE takes that way only")
			tap(btn("undo"))
		198:
			ok(pm.run.leg_of("Mira", 0) != null, "UNDO brings it back")
			var e := pm.mark_at("Mira")
			draw([e, e + Vector2(20, 12), e + Vector2(40, 24)])
		200:
			ok(pm.mark_at("Mira").distance_to(pm.w2s(mark["raw"])) > 25.0 and pm.ring.is_empty(), "dragging the mark moves the end")
			mark["end2"] = pm.run.from("Kaia", 1)
			var pts: Array = pm.run.leg_of("Kaia", 0)["pts"]
			mark["h"] = pts[pts.size() * 2 / 3]
			var h := pm.w2s(mark["h"])
			draw([h, h + Vector2(-10, 0), h + Vector2(-24, 4)])
		202:
			var near := 1e9
			for q in pm.run.leg_of("Kaia", 0)["pts"]:
				near = minf(near, (q as Vector2).distance_to(mark["h"]))
			ok(near > 1.5 and pm.run.from("Kaia", 1).distance_to(mark["end2"]) < 1.0, "dragging the line bends it, the end stays (%.1f m)" % near)
			tap(btn("drop:0"))
		204:
			ok(pm.run.phases == 1 and pm.run.leg_of("Mira", 0)["act"] == "pin", "x removes phase 1, phase 2 moves up")
			ok((pm.run.leg_of("Mira", 0)["pts"][0] as Vector2).distance_to(pm.run.from("Mira", 0)) < 0.1, "... and starts where they stand now")
			tap(btn("over"))
		206:
			ok(pm.run.ways.is_empty() and pm.run.phases == 1, "START OVER clears it")
			tap(btn("undo"))
		208:
			ok(not pm.run.ways.is_empty(), "UNDO brings the plan back")
			tidy_screen("one phase")
			pm.press("over")
		212:
			tap(btn("idea:push"))
		216:
			ok(pm.run.used() == 2 and not pm.run.ways.has("Sefu"), "Rook's plan: two phases, Sefu stays back")
			snap("idea_push")
			tap(btn("undo"))
		246:
			ok(pm.run.ways.is_empty(), "UNDO clears it")
			tap(btn("idea:round"))
		250:
			ok(pm.run.used() == 2 and not pm.run.ways.has("Sefu"), "Kaia's plan: two phases, Sefu stays back")
			if OS.get_environment("PLAN") == "push":
				pm.press("undo")
				pm.press("idea:push")
			mark["sefu"] = pm.run.from("Sefu", 0)
		276:
			tidy_screen("ready plan")
			snap("idea_round")
			tap(btn("play"))
			mark["pv"] = f
	if mark.has("pv") and not mark.has("live"):
		_watch_preview()
	elif mark.has("live"):
		return _watch_live()
	return false

## what the raiders see, and what hides from them
func _sight() -> void:
	var r := pm.run
	var s := r.sight
	var id: String = r.foes().filter(func(i): return s.calm(r.spotted[i]))[0]
	var o: Vector2 = r.spotted[id]["pos"]
	var had := s.blocks
	var bushes := s.bushes
	s.blocks = []
	s.bushes = []
	var at: Vector2 = r.combat().CAMP
	ok(s.sees("t", at, Vector2(1, 0), at + Vector2(10, 0), true), "crouched 10 m in front of him: noticed")
	ok(not s.sees("t", at, Vector2(1, 0), at + Vector2(22, 0), true), "crouched at 22 m: not noticed")
	ok(not s.sees("t", at, Vector2(1, 0), at + Vector2(-8, 0), true), "crouched behind his back: not noticed")
	ok(s.sees("t", at, Vector2(1, 0), at + Vector2(-8, 0), false), "running behind his back: heard")
	s.blocks = [{"pos": at + Vector2(7, 0), "r": 1.2, "h": 1.3, "kind": "rock"}]
	s._fans = {}
	ok(not s.sees("t", at, Vector2(1, 0), at + Vector2(9, 0), true), "crouched behind a low rock: hidden")
	ok(s.sees("t", at, Vector2(1, 0), at + Vector2(14, 0), false), "upright behind a low rock: seen")
	s.blocks[0]["h"] = 2.2
	s._fans = {}
	ok(not s.sees("t", at, Vector2(1, 0), at + Vector2(14, 0), false), "upright behind a tall one: hidden")
	s.blocks = []
	s.bushes = [at + Vector2(10, 0)]
	s._fans = {}
	ok(not s.sees("t", at, Vector2(1, 0), at + Vector2(10, 0), true), "crouched in brush: hidden")
	s.blocks = had
	s.bushes = bushes
	s._fans = {}
	print("INFO %d solids, %d bushes on the map" % [had.size(), bushes.size()])
	# a way straight at them is red, gets them spotted, and the sheet is clean again afterwards
	r.order(["Mira"], 0, [r.from("Mira", 0).lerp(o, 0.5), o + (r.from("Mira", 0) - o).normalized() * 5.0], "cover")
	ok(true in pm._in_view("Mira", r.leg_of("Mira", 0)), "a way straight at them turns red")
	var q := V3PlanPreview.new(r)
	while not q.ended and q._t < 60.0:
		q.step(0.05)
	ok(q.caught.get("who", "") == "Mira", "the preview says who gets spotted (%s)" % str(q.caught))
	r.undo()
	# the ready plans stay unseen for as long as he waits with his signal
	for idea in ["round", "push"]:
		r.pitch(idea)
		var t := 0.0
		q = V3PlanPreview.new(r)
		while q.caught.is_empty() and q._t < 90.0 and not q.ended:
			q.step(0.05)
			t += 0.05
		ok(q.caught.is_empty(), "%s: nobody noticed while they wait 90 s (%s)" % [idea, str(q.caught) + " %.0f" % t])
		var ends := []
		for wait in [0, 8, 16, 24, 32, 40]:
			q = V3PlanPreview.new(r)
			while not q.phase_done():
				q.step(0.05)
			for k in wait * 20:
				q.step(0.05)
			q.next()
			while not q.ended:
				q.step(0.05)
			ends.append(q.verdict())
		print("INFO %s, signal after 0 to 40 s: %s" % [idea, str(ends)])
		r.undo()
	pm._place(true)


func _watch_preview() -> void:
	var p: V3PlanPreview = pm.preview
	var k: int = f - mark["pv"]
	if k == 4:
		ok(p != null and p.phase == 0, "PREVIEW starts with phase 1")
		ok(not main.play.combat.fought, "nothing real happens")
	if k == 60:
		tidy_screen("preview")
		snap("preview1")
	if p == null or k < 10 or mark.has("pv_t") and f < mark["pv_t"]:
		return
	if not mark.has("sig") and p.phase_done():
		ok(p.next_phase() == 2 and not p.ended, "it waits for his signal after phase 1 (%.1f s)" % p._t)
		ok(p.shots.is_empty() and not p.hot(), "nobody was noticed on the way in")
		snap("preview2")
		mark["sig"] = f
		mark["pv_t"] = f + 10
		tap(btn("big"))
	elif mark.has("sig") and not mark.has("fight") and f == mark["sig"] + 60:
		mark["fight"] = true
		ok(p.phase == 1, "his signal starts phase 2")
		snap("preview3")
	elif mark.has("fight") and p.ended:
		print("INFO preview: %s after %.1f s, hp %s" % [p.verdict(), p._t, str(p.crew.keys().map(func(n): return "%s %.2f" % [n, p.crew[n]["hp"]]))])
		ok(p.over == 1, "the crew thinks it works")
		ok((p.crew["Sefu"]["pos"] as Vector2).distance_to(pm.run.from("Sefu", 0)) < 0.1, "Sefu stayed back")
		# the same plan plays the same way every time
		var q := V3PlanPreview.new(pm.run)
		var t0 := Time.get_ticks_usec()
		while not q.ended and q._t < 200.0:
			q.step(0.05)
			if q.phase_done():
				q.next()
		print("INFO preview costs %.2f ms per second played" % ((Time.get_ticks_usec() - t0) / 1000.0 / q._t))
		ok(q.verdict() == p.verdict(), "played again it ends the same (%s)" % q.verdict())
		snap("preview4")
		mark["pv_t"] = f + 5
		mark["live"] = f + 2
		tap(btn("big"))
	elif k > 30 * 120:
		ok(false, "the preview never ended: phase %d done=%s" % [p.phase, p.phase_done()])
		quit(1)

func _watch_live() -> bool:
	var k: int = f - mark["live"]
	var r := pm.run
	var cb = main.play.combat
	if k == 2:
		ok(not pm.is_open and main.hud.visible and not root.disable_3d, "EXECUTE closes the map, the live view is back")
		ok(is_equal_approx(Engine.time_scale, 1.0) and not main.hud.squad.cmd, "at full speed, not in Command")
		ok(r.running and cb.get("plan") == r, "the plan runs, the squad's fight rules have it")
		ok(r.next_phase() == 2 and not r.phase_done(), "the phase button would say PHASE 2")
		ok(r.act("Sefu") == "" and r.goal("Sefu") == null, "the plan leaves Sefu alone")
		ok(not r.may_fire("Mira"), "nobody fires on the way in")
	if "plan" not in cb:
		if k == 6:
			print("INFO V3Combat has no plan hook in this branch yet: the live walk is not tested")
			print("DONE fails=%d" % fails)
			quit(fails)
		return false
	if not mark.has("p2") and k > 6 and (r.phase_done() or r.fighting()):
		mark["p2"] = f
		ok(r.phase_done(), "all in place after %.1f s, unseen" % (k / 30.0))
		snap("live1")
		r.next()
		ok(r.phase == 1 and r.next_phase() == 0, "his signal starts phase 2, the last one")
	if mark.has("p2") and f == mark["p2"] + 90:
		snap("live2")
	if mark.has("p2") and (cb.alive().is_empty() or f > mark["p2"] + 30 * 60) or k > 30 * 120:
		ok(mark.has("p2"), "phase 1 was finished")
		print("INFO live: left %d, hits %s, down %s" % [cb.alive().size(), str(cb.crew_hits), str(cb.crew_down.keys())])
		ok(cb.fought, "the plan starts the fight")
		snap("live3")
		print("DONE fails=%d" % fails)
		quit(fails)
	return false
