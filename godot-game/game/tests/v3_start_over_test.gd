extends SceneTree
## START OVER and closing the page on the title (12-29): a new game isn't saved until START; START OVER wipes and goes
## straight down to him. Needs its own user folder.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/v3_start_over_test.gd -- welcome=1 save=1 wx=0 squad=pick
var f := 0
var seq := 0
var at := 0
var fails := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	fails += 0 if c else 1

func _initialize():
	if FileAccess.file_exists(PlaySave.PATH):
		DirAccess.remove_absolute(PlaySave.PATH)
	change_scene_to_file("res://pixel/pixel_valley.tscn")

func _process(_d):
	f += 1
	RenderingServer.render_loop_enabled = false        # nothing to look at here
	var m = current_scene
	if m == null or m.get("welcome") == null:
		return false
	var w = m.welcome
	if f > 6000:
		ok(false, "stuck at %d" % seq)
		quit(1)
		return true
	match seq:
		0:
			if w._phase_t > 17.0:
				ok(w.phase == "title" and not FileAccess.file_exists(PlaySave.PATH), "17 s on the title: nothing saved")
				w._tap("new"); seq = 1
		1:
			if w.phase == "off":
				ok(FileAccess.file_exists(PlaySave.PATH), "START saves the new game")
				ok(m.time_run, "the clock runs")
				m.play.day = 5
				m.captain.position.x += 30.0
				w._next("squad"); w.give("device"); m.play.save_now(); at = f; seq = 2
		2:
			w.open("sure"); w._tap("over:new"); seq = 3; at = f
		3:
			if f > at + 5 and w.phase == "off" and m.play.day == 1:
				ok(w.step == "walk" and not w.got("device"), "START OVER: straight down, day 1, an empty screen (%s)" % w.step)
				ok(absf(m.captain.position.x - V3Welcome.START_AT.x) < 0.5, "he stands at the start again")
				w._next("squad"); w.give("device"); m.play.save_now()
				reload_current_scene(); at = f; seq = 4
		4:
			if f > at + 5:
				ok(w.phase == "title" and not w._new and w.step == "squad" and w.got("device") and not w.got("items"), "opened again: CONTINUE, the same step")
				print("RESULT %d failed" % fails)
				quit(1 if fails else 0)
				return true
	return false
