extends SceneTree
## No snapping (Grigor 12-20): boarding the rover walks to its ramp and up it over time; getting out walks down it (12-30, the Outrider);
## FLY walks round to the Brask's ramp, up it, spools, then lifts; after landing he walks down her ramp.
## Shots with out=DIR. Run with --fixed-fps 30.
var main
var rv
var f := 0
var fails := 0
var out := ""
var mark := {}

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "16.5", "time_run": "0", "at": "-6,40", "zoom": "24", "hud": "0", "ship": "brask"})
	root.add_child(main)

func shot(n: String) -> void:
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
		root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])

func _process(_d):
	f += 1
	if f == 5:
		rv = main.rover
		var d: Vector3 = rv._door(0)
		main.captain.position = Vector3(d.x - 4.0, main.ground.height_at(d.x - 4.0, d.z), d.z + 3.0)
	if f == 10:
		main.ui_press("r_drive")
		ok(main.auto_busy() and not rv.aboard, "DRIVE starts a walk to the ramp, not a snap")
	if f == 60:
		shot("board_walk")
	if f > 10 and main.auto_busy() and main.captain.position.y > main.ground.height_at(main.captain.position.x, main.captain.position.z) + 0.25 and not mark.has("climb"):
		mark["climb"] = f
		shot("board_climb")
	if f == 230:
		ok(mark.has("climb"), "he walks up the ramp")
		ok(rv.aboard and rv.driving and not main.auto_busy(), "settled in at the wheel")
		ok(f - 10 > 45, "it took time")
		main.ui_press("r_out")
		ok(main.auto_busy() and not main.captain.visible, "he waits inside for the ramp")
	if f > 230 and f < 420 and main.captain.visible and not mark.has("out"):
		mark["out"] = f
		ok(rv.ramp > 0.99 and main.captain.position.y > main.ground.height_at(main.captain.position.x, main.captain.position.z) + 0.25, "starts at the top of the ramp, once it is down")
	if f == 370:
		shot("board_down")
	if f == 420:
		ok(not main.auto_busy() and absf(main.captain.position.y - main.ground.height_at(main.captain.position.x, main.captain.position.z)) < 0.05, "feet on the ground")
		main.captain.position = Vector3(8.0, main.ground.height_at(8.0, 24.0), 24.0)     # by her tail: he walks round
		main.ui_press("fly")
		ok(main.auto_busy() and main._parked, "FLY walks to the ramp first")
	if f == 720:
		shot("board_ramp")
	if f > 420 and not main._parked and not mark.has("off"):
		mark["off"] = f
		ok(f - 420 > 200, "walked up the ramp and spooled before lifting (%d frames)" % (f - 420))
	if mark.has("off") and f == int(mark["off"]) + 60:
		main._land()
	if mark.has("off") and f > int(mark["off"]) + 60 and main._parked and not mark.has("down"):
		mark["down"] = f
		ok(main.captain.visible and main.auto_busy(), "after landing he walks down her ramp")
	if mark.has("down") and f == int(mark["down"]) + 40:
		shot("board_ramp_down")
	if mark.has("down") and f == int(mark["down"]) + 150:
		ok(not main.auto_busy(), "down on the ground")
		print("RESULT fails=%d" % fails)
		quit(fails)
	if f > 4000:
		ok(false, "timed out")
		quit(1)
	return false
