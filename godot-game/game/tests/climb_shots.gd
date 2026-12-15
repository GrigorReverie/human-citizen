extends SceneTree
## Climb lab clouds in the game: stills from the T-20 at several heights (pad -> puffs -> sheet -> 12 km -> orbit).
## xvfb-run -a godot --rendering-driver opengl3 --resolution 393x852 --fixed-fps 30 --path . -s res://tests/climb_shots.gd -- out=/tmp/climb
var main
var f := 0
var out := "/tmp/climb"
var STOPS := [700.0, 1650.0, 3200.0, 12000.0, 45000.0, 100000.0]
var wx := "breeze"
var dbg := false
var stop := -1
var t0 := 0
func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		if a.begins_with("stops="):
			STOPS = Array(a.substr(6).split(",")).map(func(x): return float(x))
		if a == "dbg":
			dbg = true
		if a.begins_with("wx="):
			wx = a.substr(3)
	main = load("res://planet_game.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	f += 1
	var t2: T20Ship = main.t20
	var v: Voyage = main.systems.voyage
	if f == 5:
		main.go_to_t20()
		main.captain.place_world(t2.global_transform * Vector3(4.85, 0, 3.2))
		main.hud.press("t20_board")
		main.hud.press("t20_up")
		main.weather.snap(wx)
	if f > 5 and f < 200:
		t2.up = true
	if f == 200:
		v.set_process(false)
		v.phase = "ascent"
		stop = 0
		t0 = f
	if stop >= 0:
		if dbg:
			main.sky.mat.set_shader_parameter("dbg", 2.0)
		var g: float = main.ground_height(t2.core.pos.x, t2.core.pos.y)
		t2.core.y = g + STOPS[stop]
		t2.core.vy = 0.0
		t2.core.vel = Vector2(25.0, 0.0) if stop < 3 else Vector2.ZERO
		if f - t0 == 330:
			var img := root.get_viewport().get_texture().get_image()
			img.save_png("%s/alt_%d.png" % [out, int(STOPS[stop])])
			print("shot %d m  boost %.0f  holes %d trail %d far %s fps %d" % [int(STOPS[stop]), main.rig._boost, main.sky.holes.size(), main.sky.trail.size(), str(main.sky._far.keys()), Engine.get_frames_per_second()])
			stop += 1
			t0 = f
			if stop >= STOPS.size():
				return true
	return false
