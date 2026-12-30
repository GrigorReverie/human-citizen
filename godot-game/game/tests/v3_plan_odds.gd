extends SceneTree
## How a ready plan really goes at the Scour camp, to keep the preview (v3_plan_preview.gd) honest. Not a pass/fail test:
## it plays one plan live with one roll of the dice and prints one line. Run it over many seeds.
## PLAN=round|push SEED=1 godot --headless --fixed-fps 30 --path . -s res://tests/v3_plan_odds.gd
var main
var pm: V3Plan
var f := 0
var t2 := 0
var guess := ""


func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "at": "1165,-130", "move": "stick"})
	root.add_child(main)


func _process(_d):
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
		cb._rng.seed = int(OS.get_environment("SEED"))
		pm = V3Plan.of(main)
		pm.open()
		pm.run.pitch(OS.get_environment("PLAN"))
		var p := V3PlanPreview.new(pm.run)
		while not p.ended:
			p.step(0.05)
			if p.phase_done():
				p.next()
		guess = "%s in %.0f s" % [p.verdict(), p._t]
		pm.press("big")
	if f < 75:
		return false
	var r := pm.run
	if t2 == 0 and (r.phase_done() or r.fighting()):
		t2 = f
		if r.fighting():
			print("ODDS seen on the way in")
		r.next()
	var over: bool = cb.alive().is_empty()
	var lost: bool = cb.crew_down.size() >= 4
	if t2 > 0 and (over or lost or f - t2 > 30 * 100):
		print("ODDS %s seed %s: %s after %.0f s, left %d, hits %s, down %s | guess: %s" % [OS.get_environment("PLAN"), OS.get_environment("SEED"),
			"WON" if over else ("LOST" if lost else "OPEN"), (f - t2) / 30.0, cb.alive().size(), str(cb.crew_hits), str(cb.crew_down.keys()), guess])
		quit()
	return false
