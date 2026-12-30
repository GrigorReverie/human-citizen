extends SceneTree
## Grigor 12-20 "I can't move my character": a saved game put him inside the parked Brask's hull, where every step
## is blocked. He must start outside it (by the ramp) and walk; one trapped mid-game walks out any way he pushes.
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/unstick_test.gd
var main
var f := 0
var p0
var fails := 0
func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c: fails += 1
func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "17", "time_run": "0", "at": "-6,4"})
	root.add_child(main)
func _process(_d):
	f += 1
	if f == 20:
		p0 = main.captain.position
		ok(not main._solid(p0), "a start inside the hull moves him out (%s)" % str(p0.round()))
	if f > 20 and f < 50:
		main._stick_id = 99
		main._stick = Vector2(-1.0, 0.0)
	if f == 50:
		ok(main.captain.position.distance_to(p0) > 2.0, "then he walks (%.1f m)" % main.captain.position.distance_to(p0))
		# trapped mid-game: dropped inside the hull, he walks straight out
		main.captain.position = Vector3(-6, 0, 4)
		p0 = main.captain.position
	if f > 50 and f < 90:
		main._stick = Vector2(-1.0, 0.0)
	if f == 90:
		ok(main.captain.position.distance_to(p0) > 2.0, "trapped inside a hull, he still walks out (%.1f m)" % main.captain.position.distance_to(p0))
		main._stick_id = -1
		main._stick = Vector2.ZERO
		print("DONE fails=%d" % fails)
		quit(1 if fails > 0 else 0)
	return false
