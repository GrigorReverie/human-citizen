extends SceneTree
## The movie-poster start screen and the loading picture (12-30): the hills clear of the title, START under them,
## the poster fading into the view from above, START OVER behind Halden's picture. Needs its own user folder.
## XDG_DATA_HOME=/tmp/x xvfb-run -a godot --rendering-driver opengl3 --resolution 1179x2556 --fixed-fps 30 --path . \
##   -s res://tests/v3_poster_test.gd -- welcome=1 save=1 wx=0 squad=pick dpr=3 [shots=<folder>] [saved=1]
var f := 0
var at := 0
var seq := 0
var fails := 0
var opt := {}
var over_seen := false

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	fails += 0 if c else 1

func snap(n: String) -> void:
	if opt.has("shots"):
		root.get_texture().get_image().save_png("%s/%s.png" % [opt["shots"], n])

func _initialize():
	for a in OS.get_cmdline_user_args():
		opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if opt.get("welcome", "") != "1":
		ok(false, "run it with welcome=1 save=1 wx=0 squad=pick dpr=3: scripted tests skip the start screen without it"); quit(1); return
	change_scene_to_file("res://pixel/pixel_valley.tscn")

func _process(_d):
	f += 1
	var m = current_scene
	if m == null or m.get("welcome") == null or m.welcome == null:
		return false
	var w = m.welcome
	if f > at + 900:
		ok(false, "stuck at %d (%s)" % [seq, w.phase]); quit(1); return true
	var vs: Vector2 = w._vs()
	var pt: float = V3Style.unit
	match seq:
		0:
			if w.phase == "title" and w._phase_t > 0.5 and not w._hits.is_empty():
				snap("title")
				var r: Rect2 = V3Welcome.poster_rect(vs, w._poster.get_size(), pt, false)
				ok(r.position.x <= 0.5 and r.position.y <= 0.5 and r.end.x >= vs.x - 0.5 and r.end.y >= vs.y - 0.5, "the poster covers the screen")
				ok(w._poster_wide == (vs.x > vs.y * 1.1), "the picture fits how the phone is held")
				if not w._poster_wide:
					ok(r.position.y + V3Welcome.CLEAR * r.size.y >= V3Welcome.title_low(vs, pt) or r.position.y >= -0.5, "the hills are clear of the title")
				ok(w._hits.map(func(h): return h[1]) == (["new", "roam", "help", "settings"] if w._new else ["go", "sure", "settings"]), "the ways in, one word beside Settings")
				ok(w._hits.all(func(h): return h[0].size.y >= pt * 43.9 and Rect2(Vector2.ZERO, vs).encloses(h[0])), "all big enough for a finger, all on the screen")
				ok(w._tex == null, "the view from above isn't in memory yet")
				if opt.has("titleonly"):
					print("RESULT %d failed" % fails); quit(1 if fails else 0); return true
				w._tap("new" if w._new else "go"); at = f; seq = 1
		1:
			if f == at + 6: snap("fade1")
			if f == at + 13: snap("fade2")
			if f == at + 60: snap("sweep")
			if w.phase == "off":
				ok(w._tex == null and w._poster == null, "in the game: both pictures let go")
				w.give("device"); m.play.save_now()
				w.open("sure"); w._tap("over:new"); at = f; seq = 2
		2:
			if w.phase == "loading":
				over_seen = true
				if f == at + 3: snap("loading")
			elif over_seen and w.phase == "sweep":
				ok(w._scene == "halden", "START OVER waits behind Halden's picture")
				at = f; seq = 3
		3:
			if f == at + 8: snap("load_fade")
			if w.phase == "off":
				ok(m.play.day == 1 and w._scene == "" and w._poster == null, "a new game, the picture let go")
				at = f; seq = 4
		4:
			if f == at + 4:
				snap("game")
				print("RESULT %d failed" % fails); quit(1 if fails else 0); return true
	return false
