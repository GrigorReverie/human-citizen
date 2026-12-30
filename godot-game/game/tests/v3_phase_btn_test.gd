extends SceneTree
## The live PHASE button for a running plan (Grigor 12-24 06:01Z: phases that wait for his signal).
## A stand-in V3Plan node here; the plan map's thread owns the real one.
var main
var hud
var f := 0
var fails := 0
var run

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"save": "0", "time_run": "0", "t": "11", "move": "tap", "at": "-60,40"})
	root.add_child(main)

func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down
	Input.parse_input_event(e)

func _process(_d) -> bool:
	f += 1
	if f == 40:
		hud = main.hud
		main.play.press("crew_all:follow")
		var rs := GDScript.new()
		rs.source_code = "extends RefCounted\nvar phase := 2\nvar done := false\nvar pressed := 0\nfunc next_phase() -> int:\n\treturn phase\nfunc phase_done() -> bool:\n\treturn done\nfunc next() -> void:\n\tpressed += 1\n\tphase = 3 if phase == 2 else 0\n"
		rs.reload()
		run = rs.new()
		var ns := GDScript.new()
		ns.source_code = "extends Node\nvar run\n"
		ns.reload()
		var n: Node = ns.new()
		n.name = "V3Plan"
		n.set("run", run)
		main.add_child(n)
	if f == 50:
		var sq = hud.squad
		ok(sq.phase_r > 0.0, "a plan runs: the PHASE button shows")
		var mine := Rect2(sq.phase_c - Vector2(sq.phase_r, sq.phase_r), Vector2(sq.phase_r, sq.phase_r) * 2.0)
		var clash := ""
		for fp in hud.footprints(true):
			if String(fp[0]) != "phase" and (fp[1] as Rect2).intersects(mine):
				clash += String(fp[0]) + " "
		ok(clash == "", "it covers nothing else (%s)" % clash)
		hud._down(0, sq.phase_c)
	if f == 52:
		hud._up(0, hud.squad.phase_c)
	if f == 55:
		ok(run.pressed == 1 and run.next_phase() == 3, "tap: phase 2 starts, the button names 3")
		run.phase = 0
	if f == 60:
		ok(hud.squad.phase_r == 0.0, "no phase left: the button goes")
		print("DONE fails=%d" % fails)
		quit(1 if fails > 0 else 0)
	return false
