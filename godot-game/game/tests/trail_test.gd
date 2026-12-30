extends SceneTree
## Tracks and run-over brush (Grigor 12-20): the rover presses tyre tracks into the trail map and lays the brush under
## her flat; the captain leaves boot prints; stamps fade by age in the shaders and are cleared before they wrap.
## Shots with out=DIR. Run with --fixed-fps 30.
var main
var rv
var f := 0
var fails := 0
var out := ""

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", {"t": "16.5", "time_run": "0", "at": "-12,38", "zoom": "30", "hud": "0"})
	root.add_child(main)

func shot(n: String) -> void:
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
		root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])

func _process(_d):
	f += 1
	var tm = main.trail
	if f == 5:
		rv = main.rover
		ok(tm != null, "trail map is there")
	if f == 10:
		rv.get_in(true)
		if "directional" in rv:
			rv.directional = false     # the old gas/steer stick: a known path (directional = v3_controls_test)
		main._stick_id = 99
		main._stick = Vector2(0.35, 0.9)
	if f == 120:
		main._stick = Vector2.ZERO
	if f == 150:
		ok(tm.stamps > 40, "the rover laid tracks and ran over brush (%d stamps)" % tm.stamps)
		var p: Vector3 = rv.position
		var c: Color = tm.img.get_pixelv(Vector2i(((Vector2(p.x, p.z) - tm.origin) / tm.TEXEL).floor()))
		ok(c.a > 0.9, "the brush under her is flat (%.2f)" % c.a)
		shot("trail_rover")
		main._stick_id = -1
		rv.get_out()
	if f == 160:
		main._stick_id = 99
		main._stick = Vector2(-0.9, 0.2)
		ok(main.captain.visible, "captain out")
	if f == 240:
		main._stick = Vector2.ZERO
		shot("trail_rover_boots")
		var n0: int = tm.stamps
		ok(n0 > 0, "boot prints laid")
		# a minute and a half later the brush is back up, the tracks still there; after four minutes they are cleared
		tm.now += 100.0
	if f == 250:
		shot("trail_later")
		tm.now += 138.0
		tm._sweep_t = 0.0
	if f == 255:
		tm.now += 8.0                 # (sweeps run every 4 s in play, so nothing gets near 256 s old; +8 not +6: since
		                              # the 12-21 wall slide he walks on along the wall until f 240, so his last prints are 1 s younger)
		tm._sweep_t = 0.0
	if f == 262:
		var left := 0
		for y in range(0, tm.SIZE, 2):
			for x in range(0, tm.SIZE, 2):
				var c2: Color = tm.img.get_pixel(x, y)
				var age := fmod(fmod(tm.now, 256.0) - c2.r8 + 512.0, 256.0)
				if (c2.g > 0.0 and age > 200.0) or c2.a > 0.0:      # (an animal may have walked by since)
					left += 1
		ok(left == 0, "old stamps cleared before their time code wraps (%d left)" % left)
		# anyone on foot (crew, townsfolk) leaves prints through feet()
		var s0: int = tm.stamps
		var gy: float = main.ground.height_at(-60.0, 60.0)
		for i in 20:
			tm.feet("t_walker", Vector3(-60.0 + i * 0.3, gy, 60.0), gy)
		ok(tm.stamps - s0 >= 6, "a walker leaves prints every 0.75 m (%d)" % (tm.stamps - s0))
		var s1: int = tm.stamps
		for i in 10:
			tm.feet("t_flyer", Vector3(-60.0 + i * 0.3, gy + 2.0, 64.0), gy)
		ok(tm.stamps == s1, "no prints off the ground")
		# re-centre: the picture and the origin the shader is told move together
		tm.follow(tm.origin + Vector2(64.0 + 200.0, 64.0))
	if f == 264:
		ok(tm._tex_origin == tm.origin, "after a re-centre the shader's origin matches the uploaded picture")
		print("RESULT fails=%d" % fails)
		quit(fails)
	return false
