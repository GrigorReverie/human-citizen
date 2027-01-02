extends SceneTree
## The app aims at 60 pictures a second and goes down to an even 30 by itself where the phone can't hold that (01-01, FrameCap,
## Settings "Smoothness").
## godot --headless --path . --fixed-fps 60 -s res://tests/v3_pace_test.gd -- app=1
var bad := 0


func ok(c: bool, what: String) -> void:
	print("PASS " if c else "FAIL ", what)
	bad += 0 if c else 1


func _initialize() -> void:
	var W = load("res://pixel/ui/v3_welcome.gd")
	var keep := FileAccess.get_file_as_string(W.CFG) if FileAccess.file_exists(W.CFG) else ""
	var picks := {"": 60.0, "[s]\nfast=false\ncool=false\n": 60.0, "[s]\nfast=false\ncool=true\n": 24.0, "[s]\nfast=false\ncool=false\npace=1\n": 30.0, "[s]\nfast=true\ncool=false\npace=2\n": 60.0}
	for t in picks:
		if t == "":
			DirAccess.remove_absolute(ProjectSettings.globalize_path(W.CFG))
		else:
			FileAccess.open(W.CFG, FileAccess.WRITE).store_string(t)
		W._cap0 = -1.0
		W.cool = false
		W.fast = false
		FrameCap.cap_fps = 30.0
		FrameCap.idle_fps = 30.0
		var w = W.new()
		w._load_cfg()
		w._apply_cfg()
		ok(is_equal_approx(FrameCap.cap_fps, picks[t] if picks[t] != 24.0 else float(W.COOL_FPS)), "settings file %s: %d a second" % [t.replace("\n", " ") if t != "" else "none", FrameCap.cap_fps])
		w.free()
	if keep != "":
		FileAccess.open(W.CFG, FileAccess.WRITE).store_string(keep)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(W.CFG))

	var c := FrameCap.new()
	FrameCap.cap_fps = 60.0
	FrameCap.held = false
	c.tends = true
	c.judge(0.05)
	c.judge(0.6)
	ok(FrameCap.rate() == 60.0, "one bad stretch (a town loading) changes nothing")
	c.judge(0.1)
	c.judge(0.6)
	ok(FrameCap.rate() == 60.0, "nor does one now and then")
	c.judge(0.6)
	ok(FrameCap.rate() == 30.0, "two in a row: an even 30")
	c.rest(44.0)
	ok(FrameCap.rate() == 30.0, "for a while")
	c.rest(2.0)
	ok(FrameCap.rate() == 60.0, "then 60 is tried again")
	c.judge(0.6)
	c.judge(0.6)
	c.rest(46.0)
	ok(FrameCap.rate() == 30.0, "if that fails too, the next wait is longer")
	c.rest(50.0)
	for i in 24:
		c.judge(0.0)
	c.judge(0.6)
	c.judge(0.6)
	c.rest(46.0)
	ok(FrameCap.rate() == 60.0, "after a good minute it is short again")
	FrameCap.cap_fps = 30.0
	c.judge(0.9)
	c.judge(0.9)
	ok(FrameCap.rate() == 30.0 and not FrameCap.held, "whoever picked 30 stays at 30")
	c.tends = false
	FrameCap.cap_fps = 60.0
	c.judge(0.9)
	c.judge(0.9)
	ok(FrameCap.rate() == 60.0, "only the app steps back")
	FrameCap.cap_fps = 0.0
	c.free()
	print("ALL PASS" if bad == 0 else "%d FAILED" % bad)
	quit()
