extends SceneTree
## 12-29: the 20-a-second resting rate in Version 3. Alone on open sand it may rest; by running water, or while someone
## walks past on screen, it must not. Needs a window (a headless one has no size, so nothing is "on screen"):
## xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 --resolution 393x752 --path . -s res://tests/v3_rest_rate_test.gd
var main
var f := 0
var bad := 0
func check(name: String, cond: bool, note := "") -> void:
	print(("PASS  " if cond else "FAIL  ") + name + ("  " + note if note != "" else ""))
	if not cond: bad += 1
func _initialize():
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"time_run": "0", "save": "0", "folk": "0", "at": "1190,-382", "t": "12", "wx": "0"})
	root.add_child(main)
func _put(p: Vector2) -> void:
	main.captain.global_position = Vector3(p.x, main.ground.height_at(p.x, p.y), p.y)
func _process(_d):
	f += 1
	RenderingServer.render_loop_enabled = false      # (nothing here needs the picture; needs --fixed-fps)
	if f == 5:
		FrameCap.cap_fps = 30.0
		main.frame_cap.set_process(true)
	if f == 240:
		CaptainSprite.walkers.clear()
		main._pm_t = 0
		check("open sand, nobody walking: may rest", not main.picture_moving() )
		CaptainSprite.walkers[1] = [main.captain.global_position + Vector3(2, 0, 0), 3.0, Time.get_ticks_msec()]
		main._pm_t = 0
		check("someone runs past: full rate", main.picture_moving())
		CaptainSprite.walkers[1] = [main.captain.global_position + Vector3(400, 0, 0), 3.0, Time.get_ticks_msec()]
		main._pm_t = 0
		check("someone runs off screen: may rest", not main.picture_moving())
		CaptainSprite.walkers.clear()
		_put(Vector2(1074, 178))
	if f == 330:
		main._pm_t = 0
		check("creek on screen: full rate", main.picture_moving())
		check("not resting at the creek", not FrameCap.idle)
		var st: Dictionary = main.feedback.state() if main.feedback != null else {}
		check("notes carry the slow frames", main.feedback == null or (st.has("resting") and st.has("slowest_ms")), str(st))
		RenderingServer.render_loop_enabled = true
		quit(1 if bad else 0)
	return false
