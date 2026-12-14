extends SceneTree
## Stills of the generated cave in Halden:
## xvfb-run godot --rendering-driver opengl3 --path . -s res://tests/cave_shots.gd -- out=/tmp/c.png frames=120 cave=deep_3 incave=1 [auto=1] [shots=60,120,240]
## auto=1: the captain walks the cave's route by himself (Traverse auto) and a still is saved at each shot frame.
var main
var f := 0
var frames := 120
var out := "/tmp/cave.png"
var auto := false
var shots: Array = []
var walkin := false
var catch_kinds: Array = []         # catch=climb,haul,ladder,pitch,squeeze,crawl: one still the first time each move is half done
var caught := {}
func _initialize():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() < 2: continue
		if kv[0] == "frames": frames = int(kv[1])
		if kv[0] == "out": out = kv[1]
		if kv[0] == "auto": auto = kv[1] == "1"
		if kv[0] == "walkin": walkin = kv[1] == "1"
		if kv[0] == "catch": catch_kinds = Array(kv[1].split(","))
		if kv[0] == "shots":
			for s in kv[1].split(","): shots.append(int(s))
	if shots.is_empty(): shots = [frames]
	main = load("res://halden.tscn").instantiate()
	root.add_child(main)
func _process(d):
	f += 1
	var cv = main.cave
	if auto and cv.inside and not cv.trav.auto and cv.trav.way.is_empty():
		Input.action_release("move_forward")
		cv.trav.way = cv.meta["route"]
		var best := 1e9
		for i in cv.trav.way.size():      # join the route where it is nearest
			var dd: float = Vector2(cv.trav.way[i][0], cv.trav.way[i][1]).distance_to(cv.trav.p)
			if dd < best:
				best = dd
				cv.trav.ai = i
		cv.trav.auto = true
	if walkin and f == 4:
		Input.action_press("move_forward")
	var cm: String = main.captain.sprite.cave_move if main.captain.mode == "cave" else ""
	for k in catch_kinds:
		if caught.has(k) or cm == "":
			continue
		var hit := false
		if k in ["climb", "haul", "jump", "hop", "drop"]:
			hit = cm == "act:" + k and cv.trav.act.get("t", 0.0) > 0.45
		elif k in ["ladder", "pitch"]:
			hit = cm == "ladder:" + k and cv.trav.lad.get("t", 0.0) > 0.35 and cv.trav.lad.get("t", 0.0) < 0.7
		else:
			hit = cm.ends_with(":" + k) and cv.trav.v > 0.2
		if hit:
			caught[k] = true
			var o2: String = out.replace(".png", "_" + k + ".png")
			root.get_viewport().get_texture().get_image().save_png(o2)
			print("caught ", k, " ", o2, " ", cm)
	if f in shots:
		var img = root.get_viewport().get_texture().get_image()
		var o: String = out if shots.size() == 1 else out.replace(".png", "_%04d.png" % f)
		img.save_png(o)
		print("saved ", o, " mode ", main.captain.mode, " inside ", cv.inside, " s ", snappedf(cv.s, 0.01), " fade ", snappedf(cv.fade, 0.01),
			" gate ", snappedf(cv.gate, 0.01), " trav ", cv.trav.p, " z ", snappedf(cv.trav.z, 0.01), " ", cv.trav.mode, "/", cv.trav.posture,
			" act ", cv.trav.act_label, " cap ", main.captain.global_position, " lip ", main.place.cave_lip, " log ", cv.trav.log.slice(-4))
	return f >= shots.max()
