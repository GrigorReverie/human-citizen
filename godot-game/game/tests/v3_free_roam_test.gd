extends SceneTree
## Free roam (12-31): from the start screen and from New game, by touch. The same morning and place, every button, no tips,
## nobody calling him to Rhea, Find Kesh and other jobs on the board to take or leave; it stays free roam after a reload.
## XDG_DATA_HOME=/tmp/x xvfb-run -a godot --rendering-driver opengl3 --resolution 1179x2556 --fixed-fps 30 --path . \
##   -s res://tests/v3_free_roam_test.gd -- welcome=1 save=1 wx=0 squad=pick dpr=3 [shots=<folder>]
var f := 0
var at := 0
var seq := 0
var fails := 0
var shots := ""
var said := []

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	fails += 0 if c else 1

func snap(n: String) -> void:
	if shots != "":
		root.get_texture().get_image().save_png("%s/%s.png" % [shots, n])

func tap(id: String) -> void:
	for h in current_scene.welcome._hits:
		if h[1] == id:
			for down in [true, false]:
				var e := InputEventScreenTouch.new()
				e.index = 3
				e.position = root.get_final_transform() * h[0].get_center()
				e.pressed = down
				Input.parse_input_event(e)
			return
	ok(false, "no %s to tap" % id)

func next(s: int) -> void:
	seq = s
	at = f

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots = a.substr(6)
	if FileAccess.file_exists(PlaySave.PATH):
		DirAccess.remove_absolute(PlaySave.PATH)
	change_scene_to_file("res://pixel/pixel_valley.tscn")

func free_now(m, w) -> void:
	ok(w.step == "done" and V3Welcome.BUTTONS.all(func(b): return w.got(b)), "every button is his")
	ok(m.hud._buttons.any(func(b): return b["id"] == "device") and m.hud.squad.btn_r > 0.0 and m.hud.holds.btns.size() == 2, "and on the screen")
	ok(w._tip == "" and said.is_empty(), "no tip, nobody sends him anywhere %s" % [said])
	ok(m.play.crew.members().is_empty() and m.play.crew.home.size() == 7, "the crew is aboard until he picks who comes (run it with squad=pick)")
	ok(m.play.day == 1 and absf(m.hour - V3Welcome.START_HOUR) < 0.3 and m.captain.position.distance_to(Vector3(V3Welcome.START_AT.x, m.captain.position.y, V3Welcome.START_AT.y)) < 0.5, "the same morning, the same place")
	ok(m.play.jobs.active.is_empty() and m.play.jobs.offers.any(func(o): return o["kind"] == "find") and m.play.jobs.board_lines().size() >= 3, "no job held; Find Kesh waits on the board with others %s" % [m.play.jobs.board_lines()])

func _process(_d):
	f += 1
	var m = current_scene
	if m == null or m.get("welcome") == null or m.welcome == null:
		return false
	var w = m.welcome
	if f > at + 1200:
		ok(false, "stuck at %d (%s)" % [seq, w.phase]); quit(1); return true
	RenderingServer.render_loop_enabled = seq in [0, 5] or f > at + 85          # no GPU here: draw only near a picture
	match seq:
		0:
			if w.phase == "title" and w._phase_t > 0.5 and not w._hits.is_empty():
				snap("title"); tap("roam"); next(1)
		1, 6:
			if w.phase == "off":
				if not m.play.said.is_connected(_heard):
					m.play.said.connect(_heard)
				next(seq + 1)
		2, 7:
			if f == at + 90:
				free_now(m, w); snap("game%d" % seq)
				if seq == 7:
					ok(m.play.save.on and FileAccess.file_exists(PlaySave.PATH), "saved")
					print("RESULT %d failed" % fails); quit(1 if fails else 0); return true
				m.play.day = 4; m.play.save_now()
				V3Welcome.go_now = false
				reload_current_scene(); next(3)
		3:
			if f > at + 5 and w.phase == "title" and not w._hits.is_empty():
				ok(not w._new and w.step == "done" and w._hits.map(func(h): return h[1]) == ["go", "sure", "settings"], "opened again: CONTINUE, still free roam")
				tap("sure"); next(5)
		5:
			if f == at + 25:
				ok(w._room <= 0.5 and w._hits.map(func(h): return h[1]) == ["close", "over:new", "over:roam", "no"], "New game asks which, all in view")
				snap("which"); said.clear(); tap("over:roam"); next(6); at += 6
	return false

func _heard(_n, who, text) -> void:
	said.append("%s: %s" % [who, text])
