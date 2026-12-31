extends SceneTree
## A ship on a slope (Grigor 12-31 NOTE, 41 km out: "The ramp seems to disappear again"): her ramp shows and is walked up
## without a step, whichever way the land leans. ship=mule for the other one. The picture check needs a display.
var main
var f := 0
var stage := 0
var ok := true
var spots: Array = []
var n := 0
var shot: Image


func say(good: bool, what: String) -> void:
	print(("PASS " if good else "FAIL ") + what)
	ok = ok and good


func _initialize() -> void:
	var o := {"t": "12", "save": "0", "welcome": "0", "time_run": "0", "wx": "0", "folk": "0", "ship": "brask", "steps": "1", "at": "-60,20", "view": "60"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		o[kv[0]] = kv[1]
	main = load("res://pixel/pixel_valley.tscn").instantiate()
	main.set_meta("opts", o)
	root.add_child(main)


## the land at the ramp's foot against the land under her middle
func lean(p: Vector2) -> float:
	return main.ground.land_at(p.x + main.sk.ramp_x.x, p.y) - main.ground.land_at(p.x, p.y)


func park(p: Vector2) -> void:
	main._ship_at = Vector3(p.x, main.ground.land_at(p.x, p.y), p.y)
	main._set_parked_picture_at(main._ship_at)
	main.captain.position = main._ship_at + main.sk.foot + Vector3(-6, 0, 3)
	main.captain.position.y = main.ground.height_at(main.captain.position.x, main.captain.position.z)



func _process(_d: float) -> bool:
	f += 1
	if f < 40:
		return false
	if stage == 0:
		# open land leaning each way, not far off (steeper than the game lets her land on is not looked at)
		var hi := Vector2.INF
		var lo := Vector2.INF
		var want := 0.9 if main.sk.big else 0.55
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		for k in 6000:
			var p := Vector2(rng.randf_range(-900, 900), rng.randf_range(-900, 900))
			var l := lean(p)
			if absf(absf(l) - want) > 0.15 or main.land_blocked(p) != "":
				continue
			if l > 0.0 and hi == Vector2.INF:
				hi = p
			elif l < 0.0 and lo == Vector2.INF:
				lo = p
			if hi != Vector2.INF and lo != Vector2.INF:
				break
		say(hi != Vector2.INF and lo != Vector2.INF, "found land rising and falling towards her stern: %s %s" % [hi, lo])
		spots = [hi, lo]
		park(hi)
		stage = 1
		f = 0
		return false
	if stage == 1 and f == 80:
		var kd = main.sk
		var at: Vector3 = main._ship_at
		var l := lean(Vector2(at.x, at.z))
		var back: PackedFloat32Array = main.ground.mat.get_shader_parameter("ship_back")
		if n == 0:
			say(back[0] > l, "land %.2f m higher at the ramp steps back %.2f" % [l, back[0]])
		# up the ramp in 10 cm steps
		var worst := 0.0
		var where := 0.0
		var was := NAN
		var x: float = kd.ramp_x.x - 3.0
		while x < kd.ramp_x.y + 1.0:
			var h: float = main.ground.height_at(at.x + x, at.z + (kd.ramp_z.x + kd.ramp_z.y) * 0.5)
			if not is_nan(was):
				if absf(h - was) > worst:
					worst = absf(h - was)
					where = x
			was = h
			x += 0.1
		say(worst < 0.22, "no step on the way up (%.2f m in 10 cm, at %.1f), the land %+.2f m at the foot" % [worst, where, l])
		if DisplayServer.get_name() != "headless" and n == 0:
			shot = root.get_texture().get_image()
			main.ground.mat.set_shader_parameter("ship_back", PackedFloat32Array([0.0, 0.0, 0.0]))
	if stage == 1 and f == 83 and shot != null and n == 0:
		var b := root.get_texture().get_image()
		var d := 0
		for y in range(0, b.get_height(), 3):
			for x in range(0, b.get_width(), 3):
				var p := b.get_pixel(x, y)
				var q := shot.get_pixel(x, y)
				if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 0.12:
					d += 1
		var part := 100.0 * d * 9.0 / (b.get_width() * b.get_height())
		say(part > 0.6, "the land would have covered %.1f%% of the picture" % part)
		if "shots=1" in OS.get_cmdline_user_args():
			shot.save_png("/tmp/bk/slope_%s.png" % main.sk.id)
		main.ship_ground._was = ""
	if stage == 1 and f == 90:
		RenderingServer.render_loop_enabled = false       # (only the walk now, with --fixed-fps)
		main.board_ship()
	if stage == 1 and f > 90 and (main.aboard_parked or f > 1500):
		say(main.aboard_parked, "he walks up the ramp and sits down (%d frames)" % f)
		main.aboard_parked = false
		n += 1
		if n == 1:

			main._auto.clear()
			if main.sk.decks != null:
				main.sk.decks.level = ""
			main.captain.visible = true
			park(spots[1])
			RenderingServer.render_loop_enabled = true
			f = 0
			return false
		print("DONE ", "ok" if ok else "FAILED")
		quit(0 if ok else 1)
	return false
