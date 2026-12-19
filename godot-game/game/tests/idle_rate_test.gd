extends SceneTree
## Speed round 1 (2026-12-19): the idle redraw rate. Standing still with no touch, the picture is drawn at the idle rate (20);
## a step, a touch or a camera move brings the full rate (30) back at once, and the quality governor does not count idle frames.
##   godot --headless -s res://tests/idle_rate_test.gd
var main
var f := 0
var bad := 0
var cap: FrameCap
var drawn0 := 0
var t0 := 0.0
func check(name: String, cond: bool, note := "") -> void:
	print(("PASS  " if cond else "FAIL  ") + name + ("  " + note if note != "" else ""))
	if not cond: bad += 1
func _initialize():
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
func _process(d):
	f += 1
	if f == 5:
		cap = main.get_node("FrameCap")
		FrameCap.cap_fps = 30.0           # headless runs are never capped: switch it on as a phone would
		cap.set_process(true)
		cap.main = main
		FrameCap.idle_fps = 20.0
	if f == 200:
		check("standing still: idle rate on", FrameCap.idle)
		check("the governor does not step down while idle", main.quality.level <= 1, "level %d" % main.quality.level)
		var ev := InputEventScreenTouch.new()
		ev.pressed = true
		ev.position = Vector2(300, 300)
		cap._input(ev)
		check("a touch wakes it at once", not FrameCap.idle)
	if f == 260:
		check("calm again after the touch", FrameCap.idle)
		main.rig._goal = main.rig.camera.size * 1.5
	if f == 262:
		check("a zoom wakes it", not FrameCap.idle)
	if f == 330:
		main.captain.velocity = Vector3(1.4, 0, 0)
	if f == 331:
		check("a step wakes it", not FrameCap.idle)
	if f == 340:
		RenderingServer.render_loop_enabled = true
		quit(1 if bad else 0)
	return false
