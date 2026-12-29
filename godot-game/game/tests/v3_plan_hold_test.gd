extends SceneTree
## People the plan map has sent stay where he sent them till his next signal (Grigor 12-25 17:36Z: "the squad mate should
## be going and holding their spot at the assigned spot for the phase and wait there for next phase. They seem to get to
## a spot and wander around"). A drawn plan of three phases runs live with a long wait after each: first with a calm camp,
## then with the fight on, someone hurt, and the captain walking off.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_plan_hold_test.gd
const WAIT := 30 * 14
const OFF := 0.9                     # m: this near to the drawn spot is on it
var main
var run: V3PlanRun
var f := 0
var fails := 0
var ends := []                       # per phase: name -> the drawn spot
var since := 0                       # the frame everyone was in place
var worst := {}
var home_off := 0.0                  # how far Sefu got from the captain


func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "at": "1165,-130", "move": "stick"})
	root.add_child(main)


func _plan() -> void:
	var cb = main.play.combat
	run = V3Plan.of(main).run
	run.gather()
	var home: Vector2 = run.you()
	var fore: Vector2 = (cb.CAMP - home).normalized()
	var side := fore.orthogonal()
	var far: float = home.distance_to(cb.CAMP)
	# phase 1 well short of them, phase 2 a little nearer, phase 3 in shooting distance; COVER again and again on purpose
	var who := ["Rook", "Kaia", "Mira", "Odile"]
	for k in 3:
		for i in who.size():
			if k == 1 and who[i] == "Odile":
				continue                      # nothing for Odile in phase 2: stays where phase 1 ended
			var p: Vector2 = cb.CAMP - fore * [far * 0.62, far * 0.48, 15.0][k] + side * (i - 1.5) * [11.0, 13.0, 6.0][k]
			var a := run.from(who[i], k)
			run.order([who[i]], k, [a.lerp(p, 0.5), p], ["cover", "cover", ["pin", "cover", "cover", "rush"][i]][k])
		if k < 2:
			run.phases = k + 2
	for k in 3:
		var e := {}
		for n in who:
			e[n] = run.from(n, k + 1)
		ends.append(e)
	ok(run.execute(), "the plan runs")


func _process(_d) -> bool:
	f += 1
	if main.get("hud") == null or main.get("play") == null or main.play.get("crew") == null:
		return false
	var cr = main.play.crew
	var cb = main.play.combat
	if f == 30:
		cr.press("crew_all:come")
		for n in cr.members():
			cr.order(n, "come")
			(cr.node_of(n) as Node3D).global_position = main.captain.global_position + Vector3(cr.SLOT[n], 0, 3)
	if f == 70:
		cb._rng.seed = 3
		_plan()
	if f <= 72:
		return false
	if not run.running:
		ok(false, "the plan ended by itself in phase %d" % (ends.size() - run.next_phase()))
		return _done()
	if since == 0:
		if run.phase_done():
			since = f
			worst = {}
			print("INFO phase %d in place" % (run.phase + 1))
		elif f > 30 * 400:
			ok(false, "never in place in phase %d" % (run.phase + 1))
			return _done()
		return false
	var k := f - since
	if run.phase == 1 and k == 60:            # the fight starts while they wait, and someone has been hit
		for r in cb.raiders:
			r["state"] = "alert"
		cb.crew_hits["Rook"] = 1
	if run.phase == 0 and k == 60:
		cb.crew_hits["Kaia"] = 1              # hurt with no fight on: nobody leaves their spot to patch
	if k > 45:
		for n in ends[run.phase]:
			if cb.crew_down.has(n) or not run._in.has(n):
				continue
			worst[n] = maxf(worst.get(n, 0.0), run.at(n).distance_to(ends[run.phase][n]))
		home_off = maxf(home_off, run.at("Sefu").distance_to(run.you()))
	if k < WAIT:
		return false
	var far := worst.keys().filter(func(n): return worst[n] > OFF)
	if run.phase == 2:
		far.erase("Odile")                    # RUSH in the last phase goes on till it's over
	ok(far.is_empty(), "phase %d%s: all on their drawn spot for %d s (furthest off: %s)" % [run.phase + 1, " in the fight" if run.phase > 0 else "", WAIT / 30, str(worst)])
	ok(worst.size() >= (4 if run.phase == 0 else 2), "phase %d: %d still in the plan" % [run.phase + 1, worst.size()])
	ok(home_off < 9.0, "phase %d: Sefu stays by the captain (%.1f m)" % [run.phase + 1, home_off])
	if run.next_phase() == 0:
		return _done()
	since = 0
	run.next()
	return false


func _done() -> bool:
	print("DONE fails=%d" % fails)
	quit(fails)
	return true
