extends SceneTree
## Quick FPS wins test (2026-12-18): godot --headless --fixed-fps 30 -s res://tests/fps_wins_test.gd
## 1 frame cap, 3 shadow work, 4 scatter, 6 sleeping crowd, 8 phone starts at level 1, cloud shadows off.
var ok := 0
var bad := 0
func check(name: String, cond: bool, note := "") -> void:
	if cond: ok += 1
	else: bad += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("  " + note if note != "" else ""))
func _initialize() -> void:
	run()
func run() -> void:
	var main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
	for i in 5: await process_frame
	var g: QualityGovernor = main.quality
	# 8: a phone starts at level 1 (fresh governor, auto)
	var g2 := QualityGovernor.new()
	root.add_child(g2)
	main.phone = true
	g2.setup(main, "auto")
	check("phone starts at the Phone level (1)", g2.level == 1, "level %d" % g2.level)
	main.phone = false
	g2.queue_free()
	# 3, 4, 6: the level knobs
	g.apply(1)
	check("level 1 cuts shadow casters, lamps, shadow square", QualityGovernor.shadow_caps == 3 and QualityGovernor.lamp_max == 2 and QualityGovernor.hf_max < 512.0)
	check("level 1 thins the mid ring and lets far people sleep", QualityGovernor.scatter_keep < 1.0 and QualityGovernor.sleep_every == 4)
	g.apply(0)
	check("level 0 restores everything", QualityGovernor.shadow_caps == 7 and QualityGovernor.lamp_max == 4 and QualityGovernor.hf_max == 512.0 and QualityGovernor.scatter_keep == 1.0 and QualityGovernor.sleep_every == 1)
	# 1: the cap draws ~30 of 60 frames, and ~30 of 120
	for hz in [60.0, 120.0, 30.0]:
		var fc := FrameCap.new()
		root.add_child(fc)
		fc.setup("30", false)
		var d0 := FrameCap.drawn
		for i in int(hz * 2.0):
			fc._process(1.0 / hz)
		var n := FrameCap.drawn - d0
		check("cap 30 at %d Hz draws about 60 of 2 s" % int(hz), absi(n - 60) <= 3, "%d frames" % n)
		check("readout says the drawn rate (about 30) at %d Hz" % int(hz), absf(FrameCap.picture_fps() - 30.0) < 5.0, "%.1f" % FrameCap.picture_fps())
		fc.free()
	RenderingServer.render_loop_enabled = true
	# cloud shadows off
	var s := FileAccess.get_file_as_string("res://shaders/weather_post.gdshader")
	check("weather cloud shadows switched off", s.contains("uniform bool cloud_shadows = false"))
	check("sky cloud shadows switched off", not SkyClouds.CLOUD_SHADOWS)
	print("RESULT %d passed, %d failed" % [ok, bad])
	quit(1 if bad > 0 else 0)
