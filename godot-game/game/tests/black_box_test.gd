extends SceneTree
## Pip: the crash monitor.  godot --headless --fixed-fps 30 --path . -s res://tests/black_box_test.gd
## judge() for every way a session ends; a written record read back by the next start; the card; fake crash.
var ok := 0
var bad := 0
func check(name: String, cond: bool, note := "") -> void:
	if cond: ok += 1
	else: bad += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("  " + note if note != "" else ""))
func _initialize() -> void:
	run()
func run() -> void:
	var base := {"vid": 366.0, "peak_vid": 371.0, "stat": 160.0, "up": 312, "doing": "flying the Brask, 80 m up, 47 m/s", "t": 1.0e12}
	var cases := {"running": "killed", "hidden": "background", "gl-lost": "graphics", "left": "clean", "weird": "unknown"}
	for st in cases:
		var p := base.duplicate()
		p["status"] = st
		check("judge %s -> %s" % [st, cases[st]], BlackBox.judge(p).get("code") == cases[st])
	var pe := base.duplicate()
	pe["status"] = "left"
	pe["errs"] = [{"m": "ERROR: x", "n": 1}]
	check("clean leave with engine errors is noted but not shown", BlackBox.judge(pe).get("code") == "left-errors" and not BlackBox.judge(pe).get("show"))
	check("first start: nothing to say", BlackBox.judge({}).is_empty())
	check("killed verdict names memory", "memory" in BlackBox.judge(dict_with(base, "running")).get("why", ""))
	# a real run: a session writes its record, a second start reads it
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BlackBox.FILE))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BlackBox.LOG_FILE))
	var main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
	for i in 120:
		await process_frame
	var bb: BlackBox = main.black_box
	check("black box exists", bb != null)
	check("first start: no earlier session", bb.prev.is_empty() and bb.verdict.is_empty())
	await create_timer(3.0).timeout
	var rec: Dictionary = BlackBox._read_file(BlackBox.FILE)
	check("record written with status running", rec.get("status") == "running" and rec.has("vid") and rec.has("doing"), str(rec.get("doing")))
	bb.fake_crash()
	check("fake crash shows the card", bb.card_open())
	check("report text has time, reason, doing", "Time:" in bb.report_text(rec, BlackBox.judge(rec)) and "Reason:" in bb.report_text(rec, BlackBox.judge(rec)))
	bb.hide_card()
	await process_frame
	check("card closes", not bb.card_open())
	main.queue_free()
	await process_frame
	await process_frame
	# the "next start"
	var main2 = load("res://planet_game.tscn").instantiate()
	root.add_child(main2)
	for i in 120:
		await process_frame
	var b2: BlackBox = main2.black_box
	check("next start finds the unclean ending", b2.verdict.get("code") == "killed", str(b2.verdict.get("code")))
	check("it is in the history", b2.log_list.size() == 1)
	await create_timer(BlackBox.SHOW_AFTER + 1.0).timeout
	check("card shows by itself a few seconds in", b2.card_open())
	print("black_box_test: %d ok, %d failed" % [ok, bad])
	quit(1 if bad else 0)
func dict_with(d: Dictionary, st: String) -> Dictionary:
	var c := d.duplicate()
	c["status"] = st
	return c
